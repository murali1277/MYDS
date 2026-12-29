import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/cine_repository.dart';

/// Opt-in only: production builds and iOS never query the release endpoints.
class InternalUpdates {
  static const enabled = bool.fromEnvironment('CC_INTERNAL_UPDATES');
  static const _channel = MethodChannel('cineconnect/arms');
  bool _busy = false;
  int? _dismissedBuild;
  String? _user;

  bool get supported => enabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> check(GlobalKey<NavigatorState> nav) async {
    if (!supported || _busy || !Supabase.instance.isInitialized) return;
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return;
    if (_user != session.user.id) { _user = session.user.id; _dismissedBuild = null; }
    _busy = true;
    try {
      final info = await _channel.invokeMapMethod<String, dynamic>('info');
      if (info == null) return;
      final base = Uri.parse(await cineRepo.getMediaApiBaseUrl());
      // Never send a Supabase token to an insecure HTTP endpoint.
      if (base.scheme != 'https' || base.host.isEmpty) return;
      final api = _ReleaseApi(base);
      final release = await api.latest();
      if (release == null) return;
      final build = release['build_number'] as int;
      if (build <= (info['build'] as num).toInt()) return;
      if (_dismissedBuild == build && release['mandatory'] != true) return;
      final ctx = nav.currentContext;
      if (ctx == null || !ctx.mounted || Supabase.instance.client.auth.currentUser?.id != session.user.id) return;
      final dismissed = await showDialog<bool>(
        context: ctx, useRootNavigator: true, barrierDismissible: false,
        builder: (_) => _UpdateDialog(api: api, info: info, release: release, owner: session.user.id),
      );
      if (dismissed == true) _dismissedBuild = build;
    } catch (e) {
      // An offline/unavailable release service must never block normal sign-in.
      debugPrint('CC_ARMS_CHECK_FAILED: ${e.runtimeType}');
    } finally { _busy = false; }
  }

  void reset() { _dismissedBuild = null; _user = null; }
}

class _ReleaseApi {
  final Uri base;
  _ReleaseApi(this.base);
  Uri url(String suffix) => base.replace(path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/v1/cc-arms/$suffix', query: null, fragment: null);
  Map<String, String> headers() {
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) throw StateError('Sign in again to update.');
    return {'Authorization': 'Bearer $token', 'Cache-Control': 'no-cache'};
  }
  Future<Map<String,dynamic>?> latest() async {
    final client = http.Client();
    try {
      final req = http.Request('GET',url('latest'))..followRedirects=false..headers.addAll(headers());
      final response = await http.Response.fromStream(await client.send(req).timeout(const Duration(seconds: 15))).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw StateError('Release check unavailable.');
      final row = (jsonDecode(response.body) as Map<String,dynamic>)['release'];
      return row == null ? null : Map<String,dynamic>.from(row as Map);
    } finally { client.close(); }
  }
}

class _UpdateDialog extends StatefulWidget {
  final _ReleaseApi api;
  final Map<String,dynamic> info, release;
  final String owner;
  const _UpdateDialog({required this.api, required this.info, required this.release, required this.owner});
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool downloading = false, ready = false, withdrawn = false, installing = false;
  double progress = 0;
  String? message;
  http.Client? client;
  bool get mandatory => widget.release['mandatory'] == true && !withdrawn;
  String get id => widget.release['id'] as String;
  int get releaseBuildNumber => widget.release['build_number'] as int;
  int get size => widget.release['size_bytes'] as int;
  File get apk => File('${widget.info['directory']}/$id.apk');
  bool get sameUser => Supabase.instance.client.auth.currentUser?.id == widget.owner;

  @override
  void dispose() { client?.close(); super.dispose(); }

  Future<bool> stillAvailable() async {
    if (!sameUser) { if (mounted) setState(() => withdrawn = true); return false; }
    final row = await widget.api.latest();
    if (row == null || row['id'] != id) {
      if (mounted) setState(() { withdrawn = true; message = 'This release is no longer available. Close and reopen the app to check again.'; });
      return false;
    }
    return true;
  }

  Future<void> download() async {
    if (downloading || installing || withdrawn) return;
    setState(() { downloading = true; ready = false; progress = 0; message = null; });
    IOSink? sink;
    File? part;
    try {
      if (!RegExp(r'^[0-9a-f-]{36}$').hasMatch(id) || size <= 0 || size > 500*1024*1024 || !RegExp(r'^[0-9a-f]{64}$').hasMatch('${widget.release['sha256']}')) throw StateError('Invalid release metadata.');
      if (!await stillAvailable()) return;
      final folder = Directory(widget.info['directory'] as String);
      await folder.create(recursive:true);
      // Remove only previous updater-owned files, never profile/cache files.
      await for (final file in folder.list(followLinks:false)) {
        if (file is File && RegExp(r'^[0-9a-f-]{36}\.(apk|part)$').hasMatch(file.uri.pathSegments.last)) await file.delete();
      }
      part = File('${folder.path}/$id.part');
      client = http.Client();
      final req = http.Request('GET',widget.api.url('download/$id'))..followRedirects=false..headers.addAll(widget.api.headers());
      final res = await client!.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw StateError('Download unavailable. Try again.');
      if (res.contentLength != null && res.contentLength != size) throw StateError('Unexpected download size.');
      sink = part.openWrite();
      int received = 0;
      await for (final chunk in res.stream.timeout(const Duration(seconds: 45))) {
        if (!mounted || !sameUser) throw StateError('Download cancelled.');
        received += chunk.length;
        if (received > size) throw StateError('Unexpected download size.');
        sink.add(chunk);
        if (mounted && (received/size-progress > .01 || received==size)) setState(() => progress = received/size);
      }
      await sink.flush(); await sink.close(); sink = null;
      if (received != size || (await sha256.bind(part.openRead()).first).toString() != widget.release['sha256']) throw StateError('APK integrity verification failed.');
      await part.rename(apk.path); part = null;
      if (mounted) setState(() { ready = true; message = 'Download verified. Tap Install update.'; });
    } catch (_) {
      if (mounted) setState(() => message = 'Update download failed or could not be verified. Please retry.');
    } finally {
      client?.close(); client = null;
      try { await sink?.close(); } catch (_) {}
      try { if (part != null && await part.exists()) await part.delete(); } catch (_) {}
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<void> install() async {
    if (installing || downloading || !ready || withdrawn) return;
    setState(() { installing = true; message = null; });
    try {
      if (!await stillAvailable()) return;
      if (!await apk.exists() || await apk.length() != size || (await sha256.bind(apk.openRead()).first).toString() != widget.release['sha256']) { if (mounted) setState(() {ready=false;message='APK missing or invalid. Download again.';}); return; }
      final result = await InternalUpdates._channel.invokeMethod<String>('install', {'name':'$id.apk','build':releaseBuildNumber});
      if (mounted) setState(() => message = result == 'permission' ? 'Allow installation from Cine Connect, return here and tap Install update again.' : 'Confirm the Android installation. If cancelled, tap Install update again.');
    } catch (_) { if (mounted) setState(() => message='Could not open Android installer. Check installation permission or retry.'); }
    finally { if (mounted) setState(() => installing=false); }
  }

  Future<void> recheck() async {
    try { if (await stillAvailable() && mounted) setState(() => message='This release is still required.'); }
    catch (_) { if (mounted) setState(() => message='Release service unavailable. Try again.'); }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !mandatory && !downloading && !installing,
    child: AlertDialog(
      backgroundColor: const Color(0xFF21192F),
      icon: const Icon(Icons.system_update_alt, size:42,color:Color(0xFFC1A0FF)),
      title: Text(withdrawn ? 'Release unavailable' : 'New Update Available',textAlign:TextAlign.center),
      content: SingleChildScrollView(child: Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text('Current: ${widget.info['version']} (${widget.info['build']})\nLatest: ${widget.release['version_name']} ($releaseBuildNumber)',textAlign:TextAlign.center),
        const SizedBox(height:12),
        if (mandatory) const Text('Required update',style:TextStyle(color:Color(0xFFFFCC80))),
        const Text("What's new",style:TextStyle(fontWeight:FontWeight.bold)),
        Text('${widget.release['release_notes']}'),
        const SizedBox(height:12),
        Text('Download size: ${(size/1048576).toStringAsFixed(1)} MB'),
        if (downloading) ...[const SizedBox(height:10),LinearProgressIndicator(value:progress),Text('${(progress*100).floor()}%')],
        if (message != null) ...[const SizedBox(height:8),Text(message!)],
      ])),
      actions:[
        if (!mandatory && !downloading && !installing) TextButton(onPressed:()=>Navigator.of(context).pop(true),child:Text(withdrawn?'Close':'Remind me later')),
        if (mandatory && !downloading && !installing) TextButton(onPressed:recheck,child:const Text('Check again')),
        if (!withdrawn) FilledButton(onPressed:downloading||installing?null:(ready?install:download),child:Text(ready?'Install update':'Update now')),
      ],
    ),
  );
}
