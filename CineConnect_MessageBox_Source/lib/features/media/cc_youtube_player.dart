import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// The official embedded player manages its own controls and fullscreen.
class CcYoutubePlayer extends StatefulWidget {
  const CcYoutubePlayer({super.key, required this.videoId, this.aspectRatio = 16 / 9});
  final String videoId;
  final double aspectRatio;

  @override
  State<CcYoutubePlayer> createState() => _CcYoutubePlayerState();
}

class _CcYoutubePlayerState extends State<CcYoutubePlayer> {
  late final YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: true,
      params: const YoutubePlayerParams(
        mute: false,
        showControls: true,
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => YoutubePlayer(
    controller: _controller,
    aspectRatio: widget.aspectRatio,
  );
}
