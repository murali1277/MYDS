import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cine_checkout_screen.dart';
import 'cine_checkout_history_screen.dart';

/// Browse centrally managed subscription plans.
/// This is a Phase-1 catalog/quote screen, NOT a payment checkout.
/// New subscriptions must only be created by a verified server-side payment flow.
class CineSubscriptionCatalogScreen extends StatefulWidget {
  const CineSubscriptionCatalogScreen({super.key});

  @override
  State<CineSubscriptionCatalogScreen> createState() =>
      _CineSubscriptionCatalogScreenState();
}

class _CineSubscriptionCatalogScreenState
    extends State<CineSubscriptionCatalogScreen> {
  static const _bg = Color(0xFF0C0914);
  static const _panel = Color(0xFF21162D);
  static const _purple = Color(0xFFA43AF5);
  static const _muted = Color(0xFFCEBBDD);

  final _coupon = TextEditingController();
  bool _loading = true;
  bool _quoting = false;
  String? _error;
  String? _planId;
  String _productFilter = 'all';
  String _billingFilter = 'all';
  Map<String, dynamic>? _quote;
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _plans = [];

  @override
  void initState() {
    super.initState();
    _load();
    _coupon.addListener(() {
      if (mounted && _quote != null) setState(() => _quote = null);
    });
  }

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final db = Supabase.instance.client;
      final products = await db.from('cc_subscription_products')
          .select('id,product_name,product_type,description')
          .eq('is_active', true).order('product_name');
      final plans = await db.from('cc_subscription_plans')
          .select('id,product_id,plan_name,billing_interval,interval_count,price_amount,currency_code')
          .eq('is_active', true).order('price_amount');
      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(products);
        _plans = List<Map<String, dynamic>>.from(plans);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Subscription plans are unavailable right now. Please try again.';
      });
    }
  }

  String _money(Object? amount) {
    final number = num.tryParse('$amount') ?? 0;
    return '₹${number.toStringAsFixed(2)}';
  }

  Future<void> _getQuote(String id) async {
    if (_quoting) return;
    setState(() { _quoting = true; _planId = id; _error = null; _quote = null; });
    try {
      final raw = await Supabase.instance.client.rpc(
        'cc_subscription_quote',
        params: {
          'p_plan_id': id,
          'p_coupon_code': _coupon.text.trim().isEmpty ? null : _coupon.text.trim(),
        },
      );
      if (mounted) setState(() => _quote = Map<String, dynamic>.from(raw as Map));
    } on PostgrestException catch (e) {
      if (mounted) setState(() => _error = e.message.toLowerCase().contains('coupon')
          ? 'This coupon is not available for the selected plan. Please check the code. 🎟️'
          : 'We could not confirm the offer right now. Please try again.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Please try again in a moment.');
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _panel, borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF59316F)),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final productsById = <String, Map<String, dynamic>>{
      for (final item in _products) item['id'].toString(): item,
    };
    final visiblePlans = _plans.where((plan) {
      final product = productsById['${plan['product_id']}'];
      if (product == null) return false;
      if (_productFilter != 'all' && product['product_type'] != _productFilter) return false;
      if (_billingFilter != 'all' && plan['billing_interval'] != _billingFilter) return false;
      return true;
    }).toList();
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF17101F),
        foregroundColor: Colors.white,
        title: const Text('Cine Connect Plans'),
        actions: [
          IconButton(tooltip: 'My Orders', icon: const Icon(Icons.receipt_long),
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const CineCheckoutHistoryScreen()))),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _purple))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Explore Subscriptions', style: TextStyle(
                  color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text('Choose a craft, service or premium membership.',
                  style: TextStyle(color: _muted)),
                const SizedBox(height: 16),
                const Text('Membership category', style: TextStyle(color: _muted)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final kind in ['all', 'craft', 'service'])
                    ChoiceChip(
                      label: Text(kind == 'all' ? 'All' : kind == 'craft' ? '24 Crafts' : 'Services'),
                      selected: _productFilter == kind,
                      onSelected: (_) => setState(() { _productFilter = kind; _quote = null; }),
                      selectedColor: _purple,
                      backgroundColor: _panel,
                      labelStyle: const TextStyle(color: Colors.white),
                    ),
                ]),
                const SizedBox(height: 12),
                const Text('Billing period', style: TextStyle(color: _muted)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, children: [
                  for (final period in ['all', 'month', 'year'])
                    ChoiceChip(
                      label: Text(period == 'all' ? 'All' : period == 'month' ? 'Monthly' : 'Yearly'),
                      selected: _billingFilter == period,
                      onSelected: (_) => setState(() { _billingFilter = period; _quote = null; }),
                      selectedColor: _purple,
                      backgroundColor: _panel,
                      labelStyle: const TextStyle(color: Colors.white),
                    ),
                ]),
                const SizedBox(height: 18),
                TextField(
                  controller: _coupon,
                  style: const TextStyle(color: Colors.white),
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Coupon code (optional)',
                    labelStyle: const TextStyle(color: _muted),
                    prefixIcon: const Icon(Icons.confirmation_number_outlined,
                      color: _purple),
                    filled: true, fillColor: _panel,
                    enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Color(0xFF78459A)),
                      borderRadius: BorderRadius.circular(14)),
                    focusedBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: _purple),
                      borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 14),
                if (_error != null) _card(Text(_error!,
                  style: const TextStyle(color: Color(0xFFFFAAAB)))),
                if (visiblePlans.isEmpty) _card(const Text(
                  'Plans are not published yet. The Super Admin must configure active products and prices first.',
                  style: TextStyle(color: _muted))),
                for (final plan in visiblePlans)
                    _card(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${productsById['${plan['product_id']}']?['product_name'] ?? 'Membership'}',
                          style: const TextStyle(color: Colors.white,
                            fontSize: 17, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text('${plan['plan_name']} · Every ${plan['interval_count']} ${plan['billing_interval']}(s)',
                          style: const TextStyle(color: _muted)),
                        const SizedBox(height: 7),
                        Text(_money(plan['price_amount']),
                          style: const TextStyle(color: Color(0xFFD298FF),
                            fontSize: 22, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        SizedBox(width: double.infinity, child: FilledButton.icon(
                          onPressed: _quoting ? null : () => _getQuote('${plan['id']}'),
                          style: FilledButton.styleFrom(backgroundColor: _purple),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: Text(_quoting && _planId == '${plan['id']}'
                            ? 'Checking…' : 'View Price & Offer'),
                        )),
                        if (_quote != null && _planId == '${plan['id']}') ...[
                          const SizedBox(height: 14),
                          const Divider(color: Color(0xFF513367)),
                          Text('Plan: ${_money(_quote!['subtotal_amount'])}',
                            style: const TextStyle(color: Colors.white)),
                          Text('Coupon discount: −${_money(_quote!['discount_amount'])}',
                            style: const TextStyle(color: _muted)),
                          Text('Subtotal after discount: ${_money(_quote!['total_before_tax'])}',
                            style: const TextStyle(color: Color(0xFFB77AFF),
                              fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          const Text('Tax and final payable amount are calculated at verified checkout. No payment will be taken here.',
                            style: TextStyle(color: _muted, fontSize: 12)),
                          const SizedBox(height: 12),
                          SizedBox(width: double.infinity, child: FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: _purple),
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => CineCheckoutScreen(
                                planId: '${plan['id']}',
                                productName: '${productsById['${plan['product_id']}']?['product_name'] ?? ''}',
                                couponCode: _coupon.text.trim(),
                              ))),
                            icon: const Icon(Icons.shopping_cart_checkout),
                            label: const Text('Continue to Test Checkout'),
                          )),
                        ],
                      ],
                    )),
              ],
            ),
    );
  }
}
