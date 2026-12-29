import 'package:flutter/material.dart';
import 'package:cine_connect/theme/runtime_theme.dart';

class YourInterestsSection extends StatelessWidget {
  final List<Map<String, dynamic>> interests;
  final Map<String, IconData> icons;
  final Map<String, String> destinations;
  final String Function(String, String) translate;
  final String? Function(String) mediaUriForKey;
  final ValueChanged<String> onOpenFeature;
  final VoidCallback onOpenAllCrafts;

  const YourInterestsSection({
    super.key,
    required this.interests,
    required this.icons,
    required this.destinations,
    required this.translate,
    required this.mediaUriForKey,
    required this.onOpenFeature,
    required this.onOpenAllCrafts,
  });

  // Canonical keys for known feature catalog entries.
  // UI translation keys are owned by Flutter localization, not the database.
  static const Map<String, String> _translationKeys = {
    'actors': 'craft.title.actors',
    'directors': 'craft.title.directors',
    'dop': 'craft.title.dop',
    'cinematography': 'craft.title.dop',
    'script_writers': 'craft.title.script_writers',
    'writers_lyricist': 'craft.title.script_writers',
    'movie_reviews': 'craft.title.movie_reviews',
  };

  Widget _buildInterestTile(Map<String, dynamic> interest) {
    final featureKey = (interest['feature_key'] ?? '')
        .toString()
        .trim()
        .toLowerCase();

    final rawLabel = (interest['label'] ?? featureKey).toString();
    final translationKey = _translationKeys[featureKey] ??
        _fallbackTranslationKey(rawLabel);

    final label = translate(
      translationKey,
      rawLabel,
    );

    final iconKey = (interest['icon_key'] ?? '').toString();
    final icon = icons[iconKey] ?? Icons.movie_outlined;
    final iconType = (interest['icon_type'] ?? 'material').toString();
    final storageKey = (interest['media_storage_key'] ?? '').toString();
    final imageUrl = iconType == 'image' ? mediaUriForKey(storageKey) : null;
    final destination = destinations[featureKey];

    final isMoreCrafts = featureKey.contains('more') || 
                         featureKey.contains('24') || 
                         featureKey.contains('crafts') || 
                         rawLabel.toLowerCase().contains('more');

    return _InterestTile(
      label: label,
      // Match the built-in four-square More icon used by Explore Services.
      // Only this navigation tile ignores its database-supplied image.
      icon: isMoreCrafts ? Icons.window_rounded : icon,
      imageUrl: isMoreCrafts ? null : imageUrl,
      onTap: isMoreCrafts
          ? onOpenAllCrafts
          : (destination == null
              ? () => onOpenFeature(rawLabel)
              : () => onOpenFeature(destination)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (interests.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                translate(
                  'home.your_interests',
                  'Explore Your Crafts',
                ),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final colWidth = constraints.maxWidth / 4;
            final columnCount = (interests.length / 2).ceil();

            return SizedBox(
              height: 182,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: columnCount,
                itemBuilder: (context, colIndex) {
                  // Row-major horizontal serial ordering across 4-item screen pages
                  final page = colIndex ~/ 4;
                  final colInPage = colIndex % 4;

                  final topIndex = (page * 8) + colInPage;
                  final bottomIndex = (page * 8) + 4 + colInPage;

                  final topItem = topIndex < interests.length ? interests[topIndex] : null;
                  final bottomItem = bottomIndex < interests.length ? interests[bottomIndex] : null;

                  return SizedBox(
                    width: colWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (topItem != null) _buildInterestTile(topItem),
                        if (topItem == null) const SizedBox(height: 84),
                        const SizedBox(height: 14),
                        if (bottomItem != null) _buildInterestTile(bottomItem),
                        if (bottomItem == null) const SizedBox(height: 84),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  static String _fallbackTranslationKey(String label) {
    final slug = label
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');

    return 'craft.title.$slug';
  }
}

class _InterestTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? imageUrl;
  final VoidCallback? onTap;

  const _InterestTile({
    required this.label,
    required this.icon,
    this.imageUrl,
    this.onTap,
  });

  Widget _fallbackIcon(BuildContext context) => Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [
              RuntimeTheme.paint(context, Color(0xFF2D1F45), 'surface'),
              RuntimeTheme.paint(context, Color(0xFF1F172E), 'surface'),
            ],
          ),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          color: RuntimeTheme.paint(context, Color(0xFF8B20F5), 'primary'),
          size: 24,
        ),
      );

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: SizedBox(
          width: 76,
          height: 84,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RuntimeTheme.paint(context, Color(0xFF1F172E), 'surface'),
                  border: Border.all(color: RuntimeTheme.paint(context, Color(0xFF2B223B), 'border'), width: 1.2),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageUrl == null
                    ? _fallbackIcon(context)
                    : Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        cacheWidth: 156,
                        filterQuality: FilterQuality.low,
                        gaplessPlayback: true,
                        errorBuilder: (context, error, stackTrace) {
                          debugPrint(
                            '[HOME INTEREST ICON] '
                            'Failed to load $imageUrl: $error',
                          );
                          return _fallbackIcon(context);
                        },
                        loadingBuilder: (_, child, progress) =>
                            progress == null ? child : _fallbackIcon(context),
                      ),
              ),
              SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: RuntimeTheme.paint(context, Colors.white, 'text'),
                ),
              ),
            ],
          ),
        ),
      );
}
