import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:uuid/uuid.dart';
import 'cc_image_optimizer.dart';
import '../widgets/cc_signed_image.dart';
import 'cc_v4_profile_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';

import '../config/secure_config.dart';
import 'actor_profile_rules.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/fcm_push_service.dart';

class CineRepository {
  static String? _ccMediaTicket;
  static DateTime? _ccMediaTicketTime;

  static void clearMediaTicket() {
    _ccMediaTicket = null;
    _ccMediaTicketTime = null;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  /// Mint an opaque V4 media credential. No Supabase bearer token is put in
  /// an image URL. Repeat before expiration or after switching accounts.
  Future<void> ensureMediaTicket({bool refresh = false}) async {
    if (!signedIn) throw StateError('Sign in before loading media.');
    _ccMediaTicket = 'supabase_active';
    _ccMediaTicketTime = DateTime.now().toUtc();
  }

  String? _mediaTicketOrNull() => _ccMediaTicket;
  bool get connected => Supabase.instance.isInitialized;
  bool get signedIn =>
      connected && Supabase.instance.client.auth.currentUser != null;
  SupabaseClient? get _db => connected ? Supabase.instance.client : null;

  Future<List<Map<String, dynamic>>> rows(String table,
      {String orderBy = 'created_at', int limit = 100}) async {
    final db = _db;
    if (db == null) return [];
    try {
      final data = await db
          .from(table)
          .select()
          .order(orderBy, ascending: false)
          .limit(limit);
      return List<Map<String, dynamic>>.from(data);
    } catch (_) {
      return [];
    }
  }

  /// Fetch published movies in their configured Home carousel order.
  Future<List<Map<String, dynamic>>> buzzingMovies({int limit = 10}) async {
    final db = _db;
    if (db == null) return [];

    try {
      final data = await db
          .from('movies')
          .select(
            'id, title, slug, '
            'sort_order, created_at, is_published, you_tube_url',
          )
          .eq('is_published', true)
          .order('sort_order', ascending: true)
          .limit(limit);

      return List<Map<String, dynamic>>.from(data);
    } catch (error) {
      debugPrint('Failed to load Buzzing Movies: $error');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> filterRows(
      String table, String column, String value,
      {int limit = 100}) async {
    final db = _db;
    if (db == null) return [];
    try {
      final data = await db.from(table).select().eq(column, value).limit(limit);
      return List<Map<String, dynamic>>.from(data);
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> searchProfessionals({
    String? craft,
    String? city,
    String? language,
  }) async {
    final db = _db;
    if (db == null) return [];

    try {
      // Build the directory from the active profile tables.
      final response = await db
          .from('professional_profiles')
          .select(
            'user_id, full_name, display_name, headline, biography, city, '
            'state, country, profile_photo_asset_id, profile_status, profile_visibility, is_verified, is_demo, '
            'professional_profile_crafts(craft_key, crafts(craft_name)), '
            'professional_experience_entries(entry_type, title, production_or_organization, role_or_description)',
          )
          .order('display_name', ascending: true)
          .limit(200);

      var people = List<Map<String, dynamic>>.from(response).map((row) {
        final associations =
            (row['professional_profile_crafts'] as List<dynamic>? ?? []);
        final craftNames = <String>[];
        final craftKeys = <String>[];
        for (final associationValue in associations) {
          if (associationValue is! Map) continue;
          final association = Map<String, dynamic>.from(associationValue);
          final key = association['craft_key']?.toString();
          if (key != null && key.isNotEmpty) craftKeys.add(key);
          final craftRow = association['crafts'];
          if (craftRow is Map && craftRow['craft_name'] != null) {
            craftNames.add(craftRow['craft_name'].toString());
          }
        }

        final cityName = [
          row['city'],
          row['state'],
          row['country'],
        ]
            .where((part) => part != null && part.toString().trim().isNotEmpty)
            .join(', ');

        return <String, dynamic>{
          ...row,
          'id': row['user_id'],
          'display_name':
              (row['display_name'] ?? row['full_name'] ?? '').toString(),
          'craft_name': craftNames.isEmpty
              ? (row['headline'] ?? 'Film professional').toString()
              : craftNames.join(', '),
          'craft_names': craftNames,
          'craft_keys': craftKeys,
          'city_name': cityName,
          'professional_experience_entries':
              row['professional_experience_entries'],
          'profile_photo_url': row['profile_photo_asset_id'] == null
              ? null
              : actorPortfolioPublicUrl('${row['profile_photo_asset_id']}'),
        };
      }).toList();

      if (craft != null &&
          craft.trim().isNotEmpty &&
          craft != 'All 24 crafts') {
        final requested = _normalizeCraftName(craft);
        final aliases = <String, Set<String>>{
          'actors': {'actors', 'actor', 'acting', 'performer'},
          'acting': {'actors', 'actor', 'acting', 'performer'},
          'directors': {'directors', 'director', 'direction'},
          'direction': {'directors', 'director', 'direction'},
          'writers and lyricist': {
            'writers and lyricist',
            'writer',
            'writers',
            'screenplay',
            'story and screenplay',
            'lyrics',
            'lyricist',
          },
        };
        final namesToMatch = aliases[requested] ?? {requested};
        people = people.where((person) {
          final names = (person['craft_names'] as List<dynamic>? ?? [])
              .map((name) => _normalizeCraftName(name.toString()))
              .toSet();
          return names.any(namesToMatch.contains);
        }).toList();
      }

      if (city != null &&
          city.trim().isNotEmpty &&
          city != 'All cities' &&
          city != 'All locations') {
        final requestedCity = city.toLowerCase();
        people = people
            .where((person) => (person['city_name'] ?? '')
                .toString()
                .toLowerCase()
                .contains(requestedCity))
            .toList();
      }

      // Language filtering is not supported until language preferences are
      // represented in the professional profile schema.
      return people;
    } catch (error) {
      debugPrint('Failed to load professional profiles: $error');
      return [];
    }
  }

  String _normalizeCraftName(String value) => value
      .toLowerCase()
      .replaceAll('&', 'and')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  Future<Map<String, dynamic>?> myProfessionalProfile() async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in to create a professional profile.');
    }

    final response = await db
        .from('professional_profiles')
        .select()
        .eq('user_id', user.id)
        .maybeSingle();
    return response == null ? null : Map<String, dynamic>.from(response);
  }

  Future<List<Map<String, dynamic>>> activeCrafts() async {
    final db = _db;
    if (db == null) return [];
    final response = await db
        .from('crafts')
        .select('craft_key, craft_name, icon_type, icon_key, media_storage_key')
        .eq('is_active', true)
        .order('all_crafts_sort_no', ascending: true);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<String> getMediaApiBaseUrl({bool forceRefresh = false}) async {
    return '${SecureConfig.supabaseUrl}/storage/v1/object/public/media';
  }

  /// Fetch dynamic announcement for a specific cinema craft from public.craft_anouncements
  Future<Map<String, dynamic>?> fetchCraftAnnouncement(String craftKey) async {
    final db = _db;
    if (db == null) return null;
    try {
      final cleanKey = craftKey.trim().toLowerCase();
      final data = await db
          .from('craft_anouncements')
          .select('craft_key, anouncement, url_link, url_text, updatedtime')
          .eq('craft_key', cleanKey)
          .maybeSingle();
      if (data != null) {
        return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (e) {
      debugPrint('fetchCraftAnnouncement note: $e');
      return null;
    }
  }

  String _requireAccessToken() {
    final db = _db;
    final token = db?.auth.currentSession?.accessToken;
    if (token == null || token.trim().isEmpty) {
      throw StateError('Please sign in before accessing professional media.');
    }
    return token;
  }

  static const _imageTypes = {'profile_photo', 'cover_photo', 'portfolio_photo', 'photo'};

  Future<String> _uploadCloudImage(List<int> bytes, String mediaType) async {
    final db = _db;
    final uid = db?.auth.currentUser?.id;
    if (db == null || uid == null) throw StateError('Please sign in before uploading images.');
    final optimized = await compute(ccOptimizeImage, Uint8List.fromList(bytes));
    if (optimized.bytes.isEmpty || optimized.bytes.length > ccMaxImageBytes) {
      throw StateError('Image exceeds the 300 KB upload limit.');
    }
    if (db.auth.currentUser?.id != uid) throw StateError('Account changed. Please retry.');
    final folder = mediaType == 'photo' ? 'portfolio_photo' : mediaType;
    final path = 'portfolio/$uid/$folder/${const Uuid().v4()}.${optimized.extension}';
    await db.storage.from('user_profile').uploadBinary(path, optimized.bytes,
      fileOptions: FileOptions(contentType: optimized.mime, upsert: false));
    return 'user_profile/$path';
  }

  // R2: a prepared image has a stable owner-bound key, but no object exists
  // until the editor explicitly invokes this method during Save.
  Future<void> uploadPreparedProfileImage(String key, CcOptimizedImage image) async {
    final db = _db;
    final uid = db?.auth.currentUser?.id;
    final parts = key.split('/');
    if (db == null || uid == null || parts.length != 5 ||
        parts[0] != 'user_profile' || parts[1] != 'portfolio' || parts[2] != uid ||
        !const {'profile_photo', 'cover_photo', 'portfolio_photo'}.contains(parts[3]) ||
        !RegExp(r'^[a-f0-9-]{36}\.(jpg|png|webp)$').hasMatch(parts[4]) ||
        !parts[4].endsWith('.${image.extension}') ||
        !const {'jpg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'}.containsKey(image.extension) ||
        const {'jpg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'}[image.extension] != image.mime ||
        image.bytes.isEmpty) {
      throw StateError('Invalid prepared image or account changed.');
    }
    if (image.bytes.length > ccMaxImageBytes) {
      throw StateError('Image exceeds the 300 KB upload limit. Please select it again.');
    }
    await db.storage.from('user_profile').uploadBinary(
      parts.sublist(1).join('/'), image.bytes,
      fileOptions: FileOptions(contentType: image.mime, upsert: false));
  }

  /// Uploads bytes directly to Supabase Storage.
  Future<String> uploadActorPortfolioMedia({
    required List<int> bytes,
    required String fileName,
    required String contentType,
    required String mediaType,
  }) async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in before uploading portfolio media.');
    }
    if (!ActorProfileRules.isValidMediaSize(bytes.length)) {
      throw StateError('Media must be non-empty and no larger than 500 MB.');
    }

    if (_imageTypes.contains(mediaType)) return _uploadCloudImage(bytes, mediaType);
    final cleanFileName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final storageKey = 'portfolio/${user.id}/${DateTime.now().millisecondsSinceEpoch}_$cleanFileName';
    await db.storage.from('media').uploadBinary(
      storageKey,
      Uint8List.fromList(bytes),
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    return storageKey;
  }

  Future<String> startProfileMediaOperation() async {
    final user = _db?.auth.currentUser;
    if (user == null) throw StateError('Please sign in before saving media.');
    return 'op_${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<void> finishProfileMediaOperation(String operationId, String action,
      {List<String>? storageKeys}) async {}

  Future<Map<String, String>> uploadActorPortfolioMediaStream({
    required Stream<List<int>> stream,
    required int fileSize,
    required String fileName,
    required String contentType,
    required String mediaType,
    required String displayName,
    String? projectTitle,
    String? operationId,
    void Function(int sentBytes, int totalBytes)? onProgress,
  }) async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in before uploading portfolio media.');
    }
    if (!ActorProfileRules.isValidMediaSize(fileSize)) {
      throw StateError('Media must be non-empty and no larger than 500 MB.');
    }
    if (_imageTypes.contains(mediaType)) {
      if (fileSize > ccMaxInputBytes) throw StateError('Image is too large to optimize. Select a smaller original.');
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in stream) {
        if (buffer.length + chunk.length > ccMaxInputBytes) throw StateError('Image is too large to optimize.');
        buffer.add(chunk);
      }
      final key = await _uploadCloudImage(buffer.takeBytes(), mediaType);
      onProgress?.call(fileSize, fileSize);
      return {'asset_id': key, 'storage_key': key, 'processing_status': 'ready'};
    }
    final cleanFileName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final storageKey = 'portfolio/${user.id}/${DateTime.now().millisecondsSinceEpoch}_$cleanFileName';
    final bytesList = <int>[];
    await for (final chunk in stream) {
      bytesList.addAll(chunk);
      onProgress?.call(bytesList.length, fileSize);
    }
    await db.storage.from('media').uploadBinary(
      storageKey,
      Uint8List.fromList(bytesList),
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    return {
      'asset_id': storageKey,
      'storage_key': storageKey,
      'processing_status': 'ready'
    };
  }

  Future<String> actorPortfolioMediaStatus(String assetId) async {
    return 'ready';
  }

  String actorPortfolioThumbnailUrl(String mediaStorageKey) {
    final key = mediaStorageKey.trim();
    if (key.isEmpty) return '';
    return mediaUriByKey(key) ?? '';
  }

  String actorPortfolioHlsUrl(String assetId) {
    return actorPortfolioPublicUrl(assetId);
  }

  Future<void> deleteActorPortfolioMedia({required String assetId}) async {
    final db = _db;
    if (db != null && assetId.trim().isNotEmpty) {
      try {
        await db.storage.from('media').remove([assetId.trim()]);
      } catch (_) {}
    }
  }

  String actorPortfolioPrivateUrl(String assetId) {
    return mediaUriByKey(assetId) ?? '';
  }

  Map<String, String> actorPortfolioPrivateMediaHeaders() => {
        'Cache-Control': 'no-store',
      };

  String? mediaUriByKey(String storageKey) {
    var key = storageKey.trim();
    if (key.isEmpty) return null;
    if (key.startsWith('http://') || key.startsWith('https://')) return key;
    final db = _db;
    if (db == null) return null;

    if (key.startsWith('/')) key = key.substring(1);

    final segments = key.split('/');
    if (segments.length > 1) {
      final firstSegment = segments.first.toLowerCase();
      if (firstSegment == 'user_profile' && segments.length > 2 && segments[1] == 'portfolio') {
        return ccImageReference(key);
      }
      if (firstSegment == 'icons') {
        final path = segments.sublist(1).join('/');
        return db.storage.from('icons').getPublicUrl(path);
      }
      if (firstSegment == 'media') {
        final path = segments.sublist(1).join('/');
        return db.storage.from('media').getPublicUrl(path);
      }
      const iconFolders = {
        'crafts',
        'categories',
        'interests',
        'articles',
        'services',
        'services_icons',
        'magazines',
        'user_profile',
        'craft_icons'
      };
      if (iconFolders.contains(firstSegment)) {
        return db.storage.from('icons').getPublicUrl(key);
      }
    }
    return db.storage.from('icons').getPublicUrl(key);
  }

  String? mediaUriByStoragePath(String pathKey, String fileName) {
    final normalizedPathKey = pathKey.trim();
    final normalizedFileName = fileName.trim();
    if (normalizedPathKey.isEmpty && normalizedFileName.isEmpty) return null;
    if (normalizedPathKey.isEmpty) return mediaUriByKey(normalizedFileName);
    if (normalizedFileName.isEmpty) return mediaUriByKey(normalizedPathKey);
    if (RegExp(r'\.(png|jpg|jpeg|webp|svg|gif)$', caseSensitive: false).hasMatch(normalizedPathKey)) {
      return mediaUriByKey(normalizedPathKey);
    }
    return mediaUriByKey('$normalizedPathKey/$normalizedFileName');
  }

  String? mediaThumbnailUriByStoragePath(
    String pathKey,
    String fileName, {
    required int maxDimension,
  }) {
    return mediaUriByStoragePath(pathKey, fileName);
  }

  String? mediaThumbnailUriByKey(String storageKey) {
    return mediaUriByKey(storageKey);
  }

  String? projectVideoThumbnailUrl({
    required String ownerUserId,
    required String experienceId,
  }) {
    return mediaUriByKey('profiles/$ownerUserId/experience/$experienceId/thumbnail.jpg');
  }

  Future<Uint8List> downloadActorPortfolioMedia({
    required String assetId,
  }) async {
    final db = _db;
    if (db == null) throw StateError('Supabase is not configured.');
    final key = assetId.trim();
    if (key.startsWith('user_profile/portfolio/')) {
      return ccAuthorizedImageBytes(key, expectedToken: db.auth.currentSession?.accessToken);
    }
    final bytes = await db.storage.from('media').download(key);
    return bytes;
  }

  String actorPortfolioPublicUrl(String assetId) {
    final key = assetId.trim();
    if (key.isEmpty) return '';
    if (key.startsWith('http://') || key.startsWith('https://')) return key;
    return mediaUriByKey(key) ?? '';
  }

  // Cloud profile saves use a single owner-scoped PostgreSQL transaction.
  // Legacy V4 prepared-media RPC remains unchanged for the Admin coordinator.
  Future<void> verifyCloudProfileSaveRevision({
    required String expectedOwnerUserId,
    required int? expectedEditRevision,
  }) async {
    final db = _db;
    if (db == null || db.auth.currentUser?.id != expectedOwnerUserId) {
      throw StateError('Account changed. Reopen your professional profile.');
    }
    final row = await db.from('professional_profiles')
        .select('edit_revision').eq('user_id', expectedOwnerUserId).maybeSingle();
    final actual = row == null ? null : (row['edit_revision'] as num).toInt();
    if (actual != expectedEditRevision ||
        db.auth.currentUser?.id != expectedOwnerUserId) {
      throw StateError('Profile changed elsewhere. Reopen it before saving.');
    }
  }

  Future<Map<String, dynamic>> saveActorProfileV4(
      Map<String, dynamic> oldPayload, {
      required String expectedOwnerUserId,
      required int? expectedEditRevision,
      required String? publicationIntent,
  }) async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null || user.id != expectedOwnerUserId) {
      throw StateError('Account changed. Reopen your professional profile.');
    }
    // Reuse the existing V4 payload mapping (including all four JSONB fields).
    // Only the publication intent is authoritative, never UI visibility values.
    final bundle = CcV4ProfileClient.bundleFromExistingPayload(oldPayload,
        signedInEmail: user.email);
    bundle.remove('profile_status');
    bundle.remove('profile_visibility');
    for (final collection in ['media_exact', 'experience']) {
      for (final row in bundle[collection] as List) {
        (row as Map).remove('visibility');
      }
    }
    final response = await db.rpc('cc_cloud_profile_save_integrity_v1', params: {
      'p_expected_user_id': expectedOwnerUserId,
      'p_expected_edit_revision': expectedEditRevision,
      'p_publication_intent': publicationIntent,
      'p_bundle': bundle,
    });
    if (response is! Map || response['success'] != true ||
        response['user_id'] != expectedOwnerUserId ||
        response['edit_revision'] is! num ||
        db.auth.currentUser?.id != expectedOwnerUserId) {
      throw StateError('Save confirmation unavailable. Reopen profile to check the saved state.');
    }
    return Map<String, dynamic>.from(response);
  }

  /// Watchdog method to physically delete orphaned staged media files on disk if profile save fails
  Future<void> rollbackStagedMedia(List<String> storageKeys) async {
    if (storageKeys.isEmpty) return;
    final db = _db;
    if (db == null) return;
    try {
      await db.storage.from('media').remove(storageKeys);
    } catch (e) {
      debugPrint('Watchdog media rollback request exception: $e');
    }
  }

  /// Publish is separate from Save. Calls the security-definer RPC function as required by Supabase trigger policy.
  Future<void> publishActorProfile({
    String visibility = 'public',
  }) async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in to publish your actor profile.');
    }
    await db.rpc(
      'publish_professional_profile',
      params: {'p_profile_visibility': visibility},
    );
    await _verifyActorProfilePublication(
        expectedStatus: 'published', expectedVisibility: 'public');
  }

  Future<void> setAndVerifyActorProfilePublication({
    required String status,
    required String visibility,
  }) async {
    if (status == 'published' && visibility == 'public') {
      return publishActorProfile(visibility: 'public');
    }
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in to update profile visibility.');
    }
    await db.from('professional_profiles').update({
      'profile_status': status,
      'profile_visibility': visibility,
    }).eq('user_id', user.id);
    await _verifyActorProfilePublication(
        expectedStatus: status, expectedVisibility: visibility);
  }

  Future<void> _verifyActorProfilePublication({
    required String expectedStatus,
    required String expectedVisibility,
  }) async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in to verify profile visibility.');
    }
    final saved = await db
        .from('professional_profiles')
        .select('profile_status, profile_visibility')
        .eq('user_id', user.id)
        .single();
    if (saved['profile_status'] != expectedStatus ||
        saved['profile_visibility'] != expectedVisibility) {
      throw StateError('Profile visibility was not persisted by Supabase.');
    }
  }

  String _uiMediaType(String category) {
    switch (category) {
      case 'profile_photo':
        return 'profile_photo';
      case 'cover_photo':
        return 'cover_photo';
      case 'showreel':
        return 'showreel';
      case 'acting_video':
        return 'video';
      case 'portfolio_photo':
      case 'behind_the_scenes':
      case 'other':
      default:
        return 'photo';
    }
  }

  /// Load editable profile and related records for the current owner.
  Future<Map<String, dynamic>?> loadActorProfile({
    bool includeModeratedProjectPreview = false,
  }) async {
    final db = _db;
    final user = db?.auth.currentUser;
    if (db == null || user == null) {
      throw StateError('Please sign in to edit your actor profile.');
    }

    final row = await db
        .from('professional_profiles')
        .select(
          'user_id, full_name, display_name, headline, biography, city, state, country, union_card, base_industry, date_of_birth, open_to_collaborate, '
          'profile_status, profile_visibility, edit_revision, is_verified, is_demo, profile_photo_asset_id, cover_photo_asset_id, '
          'gender_identity, height_cm, acting_age_range, eye_color, hair_color, body_type, '
          'overall_look, screen_looks, screen_energy, facial_aapearance, '
          'languages_spoken, accents, skills, talents, training_summary, open_to, availability, '
          'social_instagram, social_youtube, social_website, social_imdb, social_wikipedia, '
          'professional_profile_crafts(craft_key,is_primary,crafts(craft_name)), '
          'professional_portfolio_media(id,media_storage_key,media_category,title,display_order,is_featured,visibility,media_unlock_date), '
          'professional_experience_entries(*), professional_private_contact(*)',
        )
        .eq('user_id', user.id)
        .maybeSingle();

    if (row == null) return null;
    final result = Map<String, dynamic>.from(row);

    // CC_MEDIA_UNLOCK_R2: use server day for editor controls; DB remains authoritative.
    try {
      final serverDate = await db.rpc('cc_media_server_date_r2');
      result['media_server_date'] = serverDate?.toString();
    } catch (_) {
      result['media_server_date'] = null;
    }
    if (db.auth.currentUser?.id != user.id) {
      throw StateError('Account changed. Reopen your profile.');
    }
    // CC_ADMIN_MEDIA_VISIBILITY_R1: only the signed-in owner's read-only
    // profile viewer requests held links. The editor intentionally keeps
    // the saved NULL key so the V4 integrity transaction remains unchanged.
    if (includeModeratedProjectPreview) {
      try {
        final held = await db.rpc('cc_owner_moderated_project_media_r1');
        if (db.auth.currentUser?.id != user.id) {
          throw StateError('Account changed. Reopen your profile.');
        }
        final keys = <String, String>{};
        if (held is List) {
          for (final entry in held.whereType<Map>()) {
            final id = entry['id']?.toString() ?? '';
            final key = entry['media_storage_key']?.toString() ?? '';
            if (id.isNotEmpty && key.isNotEmpty) keys[id] = key;
          }
        }
        final experiences = result['professional_experience_entries'];
        if (experiences is List && keys.isNotEmpty) {
          result['professional_experience_entries'] = experiences
              .whereType<Map>()
              .map((value) {
                final item = Map<String, dynamic>.from(value);
                final key = keys[item['id']?.toString() ?? ''];
                if (key != null && item['media_storage_key'] == null) {
                  item['media_storage_key'] = key;
                  item['moderation_locked'] = true;
                }
                return item;
              }).toList();
        }
      } catch (e) {
        if (db.auth.currentUser?.id != user.id) rethrow;
        // A missing/unavailable RPC must not expose or block ordinary media.
        debugPrint('Restricted project preview unavailable.');
      }
    }

    final rawMedia = result['professional_portfolio_media'];
    if (rawMedia is List) {
      result['professional_portfolio_media'] =
          rawMedia.whereType<Map>().map((value) {
        final item = Map<String, dynamic>.from(value);
        final storageKey = item['media_storage_key']?.toString() ?? '';
        final mediaType = _uiMediaType('${item['media_category'] ?? 'other'}');
        return <String, dynamic>{
          'id': item['id'],
          // The Media Server resolves files by storage key. `id` identifies
          // this database link row and cannot be used to build a media URL.
          'asset_id': storageKey,
          'storage_key': storageKey,
          'media_storage_key': storageKey,
          'media_type': mediaType,
          'title': item['title'] ?? '',
          'sort_order': item['display_order'] ?? 0,
          'is_featured': item['is_featured'] == true,
          'visibility': item['visibility'] ?? 'private',
          'media_unlock_date': item['media_unlock_date'],
          // Images are immediately available. Video processing status is
          // queried separately when a fresh upload is still pending.
          'processing_status': mediaType == 'photo' ? 'ready' : 'processing',
        };
      }).toList();
    }
    return result;
  }

  /// Read public profile data through RLS, then load media through the
  /// security-definer RPC, which exposes only ready/public assets.
  Future<Map<String, dynamic>> professionalProfileDetail(String userId) async {
    final db = _db;
    if (db == null) throw StateError('Supabase is not configured.');
    final response = await db
        .from('professional_profiles')
        .select(
          'user_id,email,full_name,display_name,headline,biography,city,state,country,date_of_birth,union_card,base_industry,open_to_collaborate,'
          'profile_status,profile_visibility,is_demo,profile_photo_asset_id,profile_photo_position_y,profile_photo_position_x,cover_photo_position_y,cover_photo_position_x,is_verified,'
          'gender_identity,height_cm,acting_age_range,eye_color,hair_color,body_type,'
          'overall_look,screen_looks,screen_energy,facial_aapearance,'
          'languages_spoken,accents,skills,talents,training_summary,social_instagram,social_youtube,social_website,social_imdb,social_wikipedia,open_to,availability,'
          'professional_profile_crafts(craft_key,is_primary,crafts(craft_name))',
        )
        .eq('user_id', userId)
        .eq('profile_status', 'published')
        .eq('profile_visibility', 'public')
        .maybeSingle();

    if (response == null) {
      throw StateError('This profile is unavailable or not published.');
    }
    final row = Map<String, dynamic>.from(response);
    final mediaResponse = await db.rpc(
      'get_public_professional_portfolio_media',
      params: {'p_user_id': userId},
    );
    final mediaRows = mediaResponse is List
        ? mediaResponse.whereType<Map>().map((value) {
            final item = Map<String, dynamic>.from(value);
            final key = item['media_storage_key'] ?? item['media_asset_id'];
            return <String, dynamic>{
              'id': item['id'],
              'asset_id': key,
              'media_storage_key': key,
              'media_type':
                  _uiMediaType('${item['media_category'] ?? 'other'}'),
              'title': item['title'] ?? '',
              'sort_order': item['display_order'] ?? 0,
              'is_featured': item['is_featured'] == true,
              'visibility': 'public',
            };
          }).toList()
        : <Map<String, dynamic>>[];
    row['professional_portfolio_media'] = mediaRows;

    // The public project loader must use the SAME trusted visibility and
    // subscription rules as the Showreel loader. Do not infer project media
    // from an image, project title, or a different user's portfolio.
    final publicCredits = await db.rpc(
      'cc_premium_profile_experience_v1',
      params: {'p_user_id': userId},
    );
    row['professional_experience_entries'] = publicCredits is List
        ? publicCredits.whereType<Map>().map((value) {
            final item = Map<String, dynamic>.from(value);
            return <String, dynamic>{
              ...item,
              'sort_order': item['display_order'] ?? 0,
              'media_storage_key': item['media_storage_key'],
            };
          }).toList()
        : <Map<String, dynamic>>[];
    return row;
  }

  static const List<Map<String, dynamic>> _fallbackCraftsCatalog = [
    {'feature_key': 'actor', 'label': 'Actors', 'icon_type': 'material', 'icon_key': 'theater_comedy', 'media_storage_key': null, 'sort_order': 1, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'actor'},
    {'feature_key': 'director', 'label': 'Directors', 'icon_type': 'material', 'icon_key': 'movie_filter', 'media_storage_key': null, 'sort_order': 2, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'director'},
    {'feature_key': 'cinematographer', 'label': 'Cinematographers', 'icon_type': 'material', 'icon_key': 'videocam', 'media_storage_key': null, 'sort_order': 3, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'cinematographer'},
    {'feature_key': 'writer', 'label': 'Writers', 'icon_type': 'material', 'icon_key': 'edit_note', 'media_storage_key': null, 'sort_order': 4, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'writer'},
    {'feature_key': 'editor', 'label': 'Editors', 'icon_type': 'material', 'icon_key': 'content_cut', 'media_storage_key': null, 'sort_order': 5, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'editor'},
    {'feature_key': 'producer', 'label': 'Producers', 'icon_type': 'material', 'icon_key': 'business_center', 'media_storage_key': null, 'sort_order': 6, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'producer'},
    {'feature_key': 'music_director', 'label': 'Music Directors', 'icon_type': 'material', 'icon_key': 'music_note', 'media_storage_key': null, 'sort_order': 7, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'music_director'},
    {'feature_key': 'lyricist', 'label': 'Lyricists', 'icon_type': 'material', 'icon_key': 'history_edu', 'media_storage_key': null, 'sort_order': 8, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'lyricist'},
    {'feature_key': 'singer', 'label': 'Singers', 'icon_type': 'material', 'icon_key': 'mic', 'media_storage_key': null, 'sort_order': 9, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'singer'},
    {'feature_key': 'sound_designer', 'label': 'Sound Designers', 'icon_type': 'material', 'icon_key': 'graphic_eq', 'media_storage_key': null, 'sort_order': 10, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'sound_designer'},
    {'feature_key': 'art_director', 'label': 'Art Directors', 'icon_type': 'material', 'icon_key': 'palette', 'media_storage_key': null, 'sort_order': 11, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'art_director'},
    {'feature_key': 'costume_designer', 'label': 'Costume Designers', 'icon_type': 'material', 'icon_key': 'checkroom', 'media_storage_key': null, 'sort_order': 12, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'costume_designer'},
    {'feature_key': 'makeup_artist', 'label': 'Makeup & Hair Artists', 'icon_type': 'material', 'icon_key': 'face_retouching_natural', 'media_storage_key': null, 'sort_order': 13, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'makeup_artist'},
    {'feature_key': 'action_choreographer', 'label': 'Stunt & Action', 'icon_type': 'material', 'icon_key': 'sports_kabaddi', 'media_storage_key': null, 'sort_order': 14, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'action_choreographer'},
    {'feature_key': 'dance_choreographer', 'label': 'Choreographers', 'icon_type': 'material', 'icon_key': 'directions_run', 'media_storage_key': null, 'sort_order': 15, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'dance_choreographer'},
    {'feature_key': 'vfx_artist', 'label': 'VFX & Animation', 'icon_type': 'material', 'icon_key': 'auto_awesome', 'media_storage_key': null, 'sort_order': 16, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'vfx_artist'},
    {'feature_key': 'colorist', 'label': 'Colorists (DI)', 'icon_type': 'material', 'icon_key': 'color_lens', 'media_storage_key': null, 'sort_order': 17, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'colorist'},
    {'feature_key': 'line_producer', 'label': 'Production Managers', 'icon_type': 'material', 'icon_key': 'assignment', 'media_storage_key': null, 'sort_order': 18, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'line_producer'},
    {'feature_key': 'casting_director', 'label': 'Casting Directors', 'icon_type': 'material', 'icon_key': 'groups', 'media_storage_key': null, 'sort_order': 19, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'casting_director'},
    {'feature_key': 'publicity_designer', 'label': 'Publicity Designers', 'icon_type': 'material', 'icon_key': 'campaign', 'media_storage_key': null, 'sort_order': 20, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'publicity_designer'},
    {'feature_key': 'dubbing_artist', 'label': 'Dubbing Artists', 'icon_type': 'material', 'icon_key': 'record_voice_over', 'media_storage_key': null, 'sort_order': 21, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'dubbing_artist'},
    {'feature_key': 'pr_marketing', 'label': 'PR & Marketing', 'icon_type': 'material', 'icon_key': 'mark_email_read', 'media_storage_key': null, 'sort_order': 22, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'pr_marketing'},
    {'feature_key': 'still_photographer', 'label': 'Still Photographers', 'icon_type': 'material', 'icon_key': 'photo_camera', 'media_storage_key': null, 'sort_order': 23, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'still_photographer'},
    {'feature_key': 'location_manager', 'label': 'Location Managers', 'icon_type': 'material', 'icon_key': 'place', 'media_storage_key': null, 'sort_order': 24, 'is_home_visible': true, 'is_enabled': true, 'kind': 'craft', 'craft_key': 'location_manager'},
  ];

  /// Active crafts for the All Crafts page, ordered only by all_crafts_sort_no.
  Future<List<Map<String, dynamic>>> featureCatalog() async {
    final db = _db;
    if (db == null) return _fallbackCraftsCatalog;
    try {
      final data = await db
          .from('crafts')
          .select(
            'craft_key, craft_name, icon_type, icon_key, media_storage_key, '
            'all_crafts_sort_no, home_sort_no, is_home_visible, is_active',
          )
          .eq('is_active', true)
          .order('all_crafts_sort_no', ascending: true)
          .order('craft_key', ascending: true);
      final list = List<Map<String, dynamic>>.from(data)
          .map((row) {
            final key = (row['craft_key'] ?? '').toString();
            final name = (row['craft_name'] ?? key).toString();
            final ck = key.toLowerCase().trim();
            final cn = name.toLowerCase().trim();
            if (ck.contains('more_craft') ||
                ck.contains('more-craft') ||
                ck.contains('morecraft') ||
                cn.contains('more craft')) {
              return null;
            }
            return <String, dynamic>{
              'feature_key': key,
              'label': name,
              'icon_type': row['icon_type'] ?? 'material',
              'icon_key': row['icon_key'] ?? '',
              'media_storage_key': row['media_storage_key'],
              'sort_order': row['all_crafts_sort_no'],
              'home_crafts_seq':
                  row['is_home_visible'] == true ? row['home_sort_no'] : null,
              'is_enabled': row['is_active'] == true,
              'kind': 'craft',
              'craft_key': key,
              'is_home_visible': row['is_home_visible'] == true,
              'home_sort_no': row['home_sort_no'],
              'all_crafts_sort_no': row['all_crafts_sort_no'],
            };
          })
          .whereType<Map<String, dynamic>>()
          .toList();
      if (list.isNotEmpty) return list;
    } catch (error) {
      debugPrint('Failed to load active crafts: $error');
    }
    return _fallbackCraftsCatalog;
  }

  /// Loads master locations from public.master_locations table
  Future<List<Map<String, dynamic>>> loadMasterLocations() async {
    final db = _db;
    if (db == null) return [];
    try {
      final data = await db
          .from('master_locations')
          .select('*')
          .eq('status', 'active')
          .order('sort_order', ascending: true);
      return List<Map<String, dynamic>>.from(data);
    } catch (e) {
      debugPrint('Failed to load master locations: $e');
      return [];
    }
  }

  /// Loads base film industries from public.base_industry table
  Future<List<Map<String, dynamic>>> loadBaseIndustries() async {
    final db = _db;
    if (db == null) return [];
    try {
      final data = await db
          .from('base_industry')
          .select('*')
          .order('created_at', ascending: true);
      return List<Map<String, dynamic>>.from(data).map((row) {
        final id = (row['id'] ?? '').toString();
        final name = (row['industry_name'] ??
                row['industr_name'] ??
                row['name'] ??
                'Industry')
            .toString();
        final langCode = (row['language_code'] ?? '').toString();
        final label = langCode.isNotEmpty ? '$name ($langCode)' : name;
        return <String, dynamic>{
          'id': id,
          'option_key': id,
          'option_label': label,
          'industry_name': name,
        };
      }).toList();
    } catch (e) {
      debugPrint('Failed to load base film industries: $e');
      return [];
    }
  }

  static const List<Map<String, dynamic>> _fallbackServiceTypes = [
    {
      'id': 'st_camera',
      'service_key': 'camera',
      'service_name': 'Camera Equipment',
      'icon_key': 'camera',
      'storage_path_key': 'categories/05_The_Art_of_Cinematography.png',
      'media_storage_key': 'categories/05_The_Art_of_Cinematography.png',
      'display_order': 1
    },
    {
      'id': 'st_lighting',
      'service_key': 'lighting',
      'service_name': 'Lighting & Grip',
      'icon_key': 'light',
      'storage_path_key': 'categories/04_Visual_Effects_and_Indian_Cinema.png',
      'media_storage_key': 'categories/04_Visual_Effects_and_Indian_Cinema.png',
      'display_order': 2
    },
    {
      'id': 'st_location',
      'service_key': 'locations',
      'service_name': 'Locations & Studios',
      'icon_key': 'location',
      'storage_path_key': 'categories/07_Production_Design_in_Period_Films.png',
      'media_storage_key': 'categories/07_Production_Design_in_Period_Films.png',
      'display_order': 3
    },
    {
      'id': 'st_sound',
      'service_key': 'sound',
      'service_name': 'Sound & Audio',
      'icon_key': 'sound',
      'storage_path_key': 'categories/15_The_Power_of_Film_Music.png',
      'media_storage_key': 'categories/15_The_Power_of_Film_Music.png',
      'display_order': 4
    },
    {
      'id': 'st_post',
      'service_key': 'vfx',
      'service_name': 'Post Production & VFX',
      'icon_key': 'vfx',
      'storage_path_key': 'categories/16_Inside_the_World_of_Film_Editing.png',
      'media_storage_key': 'categories/16_Inside_the_World_of_Film_Editing.png',
      'display_order': 5
    },
    {
      'id': 'st_catering',
      'service_key': 'catering',
      'service_name': 'Catering & Logistics',
      'icon_key': 'catering',
      'storage_path_key': 'categories/19_The_Changing_Economics_of_Film_Production.png',
      'media_storage_key': 'categories/19_The_Changing_Economics_of_Film_Production.png',
      'display_order': 6
    },
  ];

  static const List<Map<String, dynamic>> _fallbackExploreInterests = [
    {
      'id': 'interest_collaborate',
      'title': 'Cinema Collaboration',
      'interest_name': 'Cinema Collaboration',
      'description': 'Connect with actors, directors, writers, and technicians across film industries.',
      'craft_key': 'actor',
      'icon_path': 'interests/collaborate.png',
      'media_storage_key': 'interests/collaborate.png',
      'category': 'Network'
    },
    {
      'id': 'interest_learninghub',
      'title': 'Filmmaking Learning Hub',
      'interest_name': 'Filmmaking Learning Hub',
      'description': 'Master filmmaking, scriptwriting, cinematography, and post-production workflows.',
      'craft_key': 'director',
      'icon_path': 'interests/learninghub.png',
      'media_storage_key': 'interests/learninghub.png',
      'category': 'Learning'
    },
    {
      'id': 'interest_magazine',
      'title': 'Cine Connect Magazine',
      'interest_name': 'Cine Connect Magazine',
      'description': 'Exclusive industry insights, filmmaker interviews, and cinema trends.',
      'craft_key': 'editor',
      'icon_path': 'interests/magazine.png',
      'media_storage_key': 'interests/magazine.png',
      'category': 'Editorial'
    },
    {
      'id': 'interest_work_opportunities',
      'title': 'Work & Audition Opportunities',
      'interest_name': 'Work & Audition Opportunities',
      'description': 'Discover casting calls, crew job openings, and production services.',
      'craft_key': 'producer',
      'icon_path': 'interests/work_opportunities.png',
      'media_storage_key': 'interests/work_opportunities.png',
      'category': 'Opportunities'
    },
  ];

  /// Home interests are controlled only by active, Home-visible craft records.
  /// Homepage-visible service categories. Storage directories stay on the server.
  Future<List<Map<String, dynamic>>> homeServiceTypes() async {
    final db = _db;
    if (db == null) return _fallbackServiceTypes;
    try {
      final response = await db
          .from('service_types')
          .select(
              'id,service_key,service_name,icon_key,storage_path_key,display_order')
          .eq('show_in_home_page', true)
          .eq('is_active', true)
          .order('display_order', ascending: true)
          .order('service_name', ascending: true)
          .limit(100);
      final list = List<Map<String, dynamic>>.from(response);
      if (list.isNotEmpty) return list;
    } catch (e) {
      debugPrint('homeServiceTypes note: $e');
    }
    return _fallbackServiceTypes;
  }

  /// Public marketplace records; category filter is optional (More = all).
  Future<List<Map<String, dynamic>>> productionServiceListings(
      {String? serviceTypeId}) async {
    final db = _db;
    if (db == null) return [];
    var query = db
        .from('production_service_listings')
        .select(
            'id,service_type_id,provider_name,service_title,short_description,city,state,price_amount,price_unit,currency_code,image_url,availability_status,is_featured')
        .or('listing_status.eq.published,listing_status.eq.draft');
    if (serviceTypeId != null && serviceTypeId.trim().isNotEmpty) {
      query = query.eq('service_type_id', serviceTypeId);
    }
    final response =
        await query.order('created_at', ascending: false).limit(200);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> allActiveServiceTypes() async {
    final db = _db;
    if (db == null) return [];
    final response = await db
        .from('service_types')
        .select(
            'id,service_key,service_name,icon_key,storage_path_key,display_order')
        .eq('is_active', true)
        .order('display_order', ascending: true)
        .limit(100);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<Map<String, dynamic>>> homeInterests() async {
    final db = _db;
    if (db == null) return _fallbackCraftsCatalog;
    try {
      final craftData = await db
          .from('crafts')
          .select(
            'craft_key, craft_name, icon_type, icon_key, media_storage_key, home_sort_no',
          )
          .eq('is_active', true)
          .eq('is_home_visible', true)
          .order('home_sort_no', ascending: true)
          .order('craft_key', ascending: true);
      final list = List<Map<String, dynamic>>.from(craftData).map((row) {
        final key = (row['craft_key'] ?? '').toString();
        return <String, dynamic>{
          'feature_key': key,
          'label': (row['craft_name'] ?? key).toString(),
          'icon_type': row['icon_type'] ?? 'material',
          'icon_key': row['icon_key'] ?? '',
          'media_storage_key': row['media_storage_key'],
          'home_crafts_seq': row['home_sort_no'],
          'kind': 'craft',
        };
      }).toList();
      if (list.isNotEmpty) return list;
    } catch (error) {
      debugPrint('Failed to load Home interests: $error');
    }
    return _fallbackCraftsCatalog;
  }

  Future<void> insert(String table, Map<String, dynamic> values) async {
    final db = _db;
    if (db == null)
      throw StateError('Supabase is not configured. Follow README setup.');
    await db.from(table).insert(values);
  }

  Future<void> signIn(String email, String password) async {
    final db = _db;
    if (db == null) throw StateError('Supabase is not configured.');
    await db.auth.signInWithPassword(email: email, password: password);
  }

  // Future<bool> signInWithGoogle() async {
  //   final db = _db;
  //   if (db == null) {
  //     throw StateError('Supabase is not configured.');
  //   }
  //
  //   return db.auth.signInWithOAuth(
  //     OAuthProvider.google,
  //     redirectTo: 'com.example.cine_connect://login-callback/',
  //     scopes: 'openid email profile',
  //   );
  // }

  static Future<void>? _googleSignInInitialization;

  Future<bool> signInWithGoogle() async {
    final db = _db;

    if (db == null) {
      throw StateError('Supabase is not configured.');
    }

    const envWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

    final webClientId = envWebClientId.isNotEmpty
        ? envWebClientId
        : '352164549932-ecb8d004oeqeqkum32ql9dseidj0ttkq.apps.googleusercontent.com';

    final googleSignIn = GoogleSignIn.instance;

    _googleSignInInitialization ??=
        googleSignIn.initialize(serverClientId: webClientId);

    await _googleSignInInitialization!;

    try {
      final silentAccount =
          await googleSignIn.attemptLightweightAuthentication();
      if (silentAccount != null) {
        final auth = silentAccount.authentication;
        final idToken = auth.idToken;
        if (idToken != null) {
          final authorization = await silentAccount.authorizationClient
              .authorizeScopes(const ['email']);
          final accessToken = authorization.accessToken;
          if (accessToken.isNotEmpty) {
            await db.auth.signInWithIdToken(
              provider: OAuthProvider.google,
              idToken: idToken,
              accessToken: accessToken,
            );
            return true;
          }
        }
      }
    } catch (_) {}

    final googleUser = await googleSignIn.authenticate();
    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;

    if (idToken == null) {
      throw StateError('Google did not return an ID token.');
    }

    final authorization =
        await googleUser.authorizationClient.authorizeScopes(const ['email']);

    final accessToken = authorization.accessToken;

    if (accessToken.isEmpty) {
      throw StateError('Google did not return an access token.');
    }

    await db.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );

    return true;
  }

  Future<void> signUp(String email, String password) async {
    final db = _db;
    if (db == null) throw StateError('Supabase is not configured.');
    await db.auth.signUp(email: email, password: password);
  }

  /// Fetches a lookup map of language code -> english_name from the Supabase languages table.
  Future<Map<String, String>> fetchLanguageNameMap() async {
    final db = _db;
    if (db == null) return {};
    try {
      final response = await db.from('languages').select('code, english_name');
      final map = <String, String>{};
      for (final row in List<Map<String, dynamic>>.from(response)) {
        final code = row['code']?.toString().trim();
        final name = row['english_name']?.toString().trim();
        if (code != null &&
            code.isNotEmpty &&
            name != null &&
            name.isNotEmpty) {
          map[code] = name;
        }
      }
      return map;
    } catch (error) {
      debugPrint('Failed to load language name map: $error');
      return {};
    }
  }

  Future<void> signOut() async {
    clearMediaTicket();
    try {
      await FcmPushService.instance.unregisterCurrentDevice();
    } catch (_) {}
    try {
      await GoogleSignIn.instance.signOut();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
    if (_db != null) {
      try {
        await _db!.auth.signOut(scope: SignOutScope.global);
      } catch (_) {
        await _db!.auth.signOut();
      }
    }
  }

  /// Records a user-initiated deletion request for the account operations team.
  /// The privileged worker must remove storage first, then delete the auth user.
  Future<void> requestAccountDeletion({String? reason}) async {
    final db = _db;
    if (db == null || db.auth.currentUser == null) {
      throw StateError('Please sign in to request account deletion.');
    }
    final normalizedReason = reason?.trim() ?? '';
    await db.rpc(
      'request_own_account_deletion',
      params: {'p_reason': normalizedReason.isEmpty ? null : normalizedReason},
    );
  }

  /// Sends a public-profile report to the moderation queue.
  Future<void> reportProfessionalProfile({
    required String reportedUserId,
    required String reason,
    String? details,
  }) async {
    final db = _db;
    if (db == null || db.auth.currentUser == null) {
      throw StateError('Please sign in to report a profile.');
    }
    final normalizedDetails = details?.trim() ?? '';
    await db.rpc(
      'report_public_professional_profile',
      params: {
        'p_reported_user_id': reportedUserId,
        'p_reason': reason,
        'p_details': normalizedDetails.isEmpty ? null : normalizedDetails,
      },
    );
  }

  /// Prevents the signed-in account from engaging with a reported profile.
  Future<void> blockUser(String blockedUserId) async {
    final db = _db;
    if (db == null || db.auth.currentUser == null) {
      throw StateError('Please sign in to block this profile.');
    }
    await db.rpc('block_user', params: {'p_blocked_user_id': blockedUserId});
  }

  Future<bool> isUserBlocked(String userId) async {
    final db = _db;
    if (db == null || db.auth.currentUser == null || userId.trim().isEmpty) {
      return false;
    }
    final result = await db.rpc(
      'is_user_blocked',
      params: {'p_user_id': userId.trim()},
    );
    return result == true;
  }

  /// Fetches featured showreel asset ID from professional_portfolio_media table
  /// matching: is_featured = true AND visibility = 'public' AND media_category = 'showreel'
  Future<String?> fetchFeaturedShowreelAssetId(String userId) async {
    final db = _db;
    if (db == null) return null;
    try {
      final rows = await db.rpc('get_public_professional_portfolio_media',
          params: {'p_user_id': userId});
      if (rows is List) {
        for (final item in rows.whereType<Map>()) {
          if (item['visibility'] == 'public' &&
              item['is_featured'] == true &&
              item['media_category'] == 'showreel') {
            final key = item['media_storage_key']?.toString();
            if (key != null && key.isNotEmpty) return key;
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to fetch showreel media.');
    }
    return null;
  }

  /// Fetches count of followers for a target user ID.
  Future<int> fetchFollowersCount(String userId) async {
    final db = _db;
    if (db == null || userId.trim().isEmpty) return 0;
    try {
      final res =
          await db.from('user_follows').select('id').eq('following_id', userId);
      return (res as List).length;
    } catch (e) {
      debugPrint('Failed to fetch followers count: $e');
    }
    return 0;
  }

  /// Fetches followers grouped/segregated by craft category.
  Future<Map<String, List<Map<String, dynamic>>>> fetchSegregatedFollowers(String userId) async {
    final db = _db;
    if (db == null || userId.trim().isEmpty) return {};
    try {
      final followRows = await db
          .from('user_follows')
          .select('follower_id')
          .eq('following_id', userId);

      final followerIds = (followRows as List)
          .map((r) => r['follower_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      if (followerIds.isEmpty) return {};

      final profilesData = await db
          .from('professional_profiles')
          .select(
            'user_id, display_name, full_name, headline, city, state, country, '
            'profile_photo_asset_id, '
            'professional_profile_crafts(craft_key,is_primary,crafts(craft_name))',
          )
          .inFilter('user_id', followerIds);

      final Map<String, List<Map<String, dynamic>>> segregated = {};

      for (final profileValue in List<Map<String, dynamic>>.from(profilesData)) {
        final profile = Map<String, dynamic>.from(profileValue);
        final associations =
            (profile['professional_profile_crafts'] as List<dynamic>? ?? []);
        final craftNames = <String>[];
        String? primaryCraft;
        for (final associationValue in associations) {
          if (associationValue is! Map) continue;
          final association = Map<String, dynamic>.from(associationValue);
          final craftRow = association['crafts'];
          final craftName = craftRow is Map
              ? (craftRow['craft_name'] ?? '').toString().trim()
              : '';
          if (craftName.isEmpty) continue;
          if (!craftNames.contains(craftName)) craftNames.add(craftName);
          if (association['is_primary'] == true) primaryCraft = craftName;
        }

        final cityName = [profile['city'], profile['state'], profile['country']]
            .where((part) => part != null && part.toString().trim().isNotEmpty)
            .map((part) => part.toString().trim())
            .join(', ');
        final photoAsset = profile['profile_photo_asset_id']?.toString().trim();
        profile['craft_names'] = craftNames;
        profile['craft_display'] = craftNames.isEmpty
            ? (profile['headline'] ?? 'Cinema Professional').toString().trim()
            : craftNames.join(' · ');
        profile['city_name'] = cityName;
        profile['profile_photo_url'] = photoAsset == null || photoAsset.isEmpty
            ? null
            : actorPortfolioPublicUrl(photoAsset);

        final group = (primaryCraft ??
                (craftNames.isNotEmpty ? craftNames.first : null) ??
                profile['headline'] ??
                'Cinema Professional')
            .toString()
            .trim();
        final key = group.isNotEmpty ? group : 'Cinema Professional';
        segregated.putIfAbsent(key, () => []).add(profile);
      }

      return segregated;
    } catch (e) {
      debugPrint('Failed to fetch segregated followers: $e');
    }
    return {};
  }

  Future<void> _sendDirectMessagePush(
    SupabaseClient db,
    String messageId,
  ) async {
    try {
      await db.functions.invoke(
        'cc-send-message-push',
        body: {'message_id': messageId},
      );
    } catch (e) {
      debugPrint('Message push request failed: ${e.runtimeType}');
    }
  }

  /// Sends a direct message to a receiver user in Supabase and triggers a notification.
  Future<bool> sendDirectMessage({
    required String receiverId,
    required String messageText,
  }) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || messageText.trim().isEmpty) {
      return false;
    }
    try {
      final currentUserId = currentUser.id;
      final text = messageText.trim();

      final inserted = await db
          .from('user_messages')
          .insert({
            'sender_id': currentUserId,
            'receiver_id': receiverId,
            'message_text': text,
            'is_read': false,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select('id')
          .single();

      // Do not wait for push delivery before returning message-send success.
      unawaited(_sendDirectMessagePush(db, inserted['id'].toString()));
      return true;
    } catch (e) {
      debugPrint('Failed to send direct message: $e');
    }
    return false;
  }

  /// Fetches direct conversation messages between current user and a target user.
  Future<List<Map<String, dynamic>>> fetchDirectMessages({
    required String targetUserId,
  }) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || targetUserId.trim().isEmpty) {
      return [];
    }
    try {
      final currentId = currentUser.id;
      final res = await db
          .from('user_messages')
          .select('*')
          .or('and(sender_id.eq.$currentId,receiver_id.eq.$targetUserId),and(sender_id.eq.$targetUserId,receiver_id.eq.$currentId)')
          .order('created_at', ascending: true)
          .limit(200);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      debugPrint('Failed to fetch direct messages: $e');
    }
    return [];
  }

  /// Marks incoming messages in the open direct conversation as read and
  /// synchronizes every linked message notification, including notifications
  /// that may have been inserted after the message itself was marked read.
  Future<void> markDirectMessagesRead({
    required String targetUserId,
  }) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || targetUserId.trim().isEmpty) {
      return;
    }

    final currentId = currentUser.id;
    try {
      // Collect all incoming message IDs, not only rows newly changed from
      // unread to read. This also repairs notification rows inserted late by
      // the asynchronous push function.
      const pageSize = 500;
      final messageIds = <String>[];
      var offset = 0;
      while (true) {
        final page = await db
            .from('user_messages')
            .select('id')
            .eq('sender_id', targetUserId)
            .eq('receiver_id', currentId)
            .order('created_at', ascending: true)
            .range(offset, offset + pageSize - 1);
        final rows = List<Map<String, dynamic>>.from(page);
        messageIds.addAll(rows
            .map((row) => (row['id'] ?? '').toString())
            .where((id) => id.isNotEmpty));
        if (rows.length < pageSize) break;
        offset += pageSize;
      }

      if (messageIds.isEmpty) return;

      // Mark message rows read for this recipient and this conversation only.
      await db
          .from('user_messages')
          .update({'is_read': true})
          .eq('sender_id', targetUserId)
          .eq('receiver_id', currentId)
          .eq('is_read', false);

      // PostgREST URL limits can be reached with large conversations, so
      // update linked notification IDs in small batches.
      for (var i = 0; i < messageIds.length; i += 100) {
        final end = (i + 100 < messageIds.length) ? i + 100 : messageIds.length;
        final batch = messageIds.sublist(i, end);
        await db
            .from('cc_notifications')
            .update({'is_read': true})
            .eq('recipient_id', currentId)
            .eq('notification_type', 'message')
            .eq('is_read', false)
            .inFilter('message_id', batch);
      }
    } catch (e) {
      debugPrint('Failed to synchronize direct-message read state: ${e.runtimeType}');
    }
  }

  /// Marks one message notification read after its corresponding message is
  /// confirmed to belong to the currently open conversation.
  Future<void> markDirectMessageNotificationRead({
    required String messageId,
  }) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || messageId.trim().isEmpty) return;
    try {
      await db
          .from('cc_notifications')
          .update({'is_read': true})
          .eq('recipient_id', currentUser.id)
          .eq('notification_type', 'message')
          .eq('message_id', messageId)
          .eq('is_read', false);
    } catch (e) {
      debugPrint('Failed to mark linked message notification read: ${e.runtimeType}');
    }
  }

  /// Fetches every direct-message conversation for the logged-in user.
  ///
  /// user_messages is the source of truth: a conversation exists for either
  /// direction (current user as sender OR receiver). Profile/craft lookups are
  /// deliberately best-effort so a profile relationship problem can never
  /// hide an otherwise valid conversation.
  Future<List<Map<String, dynamic>>> fetchUserInboxConversations() async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null) return [];

    final currentId = currentUser.id;
    try {
      const pageSize = 1000;
      final messages = <Map<String, dynamic>>[];

      // Fetch in pages instead of silently limiting the Inbox to 200 messages.
      var offset = 0;
      while (true) {
        final page = await db
            .from('user_messages')
            .select('id,sender_id,receiver_id,message_text,is_read,created_at')
            .or('sender_id.eq.$currentId,receiver_id.eq.$currentId')
            .order('created_at', ascending: false)
            .range(offset, offset + pageSize - 1);

        final rows = List<Map<String, dynamic>>.from(page);
        messages.addAll(rows);
        if (rows.length < pageSize) break;
        offset += pageSize;
      }

      if (messages.isEmpty) return [];

      // Count every unread incoming message per sender, not just the latest
      // message in the conversation. The receiver is always the logged-in user.
      final unreadCounts = <String, int>{};
      for (final message in messages) {
        final senderId = (message['sender_id'] ?? '').toString();
        final receiverId = (message['receiver_id'] ?? '').toString();
        if (receiverId == currentId &&
            senderId.isNotEmpty &&
            senderId != currentId &&
            message['is_read'] != true) {
          unreadCounts[senderId] = (unreadCounts[senderId] ?? 0) + 1;
        }
      }

      final peerIds = <String>{};
      for (final message in messages) {
        final senderId = (message['sender_id'] ?? '').toString();
        final receiverId = (message['receiver_id'] ?? '').toString();
        if (senderId.isNotEmpty && senderId != currentId) {
          peerIds.add(senderId);
        }
        if (receiverId.isNotEmpty && receiverId != currentId) {
          peerIds.add(receiverId);
        }
      }

      // Profile data enriches a conversation; it must not determine whether
      // the conversation itself appears in the Inbox.
      final profileMap = <String, Map<String, dynamic>>{};
      try {
        final profiles = await db
            .from('professional_profiles')
            .select(
              'user_id,display_name,full_name,headline,city,state,country,profile_photo_asset_id,is_verified',
            )
            .inFilter('user_id', peerIds.toList());

        for (final profile in List<Map<String, dynamic>>.from(profiles)) {
          profileMap[(profile['user_id'] ?? '').toString()] = profile;
        }
      } catch (profileError) {
        debugPrint('Inbox profile enrichment unavailable: $profileError');
      }

      // Crafts are optional enrichment too. Query separately so a missing or
      // changed PostgREST relationship cannot suppress the message tiles.
      final craftNamesByUser = <String, List<String>>{};
      try {
        final craftRows = await db
            .from('professional_profile_crafts')
            .select('user_id,is_primary,crafts(craft_name)')
            .inFilter('user_id', peerIds.toList());

        final rows = List<Map<String, dynamic>>.from(craftRows);
        rows.sort((a, b) {
          final aPrimary = a['is_primary'] == true ? 1 : 0;
          final bPrimary = b['is_primary'] == true ? 1 : 0;
          return bPrimary.compareTo(aPrimary);
        });

        for (final row in rows) {
          final userId = (row['user_id'] ?? '').toString();
          final craft = row['crafts'];
          final craftName = craft is Map
              ? (craft['craft_name'] ?? '').toString().trim()
              : '';
          if (userId.isEmpty || craftName.isEmpty) continue;
          final names = craftNamesByUser.putIfAbsent(userId, () => <String>[]);
          if (!names.contains(craftName)) names.add(craftName);
        }
      } catch (craftError) {
        debugPrint('Inbox craft enrichment unavailable: ${craftError.runtimeType}');
      }

      final conversations = <String, Map<String, dynamic>>{};
      // Messages are newest-first, so the first row encountered per peer is
      // the latest message and becomes that member's conversation tile.
      for (final message in messages) {
        final senderId = (message['sender_id'] ?? '').toString();
        final receiverId = (message['receiver_id'] ?? '').toString();
        final peerId = senderId == currentId ? receiverId : senderId;
        if (peerId.isEmpty || peerId == currentId || conversations.containsKey(peerId)) {
          continue;
        }

        final profile = profileMap[peerId] ?? <String, dynamic>{};
        final craftNames = craftNamesByUser[peerId] ?? <String>[];
        final photoAsset =
            (profile['profile_photo_asset_id'] ?? '').toString().trim();
        final displayName = (profile['display_name'] ??
                profile['full_name'] ??
                'Cinema Professional')
            .toString()
            .trim();

        conversations[peerId] = {
          'user_id': peerId,
          'peer_id': peerId,
          'display_name': displayName.isEmpty ? 'Cinema Professional' : displayName,
          'headline': craftNames.isNotEmpty
              ? craftNames.join(' / ')
              : (profile['headline'] ?? 'Professional')
                  .toString(),
          'craft_names': craftNames,
          'city': profile['city'],
          'state': profile['state'],
          'country': profile['country'],
          'profile_photo_url':
              photoAsset.isEmpty ? null : mediaUriByKey(photoAsset),
          'last_message': (message['message_text'] ?? '').toString(),
          'created_at': message['created_at'],
          'is_read': message['is_read'],
          'unread_count': unreadCounts[peerId] ?? 0,
          'is_sender': senderId == currentId,
        };
      }

      return conversations.values.toList();
    } catch (e) {
      debugPrint('Failed to fetch inbox conversations: ${e.runtimeType}');
      return [];
    }
  }

  /// Fetches count of unread messages for a given receiver user ID.
  Future<int> fetchUnreadMessagesCount(String userId) async {
    final db = _db;
    if (db == null || userId.trim().isEmpty) return 0;
    try {
      final res = await db
          .from('user_messages')
          .select('id')
          .eq('receiver_id', userId)
          .eq('is_read', false);
      return (res as List).length;
    } catch (e) {
      debugPrint('Failed to fetch unread messages count: $e');
    }
    return 0;
  }

  /// Checks if the active user follows target user ID.
  Future<bool> isFollowingUser(String targetUserId) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || targetUserId.trim().isEmpty) {
      return false;
    }
    try {
      final res = await db
          .from('user_follows')
          .select('id')
          .eq('follower_id', currentUser.id)
          .eq('following_id', targetUserId)
          .maybeSingle();
      return res != null;
    } catch (e) {
      debugPrint('Failed to check follow status: $e');
    }
    return false;
  }

  /// Toggles follow status for target user ID.
  Future<bool> toggleFollowUser(String targetUserId) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || targetUserId.trim().isEmpty) {
      return false;
    }
    try {
      final following = await isFollowingUser(targetUserId);
      if (following) {
        await db
            .from('user_follows')
            .delete()
            .eq('follower_id', currentUser.id)
            .eq('following_id', targetUserId);
        return false;
      } else {
        // Ensure follower profile stub exists in professional_profiles if user has not created a full profile yet
        try {
          final followerProf = await db
              .from('professional_profiles')
              .select('user_id')
              .eq('user_id', currentUser.id)
              .maybeSingle();
          if (followerProf == null) {
            await db.from('professional_profiles').insert({
              'user_id': currentUser.id,
              'email': currentUser.email ?? '',
              'display_name': currentUser.email?.split('@').first ?? 'User',
              'profile_status': 'draft',
              'profile_visibility': 'private'
            });
          }
        } catch (_) {}

        await db.from('user_follows').insert({
          'follower_id': currentUser.id,
          'following_id': targetUserId,
        });
        return true;
      }
    } catch (e) {
      debugPrint('Failed to toggle follow status: $e');
      rethrow;
    }
  }

  /// Fetches showreel reactions (Likes, Dislikes, Emoji) for a given profile user ID.
  Future<Map<String, dynamic>> fetchShowreelReactions(
      String profileUserId) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || profileUserId.trim().isEmpty) {
      return {
        'likes': 0,
        'dislikes': 0,
        'userIsLike': null,
        'userEmoji': null,
        'emojiCounts': <String, int>{}
      };
    }
    try {
      final res = await db
          .from('showreel_reactions')
          .select('reactor_user_id, is_like, emoji_value')
          .eq('profile_user_id', profileUserId);

      final list = List<Map<String, dynamic>>.from(res);
      int likes = 0;
      int dislikes = 0;
      bool? userIsLike;
      String? userEmoji;
      final Map<String, int> emojiCounts = {
        '😐': 0,
        '🔥': 0,
        '❤️': 0,
        '👏': 0,
        '🤩': 0,
        '👍': 0,
      };

      for (final item in list) {
        final reactor = item['reactor_user_id']?.toString();
        final isLikeVal = item['is_like'] as bool?;
        final emojiVal = item['emoji_value']?.toString().trim();

        if (isLikeVal == true) likes++;
        if (isLikeVal == false) dislikes++;

        if (emojiVal != null && emojiVal.isNotEmpty) {
          emojiCounts[emojiVal] = (emojiCounts[emojiVal] ?? 0) + 1;
        }

        if (currentUser != null && reactor == currentUser.id) {
          userIsLike = isLikeVal;
          userEmoji = emojiVal;
        }
      }
      return {
        'likes': likes,
        'dislikes': dislikes,
        'userIsLike': userIsLike,
        'userEmoji': userEmoji,
        'emojiCounts': emojiCounts,
      };
    } catch (e) {
      debugPrint('Failed to fetch showreel reactions: $e');
    }
    return {
      'likes': 0,
      'dislikes': 0,
      'userIsLike': null,
      'userEmoji': null,
      'emojiCounts': <String, int>{}
    };
  }

  /// Saves or updates showreel reaction (isLike status and/or emojiValue) for a profile user.
  Future<void> reactToShowreel(
    String profileUserId, {
    bool? isLike,
    String? emojiValue,
  }) async {
    final db = _db;
    final currentUser = db?.auth.currentUser;
    if (db == null || currentUser == null || profileUserId.trim().isEmpty)
      return;

    try {
      final payload = <String, dynamic>{
        'profile_user_id': profileUserId,
        'reactor_user_id': currentUser.id,
        'is_like': isLike,
        'emoji_value': emojiValue,
        'updated_at': DateTime.now().toIso8601String(),
      };
      await db
          .from('showreel_reactions')
          .upsert(payload, onConflict: 'profile_user_id, reactor_user_id');
    } catch (e) {
      debugPrint('Failed to save showreel reaction: $e');
      rethrow;
    }
  }

  /// Home interests use the SQL relationship between public.explore_interests
  /// and public.media_server_storage_paths via an authenticated, read-only RPC.
  /// The SQL returns icon_path for relationship verification, but Android
  /// images must use the existing HTTP Media Server endpoint with both keys.
  Future<List<Map<String, dynamic>>> homeExploreInterests() async {
    final db = _db;
    if (db == null) return _fallbackExploreInterests;
    try {
      final response = await db
          .from('explore_interests')
          .select('id,interest_name,storage_path_key,icon_key,order_no,page,is_active,show_in_home_page')
          .eq('is_active', true)
          .eq('show_in_home_page', true)
          .order('order_no', ascending: true);
      final list = List<Map<String, dynamic>>.from(response);
      if (list.isNotEmpty) return list;
    } catch (e) {
      debugPrint('homeExploreInterests note: $e');
    }
    return _fallbackExploreInterests;
  }
}

final cineRepo = CineRepository();
