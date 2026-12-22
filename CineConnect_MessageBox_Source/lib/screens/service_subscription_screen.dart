import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cine_razorpay_checkout_screen.dart';

/// Cine Connect subscription selection and pricing.
///
/// During testing, no payment is collected and the next screen explicitly
/// labels the result simulated. Real checkout must use a backend-verified order.
/// Provide [onCheckout] after connecting a verified payment gateway.
class ServiceSubscriptionScreen extends StatefulWidget {
  final String? initialServiceTypeId;
  final Future<void> Function(
    String serviceTypeId,
    String? coupon,
    String paymentMethod,
  )? onCheckout;

  const ServiceSubscriptionScreen({
    super.key,
    this.initialServiceTypeId,
    this.onCheckout,
  });

  @override
  State<ServiceSubscriptionScreen> createState() => _ServiceSubscriptionScreenState();
}

class _ServiceSubscriptionScreenState extends State<ServiceSubscriptionScreen> {
  static const purple = Color(0xFF9B35F5);
  static const bg = Color(0xFF0B0910);
  static const panel = Color(0xFF1D1427);
  static const muted = Color(0xFFBBAFC9);
  final _couponController = TextEditingController();

  List<Map<String, dynamic>> _plans = [];
  String? _selectedId;
  Map<String, dynamic>? _quote;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _loadPlans() async {
    try {
      // Existing active-service SELECT RLS policy remains in effect.
      final rows = await Supabase.instance.client
          .from('service_types')
          .select('id, service_name, subscription_cost')
          .eq('is_active', true)
          .order('display_order');
      if (!mounted) return;
      final plans = List<Map<String, dynamic>>.from(rows);
      setState(() {
        _plans = plans;
        _selectedId = plans.any((p) => p['id'].toString() == widget.initialServiceTypeId)
            ? widget.initialServiceTypeId
            : (plans.isEmpty ? null : plans.first['id'].toString());
        _loading = false;
      });
      if (_selectedId != null) await _refreshQuote();
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'Unable to load service subscriptions: $e'; });
    }
  }

  // Show cinema-themed, actionable feedback instead of database exceptions.
  String _friendlyQuoteError(Object error) {
    if (error is PostgrestException) {
      final message = error.message.toLowerCase();
      if (message.contains('invalid coupon')) {
        return 'This coupon isn\'t in the spotlight yet! 🎟️\n'
            'Please check the code and try again.';
      }
      if (message.contains('not configured') || message.contains('subscription price')) {
        return 'This subscription plan isn\'t ready yet. '
            'Please choose another service or try again later.';
      }
    }
    return 'We couldn\'t check your subscription offer right now. '
        'Please try again in a moment.';
  }

  Future<void> _refreshQuote({bool showError = true}) async {
    if (_selectedId == null || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final code = _couponController.text.trim();
      final response = await Supabase.instance.client.rpc(
        'cine_service_subscription_quote',
        params: {
          'p_service_type_id': _selectedId,
          'p_coupon_code': code.isEmpty ? null : code,
        },
      );
      if (!mounted) return;
      setState(() { _quote = Map<String, dynamic>.from(response as Map); });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _quote = null; // Never keep an old amount after a failed quote.
        if (showError) _error = _friendlyQuoteError(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _money(Object? value) {
    final amount = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return '₹${amount.toStringAsFixed(2)}';
  }

  // Phase 4: Resolve an approved, published central-catalog plan for this service.
  // Never infer billing period or payable amount from service_types.subscription_cost.
  Future<void> _showPaymentOptions() async {
    if (_busy || _selectedId == null) return;
    final serviceId = _selectedId!;
    const backend = String.fromEnvironment('CC_PAYMENT_API_URL', defaultValue: 'https://supabase.cineconnect.cc');
    setState(() { _busy = true; _error = null; });
    try {
      final db = Supabase.instance.client;
      final products = await db.from('cc_subscription_products')
          .select('id')
          .eq('product_type', 'service')
          .eq('scope_id', serviceId)
          .eq('is_active', true)
          .limit(1);
      if (products.isEmpty) {
        throw StateError('This service has no published subscription plan yet.');
      }
      final productId = products.first['id'].toString();
      final rows = await db.from('cc_subscription_plans')
          .select('id,plan_name,billing_interval,interval_count,price_amount,currency_code')
          .eq('product_id', productId)
          .eq('is_active', true)
          .order('price_amount');
      if (!mounted) return;
      final plans = List<Map<String, dynamic>>.from(rows);
      if (plans.isEmpty) throw StateError('Monthly and yearly plans are not published for this service.');
      setState(() => _busy = false);
      final picked = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        backgroundColor: panel,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Choose subscription plan', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Final price and coupons are verified on the payment server.', style: TextStyle(color: muted)),
              const SizedBox(height: 14),
              for (final p in plans)
                ListTile(
                  title: Text((p['plan_name'] ?? 'Subscription').toString(), style: const TextStyle(color: Colors.white)),
                  subtitle: Text('${p['interval_count']} ${p['billing_interval']}(s) • ${p['currency_code']}', style: const TextStyle(color: muted)),
                  trailing: Text(_money(p['price_amount']), style: const TextStyle(color: Color(0xFFD6A2FF), fontWeight: FontWeight.w700)),
                  onTap: () => Navigator.pop(sheetContext, p),
                ),
            ]),
          ),
        ),
      );
      if (!mounted || picked == null) return;
      final selected = _plans.firstWhere((p) => p['id'].toString() == serviceId);
      final serviceName = (selected['service_name'] ?? 'Production Service').toString();
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
        builder: (_) => CineRazorpayCheckoutScreen(
          planId: picked['id'].toString(),
          backendBaseUrl: backend,
          couponCode: _couponController.text.trim(),
          title: '$serviceName — ${picked['plan_name']}',
          serviceTypeId: serviceId,
          serviceName: serviceName,
        ),
      ));
      if (saved == true && mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e is StateError
          ? e.message.toString()
          : 'Unable to load approved subscription plans right now. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(backgroundColor: const Color(0xFF15101B), title: const Text('Service Subscription'), foregroundColor: Colors.white),
      body: _loading ? const Center(child: CircularProgressIndicator(color: purple)) :
      ListView(padding: const EdgeInsets.all(18), children: [
        Text('Choose your service', style: titleStyle),
        const SizedBox(height: 6),
        const Text('Join the Cine Connect service ecosystem.', style: TextStyle(color: muted)),
        const SizedBox(height: 18),
        if (_plans.isEmpty) const Text('No active subscription plans are available.', style: TextStyle(color: muted)),
        for (final plan in _plans) ...[
          Card(
            color: panel,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: _selectedId == plan['id'].toString() ? purple : const Color(0xFF3D294C))),
            child: RadioListTile<String>(
              activeColor: purple,
              value: plan['id'].toString(),
              groupValue: _selectedId,
              onChanged: (value) async {
                setState(() { _selectedId = value; _quote = null; _error = null; });
                await _refreshQuote();
              },
              title: Text('${plan['service_name'] ?? 'Service'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              subtitle: Text(_money(plan['subscription_cost']), style: const TextStyle(color: Color(0xFFD1A4FF))),
            ),
          ),
          const SizedBox(height: 6),
        ],
        const SizedBox(height: 16),
        Text('Coupon code', style: titleStyle.copyWith(fontSize: 17)),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(child: TextField(
            controller: _couponController,
            style: const TextStyle(color: Colors.white),
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'Enter coupon code', hintStyle: const TextStyle(color: muted),
              filled: true, fillColor: panel,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Color(0xFF493054)), borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (_) => setState(() { _quote = null; _error = null; }),
          )),
          const SizedBox(width: 9),
          OutlinedButton(onPressed: _busy ? null : _refreshQuote, child: const Text('Apply')),
        ]),
        const SizedBox(height: 20),
        if (_error != null)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF291A34),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF8B20F5).withOpacity(.65)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.confirmation_number_outlined, color: Color(0xFFC990FF), size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(_error!, style: const TextStyle(
                  color: Colors.white, fontSize: 13, height: 1.45,
                  fontWeight: FontWeight.w500,
                ))),
              ],
            ),
          ),
        if (_quote != null) Container(
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: purple.withOpacity(.5))),
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            _priceRow('Legacy reference cost', _money(_quote!['subscription_cost'])),
            const SizedBox(height: 8),
            _priceRow('Coupon discount (${_quote!['discount_percentage']}%)', '- ${_money(_quote!['discount_amount'])}'),
            const Divider(color: Color(0xFF493054), height: 26),
            _priceRow('Legacy reference total', _money(_quote!['final_amount']), strong: true),
          ]),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: (_selectedId == null || _busy) ? null : _showPaymentOptions,
          icon: const Icon(Icons.lock_outline),
          label: Text(_busy ? 'Loading plans…' : 'Choose Plan & Secure Checkout'),
          style: FilledButton.styleFrom(backgroundColor: purple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(52)),
        ),
        const SizedBox(height: 8),
        const Text('Final payable amount will be calculated from the approved monthly/yearly plan by the secure payment server.',
          textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
      ]),
    );
  }

  Widget _priceRow(String label, String value, {bool strong = false}) =>
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Expanded(child: Text(label, style: TextStyle(color: strong ? Colors.white : muted, fontWeight: strong ? FontWeight.bold : FontWeight.normal))),
      Text(value, style: TextStyle(color: strong ? const Color(0xFFC78AFF) : Colors.white, fontWeight: FontWeight.bold, fontSize: strong ? 19 : 14)),
    ]);
}
