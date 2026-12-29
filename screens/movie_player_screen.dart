import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:cine_connect/data/cine_repository.dart';
import 'package:cine_connect/features/media/cc_youtube_link.dart';
import 'package:cine_connect/features/media/cc_youtube_player.dart';

/// Routes YouTube links to the embedded player, direct media to the native player.
class MoviePlayerScreen extends StatefulWidget {
  final String title;
  final String movieKey;
  final String? experienceId;

  const MoviePlayerScreen({
    super.key,
    required this.title,
    required this.movieKey,
    this.experienceId,
  });

  @override
  State<MoviePlayerScreen> createState() => _MoviePlayerScreenState();
}

class _MoviePlayerScreenState extends State<MoviePlayerScreen> {
  VideoPlayerController? _videoController;
  String? _youtubeId;
  String? _error;
  bool _initializing = true;
  bool _isFullscreen = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    final generation = ++_loadGeneration;
    final key = widget.movieKey.trim();
    if (key.isEmpty) {
      if (mounted) {
        setState(() {
          _initializing = false;
          _error = 'Video key or URL is not configured.';
        });
      }
      return;
    }

    final youtubeId = CcYoutubeLink.videoId(key);
    if (youtubeId != null) {
      setState(() {
        _youtubeId = youtubeId;
        _initializing = false;
        _error = null;
      });
      return;
    }
    if (CcYoutubeLink.isYoutubeUrl(key)) {
      setState(() {
        _initializing = false;
        _error = 'Invalid YouTube video link.';
      });
      return;
    }

    VideoPlayerController? pending;
    try {
      final isHls = (Uri.tryParse(key)?.path ?? key).toLowerCase().endsWith('.m3u8');
      String videoUrl = key.startsWith('http')
          ? key
          : cineRepo.actorPortfolioPublicUrl(key);

      if (videoUrl.isEmpty) {
        throw StateError('Video storage URL could not be resolved.');
      }

      final candidate = VideoPlayerController.networkUrl(
        Uri.parse(videoUrl),
        formatHint: isHls ? VideoFormat.hls : null,
      );

      pending = candidate;
      await candidate.initialize().timeout(const Duration(seconds: 30));
      if (!mounted || generation != _loadGeneration) return;

      await candidate.setLooping(false);
      await candidate.setVolume(1.0);
      if (!mounted || generation != _loadGeneration) return;
      _videoController = candidate;
      pending = null;

      setState(() {
        _initializing = false;
        _error = null;
      });
      await candidate.play();
    } catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _initializing = false;
          _error = 'Unable to play this video.';
        });
      }
    } finally {
      await pending?.dispose();
    }
  }

  @override
  void dispose() {
    ++_loadGeneration;
    _videoController?.dispose();
    if (_youtubeId == null) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090A0D),
      appBar: _isFullscreen
          ? null
          : AppBar(
              backgroundColor: const Color(0xFF090A0D),
              foregroundColor: Colors.white,
              title: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      body: Center(
        child: _youtubeId != null
            ? CcYoutubePlayer(key: ValueKey(_youtubeId), videoId: _youtubeId!)
            : _initializing
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  CircularProgressIndicator(color: Color(0xFFD6AE63)),
                  SizedBox(height: 14),
                  Text('Loading video…', style: TextStyle(color: Colors.white70)),
                ],
              )
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.orangeAccent,
                          size: 42,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _initializing = true;
                              _error = null;
                            });
                            _initializePlayer();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio,
                    child: VideoPlayer(_videoController!),
                  ),
      ),
    );
  }
}
