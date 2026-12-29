import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/runtime_theme.dart';

/// Reusable membership choice UI. Selecting a plan NEVER grants entitlements.
/// Requires cc_profile_promo_registration_state() from the staged migration.
/// This screen is deliberately not wired to registration until backend/media
/// enforcement and post-auth redemption are deployed and validated.
enum CineMembershipKind { free, promotional, paid }

class CineMembershipChoice {
  final CineMembershipKind kind;
  final String? couponCode;
  const CineMembershipChoice(this.kind, {this.couponCode});
}

class CineMembershipSelectionScreen extends StatefulWidget {
  const CineMembershipSelectionScreen({super.key});

  @override
  State<CineMembershipSelectionScreen> createState() =>
      _CineMembershipSelectionScreenState();
}

class _CineMembershipSelectionScreenState
    extends State<CineMembershipSelectionScreen> {
  static const _background = Color(0xFF0C0914);
  static const _panel = Color(0xFF21162D);
  static const _accent = Color(0xFF8B20F5);

  Color _paint(Color original, String role) =>
      RuntimeTheme.paint(context, original, role);
  TextStyle _style(String role, TextStyle original, {String colorRole = 'text'}) {
    final runtime = RuntimeTheme.of(context);
    return runtime == null ? original : runtime.style(role, original)
        .copyWith(color: runtime.color(colorRole));
  }
  double get _cardRadius => RuntimeTheme.radius(context, 16);

  final _coupon = TextEditingController();
  CineMembershipKind _choice = CineMembershipKind.free;
  bool _loading = true;
  bool? _promoActive;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCampaignState();
  }

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  Future<void> _loadCampaignState() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final raw = await Supabase.instance.client
          .rpc('cc_profile_promo_registration_state');
      final map = Map<String, dynamic>.from(raw as Map);
      if (!mounted) return;
      setState(() {
        _promoActive = map['promo_active'] == true;
        _loading = false;
        _choice = CineMembershipKind.free;
      });
    } catch (_) {
      if (!mounted) return;
      // Fail closed: free registration stays available, neither upgrade is
      // advertised based on an untrusted default.
      setState(() {
        _promoActive = null;
        _loading = false;
        _choice = CineMembershipKind.free;
        _error = 'Membership offers are temporarily unavailable. You can still join for free.';
      });
    }
  }

  Widget _option(CineMembershipKind kind, IconData icon, String title,
      String subtitle) {
    final selected = _choice == kind;
    return InkWell(
      onTap: () => setState(() => _choice = kind),
      borderRadius: BorderRadius.circular(_cardRadius),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_cardRadius),
          color: selected
              ? (RuntimeTheme.of(context) == null ? const Color(0xFF352044)
                  : Color.alphaBlend(_paint(_accent, 'primary').withAlpha(30), _paint(_panel, 'surface')))
              : _paint(_panel, 'surface'),
          border: Border.all(color: selected ? _paint(_accent, 'primary') : _paint(const Color(0xFF4D345F), 'border'),
              width: selected ? 2 : 1),
        ),
        child: Row(children: [
          Icon(icon, color: _paint(const Color(0xFFE2C2FC), 'primary')),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _style('subsection', const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.bold, fontSize: 16))),
              const SizedBox(height: 4),
              Text(subtitle, style: _style('content', const TextStyle(color: Color(0xFFCEBBDD),
                  fontSize: 12))),
            ])),
          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: _paint(const Color(0xFFCBA1F4), selected ? 'primary' : 'text')),
        ]),
      ),
    );
  }

  void _continue() {
    if (_choice != CineMembershipKind.free && _promoActive == null) return;
    if (_choice == CineMembershipKind.promotional) {
      final code = _coupon.text.trim().toUpperCase();
      if (code.length < 8 || !RegExp(r'^[A-Z0-9_-]+$').hasMatch(code)) {
        setState(() => _error = 'Enter a valid promotional access code.');
        return;
      }
      Navigator.of(context).pop(CineMembershipChoice(_choice, couponCode: code));
    } else {
      Navigator.of(context).pop(CineMembershipChoice(_choice));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: RuntimeTheme.uiPaint(context, _background, 'authBackground'),
    appBar: AppBar(title: const Text('CINE CONNECT'),
        backgroundColor: RuntimeTheme.uiPaint(context, const Color(0xFF17101F), 'authBackground'),
        surfaceTintColor: RuntimeTheme.of(context) == null ? null : Colors.transparent,
        foregroundColor: _paint(Colors.white, 'text')),
    body: ColoredBox(
      color: RuntimeTheme.uiPaint(context, _background, 'authBackground'),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Choose Your Membership',
          style: _style('page', const TextStyle(color: Colors.white, fontSize: 24,
              fontWeight: FontWeight.bold))),
      const SizedBox(height: 8),
      Text('Create your professional identity. Choose how to start.',
          style: _style('content', const TextStyle(color: Color(0xFFCEBBDD)))),
      const SizedBox(height: 24),
      _option(CineMembershipKind.free, Icons.person_outline, 'Free Membership',
          'Edit your complete text profile. Media publication remains locked.'),
      if (_loading) const Center(child: Padding(
          padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
      if (_promoActive == true)
        _option(CineMembershipKind.promotional, Icons.card_giftcard,
            'Promotional Premium', 'Redeem your launch access code until campaign expiry.'),
      if (_promoActive == false)
        _option(CineMembershipKind.paid, Icons.workspace_premium_outlined,
            'Paid Premium', 'Choose an eligible monthly or annual craft plan after registration.'),
      if (_promoActive == true && _choice == CineMembershipKind.promotional)
        TextField(controller: _coupon,
          maxLength: 100,
          textCapitalization: TextCapitalization.characters,
          style: RuntimeTheme.uiTypography(context, 'input', 'fieldText', const TextStyle(color: Colors.white)),
          decoration: InputDecoration(labelText: 'Premium Access Coupon',
            labelStyle: RuntimeTheme.uiTypography(context, 'label', 'fieldLabel', const TextStyle(color: Color(0xFFCEBBDD))),
            prefixIcon: const Icon(Icons.confirmation_number_outlined))),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12),
          child: Text(_error!, style: _style('error', const TextStyle(color: Colors.orangeAccent), colorRole: 'error'))),
      const SizedBox(height: 12),
      FilledButton(onPressed: _loading ? null : _continue,
        style: RuntimeTheme.of(context) == null
          ? FilledButton.styleFrom(backgroundColor: _accent, minimumSize: const Size.fromHeight(52))
          : null,
        child: const Text('Continue Registration')),
      const SizedBox(height: 12),
      Text('Registration remains free. A choice is not an active subscription.',
        textAlign: TextAlign.center,
        style: _style('helper', const TextStyle(color: Color(0xFFCEBBDD), fontSize: 12))),
    ]))),
  );
}
