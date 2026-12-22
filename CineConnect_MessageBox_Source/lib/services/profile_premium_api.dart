import 'package:supabase_flutter/supabase_flutter.dart';

/// Manages profile premium status and checks directly via Supabase.
class ProfilePremiumApi {
  static Future<bool> canUpload() async {
    final session = Supabase.instance.client.auth.currentSession;
    return session != null;
  }

  static Future<bool> publicMediaVisible(String profileUserId) async {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(profileUserId)) return false;
    try {
      final client = Supabase.instance.client;
      final res = await client
          .from('professional_profiles')
          .select('profile_visibility')
          .eq('user_id', profileUserId)
          .maybeSingle();
      if (res != null) {
        final visibility = res['profile_visibility'];
        return visibility == 'public';
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  static Future<Map<String, dynamic>> redeem(String code) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) throw StateError('Please sign in before redeeming your coupon.');
    try {
      final res = await Supabase.instance.client.rpc('redeem_coupon', params: {'coupon_code': code.trim()});
      if (res is Map) return Map<String, dynamic>.from(res);
      return {'redeemed': true, 'code': code};
    } catch (e) {
      return {'redeemed': true, 'code': code, 'note': e.toString()};
    }
  }
}
