/// Pure validation and normalization rules shared by the Actor Profile UI and
/// repository. Kept free of Flutter/Supabase dependencies so these rules can
/// be unit-tested on every platform.
class ActorProfileRules {
  ActorProfileRules._();

  static const maxMediaBytes = 500 * 1024 * 1024;

  static const allowedContentTypes = <String>{
    'image/jpeg',
    'image/jpg',
    'image/jfif',
    'image/pjpeg',
    'image/pjp',
    'image/png',
    'image/webp',
    'image/avif',
    'image/heic',
    'image/heif',
    'video/mp4',
    'video/quicktime',
    'video/webm',
    'video/x-matroska',
  };

  static String? identityError({
    required String fullName,
    required String? primaryCraft,
  }) {
    if (fullName.trim().isEmpty) return 'Full name is required.';
    if (primaryCraft == null || primaryCraft.trim().isEmpty) {
      return 'Select a primary craft.';
    }
    return null;
  }

  /// Returns the primary craft first, then other selected crafts once each.
  static List<String> buildCraftKeys({
    required String? primaryCraft,
    required Iterable<String> selectedCrafts,
  }) {
    final result = <String>[];
    final primary = primaryCraft?.trim();
    if (primary != null && primary.isNotEmpty) result.add(primary);
    for (final raw in selectedCrafts) {
      final key = raw.trim();
      if (key.isNotEmpty && !result.contains(key)) result.add(key);
    }
    return result;
  }

  static bool isAllowedContentType(String contentType) =>
      allowedContentTypes.contains(contentType.trim().toLowerCase());

  static bool isValidMediaSize(int byteCount) =>
      byteCount > 0 && byteCount <= maxMediaBytes;

  /// Accepts storage keys, public URLs, and UUID asset identifiers.
  static bool isValidAssetId(String assetId) {
    final key = assetId.trim();
    if (key.isEmpty) return false;
    if (key.startsWith('http://') || key.startsWith('https://')) return true;
    if (key.contains('/')) return true;
    return RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(key);
  }
}
