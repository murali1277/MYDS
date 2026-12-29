import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/profile_premium_api.dart';

/// Existing-user membership status. A page visit never creates an entitlement.
/// Paid checkout is deliberately not offered until a real active craft plan
/// and a verified production-grade checkout route are available.
class ProfileMembershipScreen extends StatefulWidget {
  const ProfileMembershipScreen({super.key});

  @override
  State<ProfileMembershipScreen> createState() => _ProfileMembershipScreenState();
}

class _ProfileMembershipScreenState extends State<ProfileMembershipScreen> {
  static const Color _bg = Color(0xFF09080E);
  static const Color _card = Color(0xFF191321);
  static const Color _purple = Color(0xFFA24AFF);
  static const Color _muted = Color(0xFFBFB0D0);

  bool _loading = true;
  bool _redeeming = false;
  bool _premium = false;
  bool _promo = false;
  bool _paid = false;
  bool _campaignActive = false;
  bool _paidPlansActive = false;
  String? _error;
  String? _notice;
  final TextEditingController _coupon = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) throw StateError('Please sign in to view your membership.');

      // This RPC checks server-side entitlements, including captured *live*
      // craft payments; test-mode payments never activate Premium.
      final entitlement = Map<String, dynamic>.from(
        await client.rpc('cc_profile_media_access_for_user',
            params: {'p_user_id': user.id}) as Map);
      final campaign = Map<String, dynamic>.from(
        await client.rpc('cc_profile_promo_registration_state') as Map);
      // Count actual active craft products, never Services products.
      bool plansAvailable = false;
      try {
        final products = await client.from('cc_subscription_products')
            .select('id').eq('product_type', 'craft').eq('is_active', true)
            .limit(1);
        plansAvailable = products.isNotEmpty;
      } catch (_) {
        // Plan discovery is informational and must not hide a verified
        // membership status if product catalog access is unavailable.
      }
      if (!mounted) return;
      setState(() {
        _premium = entitlement['premium'] == true;
        _promo = entitlement['promo'] == true;
        _paid = entitlement['paid'] == true;
        _campaignActive = campaign['promo_active'] == true;
        _paidPlansActive = plansAvailable;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Membership status could not be verified. Please try again.';
      });
    }
  }

  Future<void> _redeemCoupon() async {
    if (_redeeming || !_campaignActive) return;
    final code = _coupon.text.trim().toUpperCase();
    if (code.length < 8 || !RegExp(r'^[A-Z0-9_-]+$').hasMatch(code)) {
      setState(() => _notice = 'Enter a valid promotional code.');
      return;
    }
    setState(() { _redeeming = true; _notice = null; });
    try {
      await ProfilePremiumApi.redeem(code);
      if (!mounted) return;
      _coupon.clear();
      setState(() => _notice = 'Code accepted. Updating your membership…');
      await _refresh();
    } catch (_) {
      if (!mounted) return;
      setState(() => _notice = 'Redemption unavailable or code invalid. Your membership was not changed.');
    } finally {
      if (mounted) setState(() => _redeeming = false);
    }
  }

  Widget _panel({required Widget child, EdgeInsets? padding}) => Container(
    width: double.infinity,
    padding: padding ?? const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFF40304D)),
    ),
    child: child,
  );

  Widget _benefit(IconData icon, String title, String detail, {bool premium = true}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: premium ? _purple : const Color(0xFF88D7BB), size: 22),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white,
                fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 3),
            Text(detail, style: const TextStyle(color: _muted, fontSize: 12, height: 1.45)),
          ])),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final String status = _error != null ? 'STATUS UNAVAILABLE' : _premium
        ? (_promo && _paid ? 'PREMIUM ACTIVE' : _promo ? 'PROMOTIONAL PREMIUM' : 'PAID PREMIUM')
        : 'FREE MEMBERSHIP';
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF14101B),
        foregroundColor: Colors.white,
        title: const Text('CINE CONNECT',
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        actions: [IconButton(tooltip: 'Refresh membership',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _purple))
          : RefreshIndicator(
        onRefresh: _refresh,
        color: _purple,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 44),
          children: [
            const Text('PROFILE MEMBERSHIP', style: TextStyle(
              color: _purple, fontSize: 12, fontWeight: FontWeight.w800,
              letterSpacing: 2.3)),
            const SizedBox(height: 8),
            const Text('Your cinema career,\nunlimited potential.', style: TextStyle(
                color: Colors.white, fontSize: 28, height: 1.16,
                fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF562088),
                  Color(0xFF28163E), Color(0xFF13101B)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF9554D9)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.workspace_premium, color: Color(0xFFECD1FF), size: 31),
                  const Spacer(),
                  const Text('CINE CONNECT', style: TextStyle(color: Colors.white70,
                      fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.7)),
                ]),
                const SizedBox(height: 22),
                Text(status, style: const TextStyle(color: Colors.white,
                    fontWeight: FontWeight.w900, fontSize: 23, letterSpacing: .5)),
                const SizedBox(height: 6),
                Text(_error != null ? 'Your current access could not be verified.' : _premium
                    ? 'Your profile media entitlement is currently active.'
                    : 'Your professional text profile is free to create and edit.',
                    style: const TextStyle(color: Color(0xFFE4CCE9), fontSize: 13)),
                const SizedBox(height: 17),
                Row(children: [
                  Icon(_error != null ? Icons.warning_amber_rounded : _premium ? Icons.verified : Icons.info_outline,
                      color: _premium ? const Color(0xFF8FE4BB) : Colors.white70, size: 17),
                  const SizedBox(width: 8),
                  Text(_error != null ? 'Please refresh to verify' : _premium ? 'Premium access verified' : 'No active Premium entitlement',
                      style: const TextStyle(color: Colors.white, fontSize: 12)),
                ]),
              ]),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _panel(child: Row(children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
                const SizedBox(width: 12),
                Expanded(child: Text(_error!, style: const TextStyle(color: Colors.white70))),
                TextButton(onPressed: _refresh, child: const Text('Retry')),
              ])),
            ],
            const SizedBox(height: 25),
            const Text('YOUR MEMBERSHIP BENEFITS', style: TextStyle(
                fontSize: 14, color: Colors.white, fontWeight: FontWeight.w800,
                letterSpacing: .6)),
            const SizedBox(height: 12),
            _panel(child: Column(children: [
              _benefit(Icons.edit_note, 'Free professional profile',
                  'Edit your biography, experience, skills and profile text anytime.', premium: false),
              const Divider(color: Color(0xFF35273F)),
              _benefit(Icons.photo_library_outlined, 'Premium portfolio & gallery',
                  'Upload and publish eligible professional photos and videos.'),
              _benefit(Icons.play_circle_outline, 'Showreel showcase',
                  'Publish professional showreels with active Premium access.'),
              _benefit(Icons.visibility_outlined, 'Existing media retained',
                  'Your previously uploaded media remains in storage after expiry; owner previews remain available.'),
            ])),
            const SizedBox(height: 24),
            const Text('MEMBERSHIP OPTIONS', style: TextStyle(color: Colors.white,
                fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 12),
            _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.card_giftcard, color: _purple),
                const SizedBox(width: 10),
                const Expanded(child: Text('Promotional Premium', style: TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold))),
                Text(_campaignActive ? 'AVAILABLE' : 'NOT ACTIVE', style: TextStyle(
                    color: _campaignActive ? const Color(0xFF8FE4BB) : _muted,
                    fontSize: 10, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 9),
              const Text('Redeem a valid launch campaign code when a campaign is active.',
                  style: TextStyle(color: _muted, fontSize: 12)),
              if (_campaignActive) ...[
                const SizedBox(height: 12),
                TextField(controller: _coupon,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Premium access code', labelStyle: TextStyle(color: _muted),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF57406E))),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: _purple)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: FilledButton(
                  onPressed: _redeeming ? null : _redeemCoupon,
                  style: FilledButton.styleFrom(backgroundColor: _purple),
                  child: Text(_redeeming ? 'Verifying…' : 'Redeem code'),
                )),
              ],
              if (_notice != null) Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_notice!, style: const TextStyle(color: Colors.amberAccent, fontSize: 12)),
              ),
            ])),
            const SizedBox(height: 12),
            _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.auto_awesome, color: _purple),
                const SizedBox(width: 10),
                const Expanded(child: Text('Paid Premium', style: TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold))),
                Text(_paidPlansActive ? 'PLANS LISTED' : 'COMING SOON', style: const TextStyle(
                    color: _muted, fontSize: 10, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 9),
              Text(_paidPlansActive
                  ? 'Craft plans are listed. Secure Premium checkout is not yet enabled.'
                  : 'Craft-based Premium plans are not yet available for purchase.',
                  style: const TextStyle(color: _muted, fontSize: 12)),
            ])),
            const SizedBox(height: 22),
            const Text('Your membership status is verified using Supabase. '
                'Opening this page does not activate a subscription or charge you.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 11, height: 1.5)),
          ],
        ),
      ),
    );
  }
}
