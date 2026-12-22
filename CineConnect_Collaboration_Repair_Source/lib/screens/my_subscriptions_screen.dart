import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Read-only subscription wallet. Uses RLS-protected billing tables.
/// Never infers LIVE entitlement from an order or a TEST subscription.
class MySubscriptionsScreen extends StatefulWidget {
  const MySubscriptionsScreen({super.key});

  @override
  State<MySubscriptionsScreen> createState() => _MySubscriptionsScreenState();
}

class _MySubscriptionsScreenState extends State<MySubscriptionsScreen> {
  static const _background = Color(0xFF0C0911);
  static const _card = Color(0xFF1B1424);
  static const _purple = Color(0xFFAC64F7);
  static const _gold = Color(0xFFE8C789);
  static const _muted = Color(0xFFB9ADC7);
  static const _stroke = Color(0xFF392B48);
  static const _green = Color(0xFF49D6A7);
  static const _red = Color(0xFFF39C99);

  int _selectedTab = 0;
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _subscriptions = [];
  List<Map<String, dynamic>> _orders = [];
  final Map<String, Map<String, dynamic>> _plans = {};
  final Map<String, Map<String, dynamic>> _products = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  String _get(Map<String, dynamic> data, String key, [String fallback = '']) {
    final value = data[key];
    if (value == null || value.toString().trim().isEmpty) return fallback;
    return value.toString().trim();
  }

  String _date(dynamic value) {
    if (value == null) return '—';
    final dt = DateTime.tryParse(value.toString())?.toLocal();
    if (dt == null) return '—';
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${pad(dt.day)} ${_months[dt.month - 1]} ${dt.year}';
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _amount(dynamic value, [String currency = 'INR']) {
    final parsed = num.tryParse(value?.toString() ?? '');
    if (parsed == null) return '—';
    final digits = parsed.toStringAsFixed(2).split('.');
    final whole = digits.first;
    final indian = whole.length <= 3
        ? whole
        : '${whole.substring(0, whole.length - 3).replaceAllMapped(RegExp(r'\B(?=(\d{2})+(?!\d))'), (m) => ',')},${whole.substring(whole.length - 3)}';
    return '${currency.trim() == 'INR' ? '₹' : '$currency '}$indian.${digits.last}';
  }

  Map<String, dynamic> _plan(Map<String, dynamic> row) =>
      _plans[_get(row, 'plan_id')] ?? const {};

  Map<String, dynamic> _product(Map<String, dynamic> row) =>
      _products[_get(_plan(row), 'product_id')] ?? const {};

  String _productName(Map<String, dynamic> row) =>
      _get(_product(row), 'product_name', 'Cine Connect Subscription');

  String _planName(Map<String, dynamic> row) =>
      _get(_plan(row), 'plan_name', 'Subscription plan');

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final db = Supabase.instance.client;
      final user = db.auth.currentUser;
      if (user == null) throw StateError('Sign in to view your subscriptions.');

      // Owner-scoped query AND database-side RLS both protect customer records.
      final results = await Future.wait([
        db.from('cc_user_subscriptions').select(
          'id,user_id,plan_id,status,started_at,current_period_start,'
          'current_period_end,next_renewal_at,auto_renew,is_test,created_at',
        ).eq('user_id', user.id).order('created_at', ascending: false).limit(100),
        db.from('cc_billing_orders').select(
          'id,user_id,subscription_id,plan_id,total_amount,currency_code,'
          'status,gateway,gateway_order_id,is_test,created_at',
        ).eq('user_id', user.id).order('created_at', ascending: false).limit(100),
      ]);
      final subscriptions = List<Map<String, dynamic>>.from(results[0]);
      final orders = List<Map<String, dynamic>>.from(results[1]);

      final planIds = <String>{
        ...subscriptions.map((e) => _get(e, 'plan_id')),
        ...orders.map((e) => _get(e, 'plan_id')),
      }..remove('');
      final plans = <String, Map<String, dynamic>>{};
      final products = <String, Map<String, dynamic>>{};
      if (planIds.isNotEmpty) {
        try {
          final data = await db.from('cc_subscription_plans')
              .select('id,product_id,plan_name,billing_interval,interval_count')
              .inFilter('id', planIds.toList());
          for (final item in List<Map<String, dynamic>>.from(data)) {
            plans[item['id'].toString()] = item;
          }
          final productIds = plans.values
              .map((p) => p['product_id']?.toString() ?? '')
              .where((p) => p.isNotEmpty).toSet();
          if (productIds.isNotEmpty) {
            final data = await db.from('cc_subscription_products')
                .select('id,product_name,product_type')
                .inFilter('id', productIds.toList());
            for (final item in List<Map<String, dynamic>>.from(data)) {
              products[item['id'].toString()] = item;
            }
          }
        } catch (error) {
          // Do not hide billing records when optional display labels fail.
          debugPrint('Billing catalog labels unavailable: $error');
        }
      }
      if (!mounted) return;
      setState(() {
        _subscriptions = subscriptions;
        _orders = orders;
        _plans
          ..clear()
          ..addAll(plans);
        _products
          ..clear()
          ..addAll(products);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is PostgrestException
            ? 'Unable to load billing records (${error.code ?? 'database error'}).'
            : error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
      case 'test_active':
      case 'paid':
      case 'test_captured':
        return _green;
      case 'pending':
      case 'awaiting_payment':
      case 'partially_refunded':
      case 'past_due':
        return _gold;
      case 'failed':
      case 'cancelled':
      case 'expired':
      case 'refunded':
      case 'suspended':
        return _red;
      default:
        return _muted;
    }
  }

  String _statusLabel(String status) => status
      .replaceAll('_', ' ')
      .toUpperCase();

  Widget _statusChip(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.36)),
      ),
      child: Text(_statusLabel(status),
          style: TextStyle(color: color, fontSize: 10,
              fontWeight: FontWeight.w800, letterSpacing: .35)),
    );
  }

  Widget _infoColumn(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: const TextStyle(
              color: _muted, fontSize: 10, letterSpacing: .8,
              fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(value, style: const TextStyle(color: Colors.white,
              fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      );

  Widget _panel({required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _stroke),
          boxShadow: const [BoxShadow(color: Color(0x22000000),
              blurRadius: 18, offset: Offset(0, 5))],
        ),
        child: child,
      );

  Widget _subscriptionCard(Map<String, dynamic> sub) {
    final test = sub['is_test'] == true;
    final status = _get(sub, 'status', 'Unknown');
    return _panel(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFF39224D),
                borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.workspace_premium_rounded,
                color: _gold, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_productName(sub), style: const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 5),
              Text(_planName(sub), style: const TextStyle(
                  color: _muted, fontSize: 12)),
            ],
          )),
        ]),
        const SizedBox(height: 13),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _statusChip(status),
          _environmentChip(test),
        ]),
        const Padding(padding: EdgeInsets.symmetric(vertical: 15),
            child: Divider(height: 1, color: _stroke)),
        Row(children: [
          Expanded(child: _infoColumn('Started', _date(
              sub['current_period_start'] ?? sub['started_at']))),
          Expanded(child: _infoColumn('Valid until',
              _date(sub['current_period_end']))),
        ]),
        if (test) ...[
          const SizedBox(height: 14),
          const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline_rounded, color: _gold, size: 15),
            SizedBox(width: 7),
            Expanded(child: Text('TEST subscription — no LIVE paid access.',
                style: TextStyle(color: _gold, fontSize: 11.5))),
          ]),
        ],
      ],
    ));
  }

  Widget _environmentChip(bool test) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: test ? const Color(0xFF3B2D1A) : const Color(0xFF17382F),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: test ? const Color(0xFF765D31) : _green),
        ),
        child: Text(test ? 'TEST MODE' : 'LIVE',
            style: TextStyle(color: test ? _gold : _green,
                fontSize: 10, letterSpacing: .6, fontWeight: FontWeight.w900)),
      );

  Widget _orderCard(Map<String, dynamic> order) {
    final status = _get(order, 'status', 'Unknown');
    final reference = _get(order, 'gateway_order_id');
    final displayRef = reference.isNotEmpty ? reference : _get(order, 'id');
    final test = order['is_test'] == true;
    return _panel(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFF30233F),
                borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.receipt_long_rounded,
                color: _purple, size: 23)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_productName(order), style: const TextStyle(
                  color: Colors.white, fontSize: 16,
                  fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(_planName(order), style: const TextStyle(
                  color: _muted, fontSize: 12)),
            ],
          )),
          const SizedBox(width: 6),
          Text(_amount(order['total_amount'], _get(order, 'currency_code', 'INR')),
              style: const TextStyle(color: _gold, fontSize: 15,
                  fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8,
            children: [_statusChip(status), _environmentChip(test)]),
        const Padding(padding: EdgeInsets.symmetric(vertical: 15),
            child: Divider(height: 1, color: _stroke)),
        _infoColumn('Order reference', displayRef),
        const SizedBox(height: 13),
        Row(children: [
          Expanded(child: _infoColumn('Date', _date(order['created_at']))),
          Expanded(child: _infoColumn('Gateway',
              _get(order, 'gateway', '—').toUpperCase())),
        ]),
      ],
    ));
  }

  Widget _tab(int index, IconData icon, String title, int count) {
    final active = _selectedTab == index;
    return Expanded(child: InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          gradient: active ? const LinearGradient(colors: [
            Color(0xFF7832C1), Color(0xFFB05AF4),
          ]) : null,
          border: active ? null : Border.all(color: const Color(0xFF4D365B)),
          boxShadow: active ? const [BoxShadow(color: Color(0x448A38D3),
              blurRadius: 14, offset: Offset(0, 4))] : null,
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 17, color: active ? Colors.white : _muted),
          const SizedBox(width: 6),
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: active ? Colors.white : _muted,
                  fontSize: 12, fontWeight: FontWeight.w800))),
          const SizedBox(width: 6),
          Container(padding: const EdgeInsets.symmetric(horizontal: 6,
              vertical: 2), decoration: BoxDecoration(
                color: active ? const Color(0x33FFFFFF) : const Color(0xFF30243A),
                borderRadius: BorderRadius.circular(10)),
              child: Text('$count', style: TextStyle(
                  fontSize: 10, color: active ? Colors.white : _muted,
                  fontWeight: FontWeight.w800))),
        ]),
      ),
    ));
  }

  Widget _emptyState({required IconData icon, required String title,
      required String message}) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 54, 24, 28),
    child: Column(children: [
      Container(padding: const EdgeInsets.all(18),
        decoration: const BoxDecoration(color: Color(0xFF281A36),
            shape: BoxShape.circle),
        child: Icon(icon, size: 34, color: _purple)),
      const SizedBox(height: 18),
      Text(title, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, color: Colors.white,
              fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text(message, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: _muted, height: 1.5)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final showSubs = _selectedTab == 0;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: const Color(0xFF17101F),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('My Subscriptions', style: TextStyle(
            fontWeight: FontWeight.w900, fontSize: 19)),
        actions: [
          IconButton(onPressed: _loading ? null : _refresh,
            tooltip: 'Refresh billing records',
            icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: RefreshIndicator(
        color: _purple,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 28),
          children: [
            // const Text('Your membership', style: TextStyle(
            //     color: Colors.white, fontSize: 23,
            //     fontWeight: FontWeight.w900)),
            // const SizedBox(height: 6),
            const Text('Complete list of your subscriptions and checkout history.',
                style: TextStyle(color: _muted, fontSize: 16.5)),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: const Color(0xFF21182B),
                  border: Border.all(color: _stroke),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                _tab(0, Icons.workspace_premium_outlined,
                    'Subscriptions', _subscriptions.length),
                const SizedBox(width: 7),
                _tab(1, Icons.history_rounded,
                    'Checkout History', _orders.length),
              ]),
            ),
            const SizedBox(height: 20),
            if (_loading) const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(child: CircularProgressIndicator(color: _purple)),
            ) else if (_error != null) ...[
              _emptyState(icon: Icons.error_outline_rounded,
                  title: 'Unable to load billing records', message: _error!),
              Center(child: OutlinedButton.icon(onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'))),
            ] else if (showSubs) ...[
              if (_subscriptions.isEmpty)
                _emptyState(icon: Icons.workspace_premium_outlined,
                    title: 'No subscriptions yet',
                    message: 'Your TEST and LIVE subscriptions will appear here after verification.'),
              ..._subscriptions.map(_subscriptionCard),
            ] else ...[
              if (_orders.isEmpty)
                _emptyState(icon: Icons.receipt_long_outlined,
                    title: 'No checkout history yet',
                    message: 'Your checkout attempts will appear here.'),
              ..._orders.map(_orderCard),
            ],
          ],
        ),
      ),
    );
  }
}
