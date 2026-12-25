import 'package:cine_connect/widgets/cc_signed_image.dart';
import 'package:flutter/material.dart';
import '../../theme/runtime_theme.dart';

/// Reuses the same ResizeImage provider as ccImageNetwork(cacheWidth: ...).
/// Failed requests count as settled; the caller's errorBuilder renders its
/// regular fallback icon. Workers run concurrently, with bounded decoding.
Future<void> prewarmCinematicThumbnails({
  required BuildContext context,
  required Iterable<String> imageUrls,
  required int cacheWidth,
  required void Function(int completed, int total) onProgress,
  int maxConcurrent = 5,
}) async {
  final urls = imageUrls
      .where((url) => url.startsWith('https://') || url.startsWith('http://'))
      .toSet()
      .toList(growable: false);
  if (urls.isEmpty) {
    if (context.mounted) onProgress(0, 0);
    return;
  }
  var next = 0;
  var completed = 0;
  Future<void> worker() async {
    while (context.mounted && next < urls.length) {
      final url = urls[next++];
      try {
        await precacheImage(
          ResizeImage.resizeIfNeeded(cacheWidth, null, ccImageProvider(url)),
          context,
        ).timeout(const Duration(seconds: 10));
      } catch (_) {
// Error fallback is handled by the destination tile.
      }
      completed++;
      if (context.mounted) onProgress(completed, urls.length);
    }
  }

  final workers = urls.length < maxConcurrent ? urls.length : maxConcurrent;
  await Future.wait(List.generate(workers, (_) => worker()));
}

/// Cinematic empty-stage presentation while a More / View All destination
/// fetches its records and resolves the thumbnails it will actually display.
class CinematicMediaLoader extends StatelessWidget {
  const CinematicMediaLoader({
    super.key,
    required this.title,
    required this.phase,
    required this.progress,
    this.completed = 0,
    this.total = 0,
    this.indeterminate = false,
  });
  final String title;
  final String phase;
  final double progress;
  final int completed;
  final int total;

  /// Used only during authenticated account checks, before measured Home tasks.
  final bool indeterminate;

  @override
  Widget build(BuildContext context) {
    final runtime = RuntimeTheme.of(context);
    Color paint(Color original,String key) => RuntimeTheme.uiPaint(context,original,key);
    TextStyle style(String role, TextStyle original) => RuntimeTheme.uiTypography(context,role,'loaderText',original);
    final value = progress.clamp(0.0, 1.0);
    final pct = (value * 100).round();
    return Center(
      child: Container(
        width: 440,
        constraints: const BoxConstraints(minHeight: 270),
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        decoration: BoxDecoration(
          gradient: runtime == null ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF21112F), Color(0xFF100A1B), Color(0xFF180D25)],
          ) : null,
          color: runtime?.uiColor('loaderSurface'),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: paint(const Color(0xFF663B8C),'loaderBorder'), width: 1),
          boxShadow: runtime == null ? const [BoxShadow(color: Color(0x33000000), blurRadius: 22)] : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 90,
              height: 90,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 86,
                    height: 86,
                    child: CircularProgressIndicator(
                      value: indeterminate ? null : value,
                      strokeWidth: 4.5,
                      strokeCap: StrokeCap.round,
                      backgroundColor: paint(const Color(0xFF3B254E),'loaderTrack'),
                      valueColor:
                          AlwaysStoppedAnimation(paint(const Color(0xFFB76AFF),'loaderAccent')),
                    ),
                  ),
                  const Icon(Icons.movie_creation_outlined,
                      size: 35, color: Color(0xFFD6AE63)),
                ],
              ),
            ),
            const SizedBox(height: 17),
            Text('CINE CONNECT',
                style: style('loaderCount',TextStyle(
                  letterSpacing: 3.2,
                  color: Color(0xFFD6AE63),
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  fontFamily: runtime == null ? 'Roboto' : null,
                  decoration: TextDecoration.none,
                ))),
            const SizedBox(height: 8),
            Text(title,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: style('loaderTitle',TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontFamily: runtime == null ? 'Roboto' : null,
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.w800,
                ))),
            const SizedBox(height: 7),
            Text(phase,
                textAlign: TextAlign.center,
                style: style('loaderMessage',TextStyle(
                    color: Color(0xFFCCB5DD),
                    fontSize: 12,
                    fontFamily: runtime == null ? 'Roboto' : null,
                    decoration: TextDecoration.none))),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: indeterminate ? null : value,
                minHeight: 6,
                backgroundColor: paint(const Color(0xFF382346),'loaderTrack'),
                valueColor: AlwaysStoppedAnimation(paint(const Color(0xFFAD4DFF),'loaderAccent')),
              ),
            ),
            if (!indeterminate) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text(
                      total > 0
                          ? '$completed / $total assets ready'
                          : 'Preparing collection',
                      style: style('loaderCount',TextStyle(
                          color: Colors.white60,
                          fontSize: 11,
                          fontFamily: runtime == null ? 'Roboto' : null,
                          decoration: TextDecoration.none)))),
                  Text('$pct%',
                      style: style('loaderCount',TextStyle(
                        color: Color(0xFFE5C8FF),
                        fontSize: 12,
                        fontFamily: runtime == null ? 'Roboto' : null,
                        decoration: TextDecoration.none,
                        fontWeight: FontWeight.w700,
                      ))),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The original Cine Connect welcome-card styling, with an actual loading
/// ring around the movie icon and the completed/total progress percentage inside.
/// Only used after authentication; More/View All keeps CinematicMediaLoader.
class CineConnectWelcomeProgress extends StatelessWidget {
  const CineConnectWelcomeProgress({
    super.key,
    required this.name,
    required this.indeterminate,
    required this.completed,
    required this.total,
    required this.phase,
  });

  final String name;
  final bool indeterminate;
  final int completed;
  final int total;
  final String phase;

  @override
  Widget build(BuildContext context) {
    final runtime = RuntimeTheme.of(context);
    Color paint(Color original,String key) => RuntimeTheme.uiPaint(context,original,key);
    TextStyle style(String role, TextStyle original) => RuntimeTheme.uiTypography(context,role,'loaderText',original);
    final safeTotal = total < 0 ? 0 : total;
    final safeDone = completed.clamp(0, safeTotal);
    final progress = safeTotal == 0 ? null : safeDone / safeTotal;
    const plain = TextDecoration.none;
    final displayName =
        name.trim().isEmpty ? 'Cinema Professional' : name.trim();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: runtime == null ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF29103F), Color(0xFF150C20), Color(0xFF210D30)],
          ) : null,
          color: runtime?.uiColor('loaderSurface'),
          border: Border.all(color: paint(const Color(0xFFC04BFF),'loaderBorder'), width: 1.4),
          boxShadow: runtime == null ? const [BoxShadow(color: Color(0x668B20F5), blurRadius:17,spreadRadius:1)] : null,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: runtime == null ? const LinearGradient(
                              colors: [Color(0xFF381455), Color(0xFF150B24)],
                            ) : null,
                          color: runtime?.uiColor('loaderSurface'),
                          ),
                        ),
                        SizedBox(
                          width: 68,
                          height: 68,
                          child: CircularProgressIndicator(
                            value: indeterminate ? null : progress,
                            strokeWidth: 3.5,
                            strokeCap: StrokeCap.round,
                            backgroundColor: paint(const Color(0xFF593071),'loaderTrack'),
                            valueColor:
                                AlwaysStoppedAnimation(paint(const Color(0xFFC878FF),'loaderAccent')),
                          ),
                        ),
                        if (indeterminate || safeTotal == 0)
                          Icon(Icons.movie_filter_rounded,
                              color: paint(const Color(0xFFD68BFF),'loaderAccent'), size: 33)
                        else
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.movie_filter_rounded,
                                  color: paint(const Color(0xFFD68BFF),'loaderAccent'), size: 22),
                              SizedBox(width: 58, height: 20, child: FittedBox(fit: BoxFit.scaleDown, child: Text('${((safeDone / safeTotal) * 100).round()}%',
                                  maxLines: 1,
                                  style: style('loaderCount',TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    fontFamily: runtime == null ? 'Roboto' : null,
                                    decoration: plain,
                                  ))))),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                      width: 1, height: 60, color: paint(const Color(0xFF69447B),'loaderBorder')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Welcome back to Cine Connect,',
                            maxLines: 2,
                            style: style('loaderTitle',TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontFamily: runtime == null ? 'Roboto' : null,
                                decoration: plain,
                                fontWeight: FontWeight.w700))),
                        const SizedBox(height: 3),
                        Text('${displayName.toUpperCase()}!',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: style('loaderTitle',TextStyle(
                                color: paint(const Color(0xFFC878FF),'loaderAccent'),
                                fontSize: 18,
                                fontFamily: runtime == null ? 'Roboto' : null,
                                decoration: plain,
                                fontWeight: FontWeight.w900))),
                        const SizedBox(height: 4),
                        Text('Your cinema journey continues here.',
                            maxLines: 2,
                            style: style('loaderCount',TextStyle(
                                color: Color(0xFFDDD1E7),
                                fontSize: 11,
                                fontFamily: runtime == null ? 'Roboto' : null,
                                decoration: plain,
                                fontStyle: FontStyle.italic))),
                      ],
                    ),
                  ),
                  Icon(Icons.auto_awesome,
                      color: paint(const Color(0xFFCE9AFC),'loaderAccent'), size: 18),
                ],
              ),
              const SizedBox(height: 12),
// Unified post-auth status, not the separate More/View All loader.
// Full card width ensures the doubled font does not clip on phones.
              SizedBox(
                width: double.infinity,
                child: Text(
                  phase,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  maxLines: 3,
                  style: style('loaderMessage',TextStyle(
                    color: Color(0xFFE5C8FF),
                    fontFamily: runtime == null ? 'Roboto' : null,
                    fontSize: 22, // Exactly twice the original 11 px.
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                    decoration: plain,
                  )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
