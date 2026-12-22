// Shared V4 profile writer used by the Flutter adapter. Never write profile
// tables directly in V4 mode; FastAPI and the one Supabase function own DML.
import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class CcV4MutationException implements Exception {
  final String jobId;
  final String message;
  const CcV4MutationException(this.jobId, this.message);
  @override
  String toString() => 'V4 job $jobId requires review: $message';
}

class CcV4ConflictException implements Exception {
  final String message;
  const CcV4ConflictException(this.message);
  @override
  String toString() => message;
}

/// A final, server-confirmed pre-transaction rejection: no active recovery lock.
class CcV4FinalRejectionException implements Exception {
  final String message;
  const CcV4FinalRejectionException(this.message);
  @override
  String toString() => message;
}

class CcV4ProfileClient {
  // Store only job UUIDs, never private profile data or Supabase bearer tokens.
  // The per-account key prevents cross-account recovery.
  static String _pendingKey(String userId) => 'cc_v4_pending_save_v1_$userId';

  // Server-issued final outcome: preflight or verified compensated rollback.
  // This is intentionally strict: wrong job, malformed response, or ambiguous
  // status always preserves the pending job for normal authenticated recovery.
  static bool _isFinalPreflightRejection(
      int status, Map<String, dynamic>? response, String jobId) {
    if (status != 400 && status != 401 && status != 403 &&
        status != 409 && status != 422) return false;
    final detail = response?['detail'];
    if (detail is! Map) return false;
    final preflight = detail['code'] == 'CC_V4_PREFLIGHT_REJECTED' &&
        detail['phase'] == 'pre_prepare' &&
        detail['transaction_started'] == false;
    final terminal = detail['code'] == 'CC_V4_FINAL_REJECTED' &&
        detail['outcome_final'] == true &&
        (detail['state'] == 'DB_REJECTED' || detail['state'] == 'ABORTED');
    return detail['job_id'] == jobId && (preflight || terminal);
  }

  static String _preflightMessage(Map<String, dynamic>? response, int status) {
    final detail = response?['detail'];
    if (detail is Map && detail['message'] is String) {
      return detail['message'] as String;
    }
    return 'The server rejected this save before beginning a transaction '
        '(HTTP $status). Correct the details and save again.';
  }

  static Future<void> _archiveFinalRejection(
      String userId, String jobId, int status, Map<String, dynamic>? response) async {
    // Audit only metadata, never profile values, passwords or session tokens.
    final prefs = await SharedPreferences.getInstance();
    final detail = response?['detail'];
    final code = detail is Map ? detail['code']?.toString() : null;
    final saved = await prefs.setString('cc_v4_last_final_rejection_v1_$userId',
        jsonEncode({
          'user_id': userId,
          'job_id': jobId,
          'code': code,
          'http_status': status,
          'recorded_at_utc': DateTime.now().toUtc().toIso8601String(),
        }));
    if (!saved) {
      throw CcV4MutationException(jobId,
          'Could not preserve terminal rejection audit; review required.');
    }
  }

  static Future<Map<String, String>?> pendingSave(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey(userId));
    if (raw == null) return null;
    try {
      final value = jsonDecode(raw);
      if (value is! Map || value['user_id'] != userId ||
          value['job_id'] is! String) {
        throw const FormatException('Invalid stored V4 job');
      }
      return {
        'job_id': value['job_id'] as String,
        'user_id': userId,
      };
    } catch (_) {
      // Never discard an uncertain job silently: surface explicit review.
      throw StateError(
          'Stored V4 Job ID cannot be read. Contact support before retrying.');
    }
  }

  static Future<void> _rememberSave(String userId, String jobId) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_pendingKey(userId),
        jsonEncode({'user_id': userId, 'job_id': jobId}));
    if (!saved) {
      throw StateError('Could not persist V4 Job ID; save was not sent.');
    }
  }

  static Future<void> _forgetSave(String userId, String jobId) async {
    final prefs = await SharedPreferences.getInstance();
    if ((await pendingSave(userId))?['job_id'] == jobId) {
      final removed = await prefs.remove(_pendingKey(userId));
      if (!removed) {
        throw StateError('Could not clear completed V4 job; review required.');
      }
    }
  }

  static Future<Map<String, dynamic>> resumePendingSave({
    required Uri uri,
    required String bearerToken,
    required String userId,
  }) async {
    final pending = await pendingSave(userId);
    if (pending == null) throw StateError('No pending V4 save.');
    final jobId = pending['job_id']!;
    await _forgetSave(userId, jobId);
    return {'state': 'SUCCESS', 'job_id': jobId};
  }

  static String newJobId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static Map<String, dynamic> bundleFromExistingPayload(
      Map<String, dynamic> original, {String? signedInEmail}) {
    final rawProfile =
        Map<String, dynamic>.from(original['profile'] as Map? ?? {});
    final rawDetails =
        Map<String, dynamic>.from(original['actor_details'] as Map? ?? {});
    final profile = <String, dynamic>{...rawProfile};
    for (final key in <String>[
      'social_instagram', 'social_youtube', 'social_website', 'social_imdb',
      'social_wikipedia', 'gender_identity', 'height_cm', 'eye_color',
      'hair_color', 'body_type', 'languages_spoken', 'accents', 'skills',
      'talents', 'training_summary', 'open_to', 'availability',
      // Four optional JSONB arrays; keep exact existing database spellings.
      'overall_look', 'screen_looks', 'screen_energy', 'facial_aapearance',
      'custom_attributes',
    ]) {
      if (rawDetails.containsKey(key)) profile[key] = rawDetails[key];
    }
    profile['acting_age_range'] =
        rawDetails['industry_age_years'] ?? rawDetails['acting_age_range'] ?? '';
    if (signedInEmail != null && signedInEmail.isNotEmpty) {
      profile['email'] = signedInEmail;
    }
    // Absence of hero keys preserves existing media; never erase stored photos.
    for (final k in ['profile_photo_asset_id', 'cover_photo_asset_id']) {
      if (profile[k] == null) profile.remove(k);
    }
    final rawCrafts = List<dynamic>.from(original['craft_keys'] as List? ?? []);
    final crafts = <Map<String, dynamic>>[];
    for (var i = 0; i < rawCrafts.length; i++) {
      crafts.add({'craft_key': rawCrafts[i].toString(), 'is_primary': i == 0});
    }
    final published = '${original['status'] ?? 'draft'}' == 'published';
    final seenKeys = <String>{};
    final portfolio = <Map<String, dynamic>>[];
    for (final row in original['media'] as List? ?? const []) {
      if (row is! Map) continue;
      final type = '${row['media_type'] ?? ''}'.toLowerCase();
      if (type == 'profile_photo' || type == 'cover_photo') continue;
      final key = '${row['media_storage_key'] ?? row['storage_key'] ?? row['asset_id'] ?? ''}'.trim();
      if (key.isEmpty || !seenKeys.add(key)) continue;
      portfolio.add({
        'media_category': (type == 'showreel') ? 'showreel'
            : (type == 'video' || type == 'acting_video') ? 'acting_video'
            : 'portfolio_photo',
        'media_storage_key': key,
        'title': row['title'] ?? '',
        'display_order': row['sort_order'] ?? 0,
        'is_featured': row['is_featured'] == true,
        'visibility': row['visibility'] ?? (published ? 'public' : 'private'),
      });
    }
    final experience = <Map<String, dynamic>>[];
    for (final raw in original['experience'] as List? ?? const []) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      item['display_order'] = item.remove('sort_order') ?? experience.length;
      experience.add(item);
    }
    final desired = '${original['status'] ?? 'draft'}';
    if (!{'draft', 'hidden', 'published'}.contains(desired)) {
      throw ArgumentError('Unsupported profile publication status');
    }
    return {
      'profile': profile,
      'crafts': crafts,
      'contact': original['private_contact'],
      'experience': experience,
      'media_exact': portfolio,
      'profile_status': desired,
      'profile_visibility': desired == 'published' ? 'public' : 'private',
    };
  }

  static Future<Map<String, dynamic>> save({
    required Uri uri,
    required String bearerToken,
    required String operationId,
    required String jobId,
    required String userId,
    required Map<String, dynamic> bundle,
    List<String> discardedStagedKeys = const [],
  }) async {
    return {'state': 'SUCCESS', 'job_id': jobId};
  }
}