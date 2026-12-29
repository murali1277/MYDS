import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/secure_config.dart';

// A reference is deliberately not a working public object URL. Never add
// credentials to it. It is resolved only by the authorized image provider.
const _refPrefix = '/cc-saa-image-reference/';
const _oldPrefix = '/storage/v1/object/public/user_profile/';
Uri get _base => Uri.parse(SecureConfig.supabaseUrl);
String ccImageReference(String storageKey) => _base.replace(
  path: '$_refPrefix$storageKey', query: null, fragment: null).toString();
String? ccImageStorageKey(String url) {
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'https' || u.origin != _base.origin ||
      u.userInfo.isNotEmpty) return null;
  if (u.path.startsWith(_refPrefix)) {
    return u.pathSegments.skip(1).join('/');
  }
  if (u.path.startsWith(_oldPrefix)) {
    return 'user_profile/${u.pathSegments.skip(5).join('/')}';
  }
  return null;
}
String? _sessionToken() => Supabase.instance.client.auth.currentSession?.accessToken;
// Reuse connections and coalesce concurrent requests for the same image.
// Cache compressed bytes briefly in RAM only; no disk or public URL fallback.
http.Client? _imageClient;
String? _imageClientToken;
final _pendingImages = <String, Future<Uint8List>>{};
final _recentImages = <String, _RecentImage>{};
int _recentBytes = 0;
const _recentLimit = 8 * 1024 * 1024;
const _recentLifetime = Duration(seconds: 30);
class _RecentImage {
  _RecentImage(this.bytes) : expires = DateTime.now().add(_recentLifetime);
  final Uint8List bytes;
  final DateTime expires;
}
void _removeRecent(String key) {
  final entry = _recentImages.remove(key);
  if (entry != null) _recentBytes -= entry.bytes.length;
}
StreamSubscription<AuthState>? _imageAuthSubscription;
http.Client _clientForSession(String? token) {
  _imageAuthSubscription ??= Supabase.instance.client.auth.onAuthStateChange.listen((event) {
    if (_imageClient != null && _imageClientToken != _sessionToken()) {
      _imageClient?.close();
      _imageClient = null;
      _imageClientToken = null;
      _pendingImages.clear();
      _recentImages.clear();
      _recentBytes = 0;
    }
  });
  if (_imageClient == null || _imageClientToken != token) {
    _imageClient?.close();
    _pendingImages.clear();
    _recentImages.clear();
    _recentBytes = 0;
    _imageClientToken = token;
    _imageClient = http.Client();
  }
  return _imageClient!;
}
Future<Uint8List> ccAuthorizedImageBytes(String storageKey, {String? expectedToken}) async {
  final token = _sessionToken();
  if (token != expectedToken) throw StateError('Image session changed');
  final client = _clientForSession(token);
  final now = DateTime.now();
  for (final key in _recentImages.keys.toList()) {
    if (!_recentImages[key]!.expires.isAfter(now)) _removeRecent(key);
  }
  final recent = _recentImages[storageKey];
  if (recent != null) return Uint8List.fromList(recent.bytes);
  final existing = _pendingImages[storageKey];
  if (existing != null) {
    final bytes = await existing;
    if (_sessionToken() != token || !identical(client, _imageClient)) {
      throw StateError('Image session changed');
    }
    return Uint8List.fromList(bytes);
  }
  final future = _fetchAuthorizedImage(storageKey, token, client);
  _pendingImages[storageKey] = future;
  try {
    final bytes = await future;
    if (_sessionToken() != token || !identical(client, _imageClient)) {
      throw StateError('Image session changed');
    }
    if (bytes.length <= _recentLimit) {
      while (_recentImages.isNotEmpty && _recentBytes + bytes.length > _recentLimit) {
        _removeRecent(_recentImages.keys.first);
      }
      final entry = _RecentImage(bytes);
      _recentImages[storageKey] = entry;
      _recentBytes += bytes.length;
      Timer(_recentLifetime, () {
        if (identical(_recentImages[storageKey], entry)) _removeRecent(storageKey);
      });
    }
    return Uint8List.fromList(bytes);
  } finally {
    if (identical(_pendingImages[storageKey], future)) _pendingImages.remove(storageKey);
  }
}
Future<Uint8List> _fetchAuthorizedImage(String storageKey, String? token, http.Client client) async {
  final response = await client.post(
    _base.replace(path: '/functions/v1/cc-saa-media-sign-r1'),
    headers: {'apikey': SecureConfig.supabasePublishableKey,
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token'},
    body: jsonEncode({'storage_key': storageKey}),
  ).timeout(const Duration(seconds: 20));
  if (response.statusCode != 200) throw StateError('Image authorization unavailable');
  final body = jsonDecode(response.body);
  final raw = body is Map ? body['signed_url'] : null;
  final signed = raw is String ? Uri.tryParse(raw) : null;
  if (signed == null || signed.scheme != 'https' || signed.origin != _base.origin ||
      signed.userInfo.isNotEmpty ||
      signed.pathSegments.join('/') != 'storage/v1/object/sign/$storageKey' ||
      (signed.queryParameters['token'] ?? '').isEmpty) {
    throw StateError('Invalid signed image response');
  }
  if (_sessionToken() != token) throw StateError('Image session changed');
  final req = http.Request('GET', signed)..followRedirects = false;
  final image = await client.send(req).timeout(const Duration(seconds: 20));
  if (image.statusCode != 200 || !(image.headers['content-type'] ?? '').startsWith('image/')) {
    await image.stream.listen((_) {}).cancel();
    throw StateError('Image download unavailable');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final part in image.stream.timeout(const Duration(seconds: 20))) {
    bytes.add(part);
    if (bytes.length > 20 * 1024 * 1024) throw StateError('Image too large');
  }
  if (_sessionToken() != token || bytes.length == 0) throw StateError('Image session changed or empty');
  return bytes.takeBytes();

}

// Provider keys are scoped to the session token and a short time window.
// No signed URLs or private bytes are written to persistent storage.
class CcSignedImageProvider extends ImageProvider<CcSignedImageProvider> {
  CcSignedImageProvider(this.storageKey) : _token = _sessionToken(),
    _window = DateTime.now().millisecondsSinceEpoch ~/ 90000;
  final String storageKey;
  final String? _token;
  final int _window;
  @override
  Future<CcSignedImageProvider> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(CcSignedImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(codec: key._load(decode), scale: 1.0);
  }
  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final bytes = await ccAuthorizedImageBytes(storageKey, expectedToken: _token);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }
  @override
  bool operator ==(Object other) => other is CcSignedImageProvider &&
    other.storageKey == storageKey && other._token == _token && other._window == _window;
  @override
  int get hashCode => Object.hash(storageKey, _token, _window);
  @override
  String toString() => 'CcSignedImageProvider';
}

ImageProvider ccImageProvider(String url, {Map<String,String>? headers}) {
  final key = ccImageStorageKey(url);
  return key == null ? NetworkImage(url, headers: headers) : CcSignedImageProvider(key);
}

Widget ccImageNetwork(String url, {Key? key, Map<String,String>? headers,
  double? width, double? height, BoxFit? fit, AlignmentGeometry alignment = Alignment.center,
  int? cacheWidth, int? cacheHeight, FilterQuality filterQuality = FilterQuality.medium,
  bool gaplessPlayback = false, ImageErrorWidgetBuilder? errorBuilder,
  ImageLoadingBuilder? loadingBuilder}) {
  final storageKey = ccImageStorageKey(url);
  if (storageKey == null) return Image.network(url, key: key, headers: headers,
    width: width, height: height, fit: fit, alignment: alignment,
    cacheWidth: cacheWidth, cacheHeight: cacheHeight, filterQuality: filterQuality,
    gaplessPlayback: gaplessPlayback, errorBuilder: errorBuilder, loadingBuilder: loadingBuilder);
  return Image(key: key, image: ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight,
    CcSignedImageProvider(storageKey)), width: width, height: height, fit: fit,
    alignment: alignment, filterQuality: filterQuality, gaplessPlayback: false,
    errorBuilder: errorBuilder, loadingBuilder: loadingBuilder);
}
