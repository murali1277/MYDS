import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:flutter/services.dart' show PlatformException, SystemChrome, SystemUiMode, DeviceOrientation;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cc_youtube_link.dart';
import 'cc_youtube_player.dart';

enum CcShowreelSource {
  youtubeShort('YouTube Short', 'youtube_short', 9 / 16),
  youtubeVideo('YouTube Video', 'youtube_video', 16 / 9),
  instagramReel('Instagram Reel', 'instagram_reel', 9 / 16);
  const CcShowreelSource(this.label, this.apiKey, this.ratio);
  final String label, apiKey;
  final double ratio;
}

class CcExternalShowreel {
  const CcExternalShowreel(this.source, this.id, this.title, {this.thumbnailUrl, this.previewUrl});
  final String? thumbnailUrl, previewUrl;
  final CcShowreelSource source;
  final String id, title;
  String get identity => source == CcShowreelSource.instagramReel ? 'ig:$id' : 'yt:$id';
  String get url => switch (source) {
    CcShowreelSource.youtubeShort => 'https://www.youtube.com/shorts/$id',
    CcShowreelSource.youtubeVideo => 'https://www.youtube.com/watch?v=$id',
    CcShowreelSource.instagramReel => 'https://www.instagram.com/reel/$id/',
  };
  static CcExternalShowreel? parse(String value, String title, {String? thumbnailUrl, String? previewUrl}) {
    final u = Uri.tryParse(value);
    if (u == null || u.scheme != 'https' || u.userInfo.isNotEmpty || u.hasPort) return null;
    final id = CcYoutubeLink.videoId(value);
    if (id != null) return CcExternalShowreel(
      u.pathSegments.isNotEmpty && u.pathSegments.first == 'shorts' ? CcShowreelSource.youtubeShort : CcShowreelSource.youtubeVideo, id, title, thumbnailUrl: thumbnailUrl);
    if ({'instagram.com','www.instagram.com'}.contains(u.host) && u.pathSegments.where((s) => s.isNotEmpty).length == 2 && u.pathSegments.first == 'reel') {
      final code = u.pathSegments[1];
      if (RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(code)) return CcExternalShowreel(CcShowreelSource.instagramReel, code, title, thumbnailUrl: thumbnailUrl, previewUrl: previewUrl);
    }
    return null;
  }
}

class CcExternalShowreelPlayer extends StatelessWidget {
  const CcExternalShowreelPlayer({super.key, required this.item, this.ownerAccess = false, this.fullscreen = false});
  final CcExternalShowreel item;
  final bool ownerAccess, fullscreen;
  @override
  Widget build(BuildContext context) => item.source == CcShowreelSource.instagramReel
      ? _ResolvedInstagram(key: ValueKey(item.url), item: item, ownerAccess: ownerAccess, thumbnail: false, fullscreen: fullscreen)
      : Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: fullscreen ? double.infinity : item.source.ratio < 1 ? 270 : 720),
          child: CcYoutubePlayer(key: ValueKey(item.url), videoId: item.id, aspectRatio: item.source.ratio)));
}

// Shared playback route; selection previews remain inline.
Future<void> ccOpenExternalFullscreen(BuildContext context, CcExternalShowreel item, {required bool ownerAccess}) async {
  await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => _CcExternalFullscreen(item: item, ownerAccess: ownerAccess)));
}
class _CcExternalFullscreen extends StatefulWidget {
  const _CcExternalFullscreen({required this.item, required this.ownerAccess});
  final CcExternalShowreel item;
  final bool ownerAccess;
  @override
  State<_CcExternalFullscreen> createState() => _CcExternalFullscreenState();
}
class _CcExternalFullscreenState extends State<_CcExternalFullscreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(widget.item.source == CcShowreelSource.youtubeVideo
      ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
      : const [DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.black,
    body: Stack(fit: StackFit.expand, children: [
      Center(child: CcExternalShowreelPlayer(item: widget.item, ownerAccess: widget.ownerAccess, fullscreen: true)),
      Positioned(top: 0, left: 0, child: SafeArea(child: IconButton(
        tooltip: 'Exit full screen', color: Colors.white, icon: const Icon(Icons.arrow_back),
        style: IconButton.styleFrom(backgroundColor: Colors.black54),
        onPressed: () => Navigator.of(context).pop(),
      ))),
    ]));
}

// API-provided CDN URLs only; no scraping or alteration of Instagram embeds.
bool _trustedInstagramCdn(Uri uri) {
  final h = uri.host.toLowerCase();
  return uri.scheme == 'https' && !uri.hasPort && uri.userInfo.isEmpty &&
      (h == 'cdninstagram.com' || h.endsWith('.cdninstagram.com') ||
       h == 'fbcdn.net' || h.endsWith('.fbcdn.net'));
}

// Owner-only, transient preview. The saved profile continues using the permalink.
class _AuthorizedInstagramPreview extends StatefulWidget {
  const _AuthorizedInstagramPreview({super.key, required this.item, this.onReady, this.onRetry, this.fullscreen = false});
  final CcExternalShowreel item;
  final ValueChanged<bool>? onReady;
  final VoidCallback? onRetry;
  final bool fullscreen;
  @override
  State<_AuthorizedInstagramPreview> createState() => _AuthorizedInstagramPreviewState();
}

class _AuthorizedInstagramPreviewState extends State<_AuthorizedInstagramPreview> {
  VideoPlayerController? _video;
  bool _fallback = false;
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    final uri = Uri.tryParse(widget.item.previewUrl ?? '');
    if (uri == null || !_trustedInstagramCdn(uri)) {
      _fallback = true;
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    _video = controller;
    controller.addListener(_onVideo);
    _initialize(controller);
  }
  Future<void> _initialize(VideoPlayerController controller) async {
    try {
      await controller.initialize();
      if (!mounted || _video != controller) return;
      setState(() => _ready = true);
      widget.onReady?.call(true);
      if (widget.fullscreen && mounted && _video == controller) await controller.play();
    } catch (_) {
      if (mounted && _video == controller) _unavailable();
    }
  }
  void _onVideo() {
    if (!mounted) return;
    final controller = _video;
    if (controller == null) return;
    if (controller.value.hasError) {
      _unavailable();
      return;
    }
    if (_ready) setState(() {});
  }
  void _unavailable() {
    final controller = _video;
    _video = null;
    controller?.removeListener(_onVideo);
    controller?.dispose();
    if (mounted) { setState(() { _fallback = true; _ready = false; }); widget.onReady?.call(false); }
  }
  @override
  void dispose() {
    final controller = _video;
    _video = null;
    controller?.removeListener(_onVideo);
    controller?.dispose();
    super.dispose();
  }
  Future<void> _toggle() async {
    final controller = _video;
    if (controller == null || !_ready) return;
    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        if (controller.value.duration > Duration.zero && controller.value.position >= controller.value.duration) await controller.seekTo(Duration.zero);
        if (!mounted || _video != controller) return;
        await controller.play();
      }
    } catch (_) {
      if (mounted && _video == controller) _unavailable();
    }
  }
  @override
  Widget build(BuildContext context) {
    if (_fallback) return Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Video-only Reel playback unavailable. Select another Reel or reload the catalogue.'),
      if (widget.onRetry != null) TextButton(onPressed: widget.onRetry, child: const Text('Retry playback')),
    ]);
    final controller = _video;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: widget.fullscreen ? double.infinity : 270),
        child: AspectRatio(aspectRatio: widget.fullscreen && _ready && controller != null ? controller.value.aspectRatio : 9 / 16, child: ColoredBox(color: Colors.black,
          child: !_ready || controller == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(alignment: Alignment.center, children: [
                Center(child: AspectRatio(aspectRatio: controller.value.aspectRatio, child: VideoPlayer(controller))),
                Center(child: IconButton(iconSize: 48, color: Colors.white,
                  tooltip: controller.value.isPlaying ? 'Pause' : 'Play',
                  onPressed: _toggle,
                  icon: Icon(controller.value.isPlaying ? Icons.pause_circle_outline : Icons.play_circle_outline))),
                Align(alignment: Alignment.bottomCenter, child: VideoProgressIndicator(controller, allowScrubbing: true)),
              ]),
        )),
      )),
    ]);
  }
}

// Resolve only through the signed-in owner's existing, device-local connection.
// Never save a CDN URL or provider credential in profile data.
Future<CcExternalShowreel?> _resolveInstagram(CcExternalShowreel item, String uid) async {
  final db = Supabase.instance.client;
  if (db.auth.currentUser?.id != uid) return null;
  const storage = FlutterSecureStorage();
  final key = 'cc.provider.obeddyfaptdyrhjfsedu.v2.$uid.instagram';
  final raw = await storage.read(key: key);
  if (raw == null || db.auth.currentUser?.id != uid) return null;
  final data = jsonDecode(raw);
  if (data is! Map || data['ticket'] is! String || data['verifier'] is! String) return null;
  String? cursor;
  final seen = <String>{};
  // Bound requests for very large catalogues. No cross-user lookup or cache.
  for (var page = 0; page < 10; page++) {
    if (db.auth.currentUser?.id != uid || await storage.read(key: key) != raw) return null;
    final response = await db.functions.invoke('cc-showreel-catalogue', body: {
      'action': 'list', 'source': 'instagram_reel', 'ticket': data['ticket'], 'verifier': data['verifier'],
      if (cursor != null) 'cursor': cursor,
    });
    if (db.auth.currentUser?.id != uid || await storage.read(key: key) != raw) return null;
    final result = response.data;
    if (response.status != 200 || result is! Map || result['items'] is! List) return null;
    for (final row in result['items'] as List) {
      if (row is! Map || row['embeddable'] != true) continue;
      final found = CcExternalShowreel.parse('${row['url'] ?? ''}', item.title,
        thumbnailUrl: row['thumbnail_url'] is String ? row['thumbnail_url'] as String : null,
        previewUrl: row['preview_url'] is String ? row['preview_url'] as String : null);
      if (found != null && found.url == item.url && _hasDirectVideo(found)) return found;
    }
    cursor = result['next_cursor'] is String ? result['next_cursor'] as String : null;
    if (cursor == null || !seen.add(cursor)) break;
  }
  return null;
}

bool _hasDirectVideo(CcExternalShowreel item) {
  final u = Uri.tryParse(item.previewUrl ?? '');
  return u != null && _trustedInstagramCdn(u);
}

class CcExternalShowreelThumbnail extends StatelessWidget {
  const CcExternalShowreelThumbnail({super.key, required this.item, this.ownerAccess = false});
  final CcExternalShowreel item;
  final bool ownerAccess;
  @override
  Widget build(BuildContext context) => item.source == CcShowreelSource.instagramReel
      ? _ResolvedInstagram(key: ValueKey(item.url), item: item, ownerAccess: ownerAccess, thumbnail: true)
      : _mediaThumbnail(item);
}

Widget _mediaThumbnail(CcExternalShowreel item) {
  final instagram = item.source == CcShowreelSource.instagramReel;
  final raw = item.thumbnailUrl ?? (instagram ? '' : 'https://i.ytimg.com/vi/${item.id}/mqdefault.jpg');
  final uri = Uri.tryParse(raw);
  final trusted = uri != null && uri.scheme == 'https' && !uri.hasPort && uri.userInfo.isEmpty &&
      (instagram ? _trustedInstagramCdn(uri) : {'i.ytimg.com','img.youtube.com','i9.ytimg.com'}.contains(uri.host));
  Widget fallback() => const ColoredBox(color: Color(0xFF27232D), child: Center(child: Icon(Icons.play_circle_outline)));
  return ClipRRect(borderRadius: BorderRadius.circular(6), child: trusted
      ? Image.network(uri.toString(), fit: BoxFit.cover, cacheWidth: instagram ? 162 : 288,
          errorBuilder: (context, error, stackTrace) => fallback(),
          loadingBuilder: (context, child, progress) => progress == null ? child : fallback())
      : fallback());
}

class _ResolvedInstagram extends StatefulWidget {
  const _ResolvedInstagram({super.key, required this.item, required this.ownerAccess, required this.thumbnail, this.fullscreen = false});
  final CcExternalShowreel item;
  final bool ownerAccess, thumbnail, fullscreen;
  @override
  State<_ResolvedInstagram> createState() => _ResolvedInstagramState();
}
class _ResolvedInstagramState extends State<_ResolvedInstagram> {
  Future<CcExternalShowreel?>? _future;
  String? _uid;
  StreamSubscription<AuthState>? _auth;
  @override
  void initState() {
    super.initState();
    _start();
    if (Supabase.instance.isInitialized) {
      final db = Supabase.instance.client;
      _auth = db.auth.onAuthStateChange.listen((_) {
        if (mounted && db.auth.currentUser?.id != _uid) setState(() { _uid = null; _future = null; });
      });
    }
  }
  void _start() {
    _uid = Supabase.instance.isInitialized ? Supabase.instance.client.auth.currentUser?.id : null;
    final uid = _uid;
    _future = widget.ownerAccess && uid != null ? _resolveInstagram(widget.item, uid) : null;
  }
  @override
  void didUpdateWidget(covariant _ResolvedInstagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.url != widget.item.url || oldWidget.ownerAccess != widget.ownerAccess) _start();
  }
  @override
  void dispose() { _auth?.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (!widget.ownerAccess || _uid == null || !Supabase.instance.isInitialized || Supabase.instance.client.auth.currentUser?.id != _uid) {
      return widget.thumbnail ? _mediaThumbnail(widget.item) : Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Video-only Instagram playback is not available for this viewer.'),
        TextButton(onPressed: () async {
          try {
            if (await launchUrl(Uri.parse(widget.item.url), mode: LaunchMode.externalApplication)) return;
          } catch (_) {}
          if (context.mounted) CineConnectMessageBox.show(context, message: 'Could not open Instagram.', type: CineConnectMessageType.error);
        }, child: const Text('Open on Instagram')),
      ]);
    }
    return FutureBuilder<CcExternalShowreel?>(future: _future, builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      final resolved = snapshot.data;
      if (widget.thumbnail) return _mediaThumbnail(resolved ?? widget.item);
      if (resolved == null || snapshot.hasError) return Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Reel unavailable. Check your Instagram connection and try again.'),
        TextButton(onPressed: () => setState(_start), child: const Text('Retry')),
      ]);
      return _AuthorizedInstagramPreview(key: ValueKey(resolved.previewUrl), item: resolved, fullscreen: widget.fullscreen, onRetry: () => setState(_start));
    });
  }
}

/// Uses an authenticated catalogue function and device-local encrypted
/// connection tickets. Provider application secrets remain server-side.
class CcShowreelPicker extends StatefulWidget {
  const CcShowreelPicker({super.key, required this.source, this.project = false});
  final CcShowreelSource source;
  final bool project;
  @override
  State<CcShowreelPicker> createState() => _CcShowreelPickerState();
}
class _CcShowreelPickerState extends State<CcShowreelPicker> {
  List<CcExternalShowreel> items = [];
  CcExternalShowreel? selected;
  bool _instagramReady = false;
  String? error, nextCursor;
  bool busy = false;
  String? ticket, verifier, connectedUser;
  static const _storage = FlutterSecureStorage();
  StreamSubscription<AuthState>? _authSubscription;
  String get _providerKey => widget.source == CcShowreelSource.instagramReel ? 'instagram' : 'youtube';
  String _storageKey(String uid) => 'cc.provider.obeddyfaptdyrhjfsedu.v2.$uid.$_providerKey';
  @override
  void initState() {
    super.initState();
    final db = Supabase.instance.client;
    final initialUser = db.auth.currentUser?.id;
    _authSubscription = db.auth.onAuthStateChange.listen((event) {
      if (mounted && db.auth.currentUser?.id != initialUser) {
        setState(() { ticket = null; verifier = null; connectedUser = null; selected = null; items.clear(); nextCursor = null; });
        Navigator.maybePop(context);
      }
    });
    _restore();
  }
  @override
  void dispose() { _authSubscription?.cancel(); super.dispose(); }
  Future<void> _persist(String uid, String value, String proofSecret) async {
    if (Supabase.instance.client.auth.currentUser?.id != uid) return;
    await _storage.write(key: _storageKey(uid), value: jsonEncode({'ticket': value, 'verifier': proofSecret}));
  }
  Future<void> _restore() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => busy = true);
    try {
      final stored = await _storage.read(key: _storageKey(uid));
      if (!mounted || Supabase.instance.client.auth.currentUser?.id != uid) return;
      if (stored != null) {
        final data = jsonDecode(stored);
        if (data is Map && data['ticket'] is String && data['verifier'] is String) {
          setState(() { ticket = data['ticket'] as String; verifier = data['verifier'] as String; connectedUser = uid; });
        }
      }
    } catch (_) { if (mounted) setState(() => error = 'Could not restore secure connection. Connect again.'); }
    finally { if (mounted) setState(() => busy = false); }
    if (mounted && ticket != null) await load();
  }
  Future<void> _forget() async {
    if (busy) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => busy = true);
    try {
      await _storage.delete(key: _storageKey(uid));
      if (mounted) setState(() { ticket = null; verifier = null; connectedUser = null; selected = null; items.clear(); nextCursor = null; error = null; });
    } catch (_) { if (mounted) setState(() => error = 'Could not remove saved connection. Retry.'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  String get providerName => widget.source == CcShowreelSource.instagramReel ? 'Instagram' : 'YouTube';
  String message(Object e) {
    final details = e is FunctionException ? e.details : null;
    final code = details is Map ? details['code'] : null;
    switch (code) {
      case 'YOUTUBE_NOT_CONFIGURED': case 'INSTAGRAM_NOT_CONFIGURED': case 'SERVER_NOT_CONFIGURED':
        return '$providerName connection is not configured on Cine Connect yet.';
      case 'SIGN_IN_REQUIRED': return 'Please sign in to Cine Connect again.';
      case 'CONNECT_REQUIRED': case 'PROVIDER_ACCESS_DENIED':
        return 'Account permission expired or denied. Connect $providerName again.';
      default: return 'Unable to access $providerName. Connect again or retry.';
    }
  }
  Future<void> connect() async {
    if (busy) return;
    setState(() { busy = true; error = null; selected = null; items.clear(); nextCursor = null; ticket = null; });
    var stage = 'request authorization';
    try {
      final db = Supabase.instance.client;
      final uid = db.auth.currentUser?.id;
      if (uid == null) throw StateError('Sign in required');
      final rng = Random.secure();
      final secret = base64UrlEncode(List<int>.generate(32, (_) => rng.nextInt(256))).replaceAll('=', '');
      final proof = base64UrlEncode(sha256.convert(utf8.encode(secret)).bytes).replaceAll('=', '');
      final response = await db.functions.invoke('cc-showreel-catalogue', body: {'action': 'connect', 'source': widget.source.apiKey, 'proof': proof});
      final data = response.data;
      if (data is! Map || data['authorization_url'] is! String) throw StateError('Connection unavailable');
      final authUrl = Uri.parse(data['authorization_url'] as String);
      stage = 'validate authorization URL';
      final instagram = widget.source == CcShowreelSource.instagramReel;
      final expectedHost = instagram ? 'www.facebook.com' : 'accounts.google.com';
      final expectedPath = instagram ? '/dialog/oauth' : '/o/oauth2/v2/auth';
      if (authUrl.scheme != 'https' || authUrl.host != expectedHost || authUrl.path != expectedPath || authUrl.userInfo.isNotEmpty || authUrl.hasPort) throw StateError('Invalid authorization URL');
      stage = 'open authorization browser';
      final result = await FlutterWebAuth2.authenticate(url: authUrl.toString(), callbackUrlScheme: 'cineconnect-video');
      stage = 'receive authorization callback';
      final reply = Uri.parse(result);
      if (reply.scheme != 'cineconnect-video' || reply.host != 'callback') throw StateError('Invalid callback');
      final callbackError = reply.queryParameters['error'];
      if (callbackError != null) {
        if (mounted) setState(() => error = callbackError == 'CONSENT_CANCELLED' ? 'Authorization cancelled or denied by provider.' : 'Provider callback failed. Check Supabase OAuth callback logs.');
        return;
      }
      if (reply.queryParameters['ticket'] == null) throw StateError('Missing connection ticket');
      stage = 'save secure connection';
      if (!mounted) return;
      if (db.auth.currentUser?.id != uid) throw StateError('Account changed');
      final received = reply.queryParameters['ticket']!;
      await _persist(uid, received, secret);
      if (!mounted || db.auth.currentUser?.id != uid) return;
      setState(() { ticket = received; verifier = secret; connectedUser = uid; });
    } catch (e) {
      final reason = e is FunctionException ? message(e) : e is PlatformException ? 'Browser authorization did not complete.' : 'Connection could not complete.';
      if (mounted) setState(() => error = '$reason (Stage: $stage)');
    } finally { if (mounted) setState(() => busy = false); }
    if (mounted && ticket != null) await load();
  }
  Future<void> load({bool more = false}) async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try {
      final db = Supabase.instance.client;
      if (db.auth.currentSession == null || db.auth.currentUser?.id != connectedUser || ticket == null) throw StateError('Connect required');
      final uid = connectedUser!;
      final response = await db.functions.invoke('cc-showreel-catalogue', body: {
        'action': 'list', 'source': widget.source.apiKey, 'ticket': ticket, 'verifier': verifier, if (more) 'cursor': nextCursor,
      });
      final data = response.data;
      if (response.status != 200 || data is! Map || data['items'] is! List) throw StateError('Catalogue unavailable');
      if (!mounted || db.auth.currentUser?.id != uid) return;
      if (data['ticket'] is String) {
        final renewed = data['ticket'] as String;
        await _persist(uid, renewed, verifier!);
        if (!mounted || db.auth.currentUser?.id != uid) return;
        ticket = renewed;
      }
      final parsed = <CcExternalShowreel>[];
      for (final row in data['items'] as List) {
        if (row is! Map || row['embeddable'] != true) continue;
        final item = CcExternalShowreel.parse('${row['url'] ?? ''}', '${row['title'] ?? widget.source.label}',
          thumbnailUrl: row['thumbnail_url'] is String ? row['thumbnail_url'] as String : null,
          previewUrl: row['preview_url'] is String ? row['preview_url'] as String : null);
        if (item != null && item.source == widget.source && (item.source != CcShowreelSource.instagramReel || _hasDirectVideo(item))) parsed.add(item);
      }
      if (!mounted || db.auth.currentUser?.id != uid) return;
      setState(() {
        if (!more) { items.clear(); selected = null; _instagramReady = false; }
        final ids = items.map((e) => e.id).toSet();
        items.addAll(parsed.where((e) => ids.add(e.id)));
        nextCursor = data['next_cursor'] is String ? data['next_cursor'] as String : null;
      });
    } catch (e) {
      final details = e is FunctionException ? e.details : null;
      final code = details is Map ? details['code'] : null;
      if (code == 'CONNECT_REQUIRED') {
        final uid = connectedUser;
        if (uid != null) { try { await _storage.delete(key: _storageKey(uid)); } catch (_) {} }
        if (mounted) setState(() { ticket = null; verifier = null; connectedUser = null; items.clear(); selected = null; nextCursor = null; });
      }
      if (mounted) setState(() => error = message(e));
    } finally { if (mounted) setState(() => busy = false); }
  }
  Widget _thumbnail(CcExternalShowreel item) {
    final uri = Uri.tryParse(item.thumbnailUrl ?? '');
    final isYouTube = item.source != CcShowreelSource.instagramReel;
    final trusted = uri != null && uri.scheme == 'https' && !uri.hasPort &&
        uri.userInfo.isEmpty && (isYouTube ?
        (uri.host == 'i.ytimg.com' || uri.host == 'img.youtube.com' || uri.host == 'i9.ytimg.com') :
        _trustedInstagramCdn(uri));
    final url = trusted ? uri?.toString() : null;
    Widget fallback() => const ColoredBox(color: Color(0xFF27232D),
      child: Center(child: Icon(Icons.play_circle_outline)));
    return SizedBox(width: isYouTube ? 96 : 54, height: isYouTube ? 54 : 96, child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: url == null ? fallback() : Image.network(url,
        fit: BoxFit.cover,
        cacheWidth: isYouTube ? 288 : 162,
        errorBuilder: (context, error, stackTrace) => fallback(),
        loadingBuilder: (context, child, progress) => progress == null ? child : fallback(),
      ),
    ));
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.project ? 'Cine Connect — Project Video' : 'Cine Connect — Showreel')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [CcProviderLogo(source: widget.source), const SizedBox(width: 12), Expanded(child: Text('Select ${widget.source.label}', style: Theme.of(context).textTheme.titleMedium)), if (ticket != null) PopupMenuButton<String>(enabled: !busy, onSelected: (value) { if (value == 'switch') { connect(); } else { _forget(); } }, itemBuilder: (_) => const [PopupMenuItem(value: 'switch', child: Text('Switch account')), PopupMenuItem(value: 'forget', child: Text('Forget connection on this device'))])]),
      if (busy) const LinearProgressIndicator(),
      if (ticket == null) Text('Connect your $providerName account to browse your uploaded media.'),
      if (widget.source == CcShowreelSource.instagramReel) const Text('Instagram selection requires an eligible creator or business account. Only video Reels with authorized media access are listed.'),

      if (error != null) ...[Text(error!), if (ticket != null) TextButton(onPressed: busy ? null : () => load(), child: const Text('Retry'))],
      if (ticket == null || error != null) FilledButton(onPressed: busy ? null : connect, child: Text('Connect $providerName')),
      if (ticket != null) ...[
        Text('$providerName connection saved on this device.'),
      ],
      if (!busy && ticket != null && error == null && items.isEmpty) Text(nextCursor != null ? 'No matching media on these pages. Tap Load more to continue.' : 'No eligible media found. Check your channel uploads.'),
      if (selected != null) ...[
        if (selected!.source == CcShowreelSource.instagramReel)
          _AuthorizedInstagramPreview(key: ValueKey(selected!.previewUrl), item: selected!, onReady: (ready) { if (mounted) setState(() => _instagramReady = ready); })
        else
          CcExternalShowreelPlayer(key: ValueKey(selected!.url), item: selected!),
        Text(selected!.title),
        const SizedBox(height: 8),
        FilledButton(onPressed: busy || error != null || (selected!.source == CcShowreelSource.instagramReel && !_instagramReady) ? null : () { if (Supabase.instance.client.auth.currentUser?.id == connectedUser) Navigator.pop(context, CcExternalShowreel(selected!.source, selected!.id, selected!.title)); }, child: Text(widget.project ? 'Add to Project' : 'Add to Showreel')),
      ],
      for (final item in items) ListTile(
        leading: _thumbnail(item), title: Text(item.title),
        minVerticalPadding: 10,
        selected: selected?.id == item.id,
        onTap: () => setState(() { if (selected?.url != item.url) _instagramReady = false; selected = item; }),
      ),
      if (nextCursor != null) TextButton(onPressed: busy ? null : () => load(more: true), child: const Text('Load more')),
    ]),
  );
}


// Vector brand-style marks, bundled in code; no network requests.
class CcProviderLogo extends StatelessWidget {
  const CcProviderLogo({super.key, required this.source, this.enabled = true});
  final CcShowreelSource source;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Opacity(opacity: enabled ? 1 : .35, child: SizedBox(width: 52, height: 52, child: CustomPaint(painter: _CcLogoPainter(source))));
}
class _CcLogoPainter extends CustomPainter {
  const _CcLogoPainter(this.source);
  final CcShowreelSource source;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save(); canvas.scale(size.width / 64, size.height / 64);
    final p = Paint()..isAntiAlias = true;
    if (source == CcShowreelSource.instagramReel) {
      p.shader = const LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [Color(0xFFFFCF55), Color(0xFFF56040), Color(0xFFD62976), Color(0xFF7044D4)]).createShader(const Rect.fromLTWH(4,4,56,56));
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4,4,56,56), const Radius.circular(15)), p);
      p.shader = null; p.color = Colors.white; p.style = PaintingStyle.stroke; p.strokeWidth = 3.5;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14,14,36,36), const Radius.circular(10)), p);
      canvas.drawCircle(const Offset(32,32),9,p); p.style = PaintingStyle.fill; canvas.drawCircle(const Offset(43,21),2.8,p);
    } else {
      p.color = const Color(0xFFFF0033);
      if (source == CcShowreelSource.youtubeShort) {
        final path = Path()..moveTo(36,5)..cubicTo(51,-2,61,16,48,25)..lineTo(42,29)..cubicTo(60,33,60,49,45,56)..lineTo(28,62)..cubicTo(10,68,2,47,16,38)..lineTo(22,34)..cubicTo(5,30,5,14,20,7)..close(); canvas.drawPath(path,p);
      } else { canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(2,11,60,42),const Radius.circular(12)),p); }
      p.color=Colors.white; canvas.drawPath(Path()..moveTo(26,21)..lineTo(44,32)..lineTo(26,43)..close(),p);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _CcLogoPainter oldDelegate) => oldDelegate.source != source;
}

class CcShowreelCarousel extends StatefulWidget {
  const CcShowreelCarousel({super.key, required this.items});
  final List<Widget> items;
  @override
  State<CcShowreelCarousel> createState() => _CcShowreelCarouselState();
}
class _CcShowreelCarouselState extends State<CcShowreelCarousel> {
  final PageController controller = PageController(viewportFraction: .92);
  int index = 0;
  @override
  void didUpdateWidget(covariant CcShowreelCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (index >= widget.items.length) { index = 0; WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && controller.hasClients) controller.jumpToPage(0); }); }
  }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Column(children: [
    SizedBox(height: 290, child: PageView(controller: controller, onPageChanged: (i) => setState(() => index = i), children: widget.items)),
    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(onPressed: index > 0 ? () => controller.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_left)),
      Text('${index + 1} / ${widget.items.length}'),
      IconButton(onPressed: index + 1 < widget.items.length ? () => controller.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_right)),
    ])
  ]);
}
