import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class CineRepository {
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
            'id, title, slug, thumbnail_storage_key, '
            'sort_order, created_at, is_published',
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

  Future<List<Map<String, dynamic>>> searchProfessionals(
      {String? craft, String? city, String? language}) async {
    final db = _db;
    if (db == null) return [];
    try {
      var query = db.from('professional_directory').select();
      if (craft != null && craft != 'All 24 crafts') {
        query = query.eq('craft_name', craft);
      }
      if (city != null && city != 'All cities' && city != 'All locations') {
        query = query.eq('city_name', city);
      }
      if (language != null && language != 'Any language') {
        query = query.contains('language_names', [language]);
      }
      final data = await query.order('display_name').limit(100);
      return List<Map<String, dynamic>>.from(data);
    } catch (_) {
      return [];
    }
  }

  /// Active crafts for the All Crafts page, ordered only by all_crafts_sort_no.
  Future<List<Map<String, dynamic>>> featureCatalog() async {
    final db = _db;
    if (db == null) return [];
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
      return List<Map<String, dynamic>>.from(data).map((row) {
        final key = (row['craft_key'] ?? '').toString();
        return <String, dynamic>{
          'feature_key': key,
          'label': (row['craft_name'] ?? key).toString(),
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
      }).toList();
    } catch (error) {
      debugPrint('Failed to load active crafts: $error');
      return [];
    }
  }

  /// Home interests: active Home-visible crafts plus Movie Reviews as a feature.
  Future<List<Map<String, dynamic>>> homeInterests() async {
    final db = _db;
    if (db == null) return [];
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
      final interests = List<Map<String, dynamic>>.from(craftData).map((row) {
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
      final featureData = await db
          .from('ui_feature_catalog')
          .select(
            'feature_key, label, icon_type, icon_key, media_storage_key, sort_order',
          )
          .eq('is_enabled', true)
          .eq('feature_key', 'movie_reviews')
          .limit(1);
      for (final feature in List<Map<String, dynamic>>.from(featureData)) {
        interests.add(<String, dynamic>{
          'feature_key': feature['feature_key'],
          'label': feature['label'] ?? 'Movie Reviews',
          'icon_type': feature['icon_type'] ?? 'material',
          'icon_key': feature['icon_key'] ?? 'star_outline',
          'media_storage_key': feature['media_storage_key'],
          'home_crafts_seq': feature['sort_order'] ?? 999,
          'kind': 'feature',
        });
      }
      interests.sort((a, b) {
        final order = ((a['home_crafts_seq'] ?? 999) as num)
            .compareTo((b['home_crafts_seq'] ?? 999) as num);
        if (order != 0) return order;
        return (a['feature_key'] ?? '')
            .toString()
            .compareTo((b['feature_key'] ?? '').toString());
      });
      return interests;
    } catch (error) {
      debugPrint('Failed to load Home interests: $error');
      return [];
    }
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


  Future<bool> signInWithGoogle() async {
    final db = _db;
    if (db == null) {
      throw StateError('Supabase is not configured.');
    }

    return db.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'com.example.cine_connect://login-callback/',
      scopes: 'openid email profile',
    );
  }


  Future<void> signUp(String email, String password) async {
    final db = _db;
    if (db == null) throw StateError('Supabase is not configured.');
    await db.auth.signUp(email: email, password: password);
  }

  /// Set or change the password for the currently authenticated Supabase user.
  /// Call only after the user has signed in to their own account.
  Future<void> updateCurrentUserPassword(String newPassword) async {
    final db = _db;
    if (db == null) throw StateError('Supabase is not configured.');
    if (db.auth.currentUser == null) {
      throw StateError('Please sign in before setting a password.');
    }
    await db.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  Future<void> signOut() async {
    await _db?.auth.signOut();
  }
}

final cineRepo = CineRepository();
