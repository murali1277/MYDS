import 'package:flutter/material.dart';
import 'package:cine_connect/theme/runtime_theme.dart';

/// Consistent, accessible cinematic header for Cine Connect content sections.
///
/// Use immediately above the existing tile/grid/list for each section.
/// Pass localized title and subtitle strings from the calling page; this widget
/// deliberately does not perform data loading or alter navigation.
class CinematicSectionHeader extends StatelessWidget {
  const CinematicSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.topSpacing = 30,
    this.bottomSpacing = 16,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final double topSpacing;
  final double bottomSpacing;

  static const Color purple = Color(0xFF982CF7);
  static const Color iconPurple = Color(0xFFB66AFF);
  static const Color iconBackground = Color(0xFF241533);
  static const Color subtitleColor = Color(0xFFAAA0B8);
  static const Color dividerColor = Color(0xFF3D2754);

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final compact = MediaQuery.sizeOf(context).width < 360;

    return Padding(
      padding: EdgeInsets.only(top: topSpacing, bottom: bottomSpacing),
      child: Semantics(
        container: true,
        header: true,
        label: title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 4,
                  height: scaler.scale(32).clamp(32.0, 52.0),
                  decoration: BoxDecoration(
                    color: RuntimeTheme.paint(context, purple, 'primary'),
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: RuntimeTheme.paint(context, Color(0x55982CF7), 'primary'),
                        blurRadius: 9,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 10),
                Container(
                  width: compact ? 32 : 36,
                  height: compact ? 32 : 36,
                  decoration: BoxDecoration(
                    color: RuntimeTheme.paint(context, iconBackground, 'surface'),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: RuntimeTheme.paint(context, Color(0xFF402451), 'border')),
                  ),
                  child: Icon(icon, color: RuntimeTheme.paint(context, iconPurple, 'primary'), size: 18),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        softWrap: true,
                        style: TextStyle(
                          color: RuntimeTheme.paint(context, Colors.white, 'text'),
                          fontSize: compact ? 17 : 19,
                          fontWeight: FontWeight.w800,
                          height: 1.16,
                          letterSpacing: -0.25,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        subtitle,
                        softWrap: true,
                        style: TextStyle(
                          color: RuntimeTheme.paint(context, subtitleColor, 'text'),
                          fontSize: 11.5,
                          height: 1.3,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),

              ],
            ),
            SizedBox(height: 12),
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [RuntimeTheme.paint(context, dividerColor, 'border'), RuntimeTheme.paint(context, Color(0x253D2754), 'border'), Colors.transparent],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
