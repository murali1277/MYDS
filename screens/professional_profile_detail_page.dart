import 'package:flutter/material.dart';
import 'professional_profile_details_screen.dart';

/// Backwards-compatible route wrapper. Existing callers of
/// ProfessionalProfileDetailPage now use the same cinematic profile screen.
class ProfessionalProfileDetailPage extends StatelessWidget {
  final Map<String, dynamic> profile;
  final String languageCode;

  const ProfessionalProfileDetailPage({
    super.key,
    required this.profile,
    this.languageCode = 'en',
  });

  @override
  Widget build(BuildContext context) => ProfessionalProfileDetailsScreen(
        profile: profile,
        languageCode: languageCode,
      );
}
