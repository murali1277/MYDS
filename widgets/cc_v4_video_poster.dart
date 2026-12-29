import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cine_connect/data/cine_repository.dart';

/// Record-bound authenticated JPEG, independent of video_player/HLS startup.
/// Never place an access token or raw storage key in an Image URL.
class CcV4VideoPoster extends StatefulWidget {
  final String ownerId;
  final String kind;
  final String recordId;
  const CcV4VideoPoster({super.key, required this.ownerId,
    required this.kind, required this.recordId});

  @override
  State<CcV4VideoPoster> createState() => _CcV4VideoPosterState();
}

class _CcV4VideoPosterState extends State<CcV4VideoPoster> {
  Uint8List? _bytes;
  bool _loading = true;
  int _generation = 0;
  static final _id = RegExp(
      r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$');

  @override
  void initState() { super.initState(); _fetch(); }

  @override
  void didUpdateWidget(covariant CcV4VideoPoster oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerId != widget.ownerId ||
        oldWidget.kind != widget.kind || oldWidget.recordId != widget.recordId) {
      _fetch();
    }
  }

  Future<void> _fetch() async {
    final generation = ++_generation;
    if (mounted) setState(() { _loading = true; _bytes = null; });
    if (!_id.hasMatch(widget.ownerId) || !_id.hasMatch(widget.recordId) ||
        !['showreel', 'experience'].contains(widget.kind)) {
      if (mounted && generation == _generation) setState(() => _loading = false);
      return;
    }
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final session = Supabase.instance.client.auth.currentSession;
        if (session == null) break;
        final base = (await cineRepo.getMediaApiBaseUrl())
            .replaceAll(RegExp(r'/+$'), '');
        if (!mounted || generation != _generation) return;
        final uri = Uri.parse('$base/v1/cc-v4/profiles/'
            '${widget.ownerId}/media/${widget.kind}/${widget.recordId}/poster');
        final response = await http.get(uri, headers: {
          'Authorization': 'Bearer ${session.accessToken}',
        }).timeout(const Duration(seconds: 14));
        if (!mounted || generation != _generation) return;
        if (response.statusCode == 200 &&
            response.bodyBytes.length > 100 &&
            (response.headers['content-type'] ?? '').toLowerCase()
                .startsWith('image/jpeg')) {
          setState(() { _bytes = response.bodyBytes; _loading = false; });
          return;
        }
        // Do not retry forbidden or permanently absent records.
        if ([400, 401, 403, 404, 422].contains(response.statusCode)) break;
      } catch (_) {
        // Offline, timeout, or transient tunnel failure. Retain the retry UI.
      }
      if (attempt < 2) {
        await Future<void>.delayed(Duration(milliseconds: 550 * (attempt + 1)));
        if (!mounted || generation != _generation) return;
      }
    }
    if (mounted && generation == _generation) setState(() => _loading = false);
  }

  @override
  void dispose() { ++_generation; super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (_bytes != null) {
      return Image.memory(_bytes!, fit: BoxFit.cover,
          gaplessPlayback: true, errorBuilder: (_, __, ___) => _fallback());
    }
    return _fallback();
  }

  Widget _fallback() => ColoredBox(
    color: const Color(0xFF221A30),
    child: Center(child: _loading
        ? const CircularProgressIndicator(color: Color(0xFF8B20F5), strokeWidth: 2)
        : IconButton(
            tooltip: 'Retry video thumbnail',
            onPressed: _fetch,
            icon: const Icon(Icons.refresh_rounded,
                color: Color(0xFF8B20F5), size: 34),
          )),
  );
}
