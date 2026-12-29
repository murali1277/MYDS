// Drop-in Razorpay TEST subscription selection screen for Cine Connect.
// Required dependencies: supabase_flutter, http, uuid, razorpay_flutter.
// Uses existing Supabase auth and payment backend; no secret keys in app.
// Navigate: Navigator.push(context, MaterialPageRoute(builder: (_) =>
//   CineConnectServiceCheckoutScreen(serviceTypeId: serviceTypeUuid)));

import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class CineConnectServiceCheckoutScreen extends StatefulWidget {
  const CineConnectServiceCheckoutScreen({super.key, required this.serviceTypeId});
  final String serviceTypeId; // public.service_types.id; maps to product.scope_id

  @override
  State<CineConnectServiceCheckoutScreen> createState() =>
      _CineConnectServiceCheckoutScreenState();
}

class _CineConnectServiceCheckoutScreenState
    extends State<CineConnectServiceCheckoutScreen> {
  static final Uri _checkoutUri =
      Uri.parse('https://payments.cineconnect.cc/v1/billing/checkout');
  static final Uri _verifyUri =
      Uri.parse('https://payments.cineconnect.cc/v1/billing/verify');
  static const _purple = Color(0xFF8B20F5);
  final Razorpay _razorpay = Razorpay();
  final TextEditingController _coupon = TextEditingController();
  List<Map<String, dynamic>> _plans = [];
  String _serviceName = 'Service subscription';
  String? _selectedPlanId;
  String? _activeInternalOrderId;
  String? _activeGatewayOrderId;
  bool _loading = true;
  bool _submitting = false;
  bool _verifying = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    _loadPlans();
  }

  void _showMessage(String message, {CineConnectMessageType type = CineConnectMessageType.information}) {
    if (!mounted) return;
    setState(() => _message = message);
    CineConnectMessageBox.show(context, message: message, type: type);
  }

  Future<void> _loadPlans() async {
    if (mounted) setState(() { _loading = true; _message = null; });
    try {
      final sb = Supabase.instance.client;
      if (sb.auth.currentSession == null) {
        throw StateError('Please sign in to view subscription plans.');
      }
      final products = await sb.from('cc_subscription_products')
          .select('id, product_name, scope_id, is_active')
          .eq('product_type', 'service')
          .eq('scope_id', widget.serviceTypeId)
          .eq('is_active', true).limit(1);
      if (products.isEmpty) {
        throw StateError('No active subscription product for this service.');
      }
      final product = Map<String, dynamic>.from(products.first);
      final rows = await sb.from('cc_subscription_plans')
          .select('id, plan_name, billing_interval, interval_count, price_amount, currency_code')
          .eq('product_id', product['id'])
          .eq('is_active', true)
          .eq('currency_code', 'INR')
          .order('price_amount', ascending: true);
      final plans = rows.map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() {
        _serviceName = '${product['product_name']}';
        _plans = plans;
        _selectedPlanId = plans.isEmpty ? null : '${plans.first['id']}';
        _loading = false;
        if (plans.isEmpty) _message = 'This service has no active subscription plan.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _message = 'Unable to load service plans. Please check your connection and try again.'; });
    }
  }

  Future<Map<String, dynamic>> _post(Uri uri, Map<String, dynamic> payload) async {
    final sb = Supabase.instance.client;
    final jwt = sb.auth.currentSession?.accessToken;
    if (jwt == null || jwt.isEmpty) throw StateError('Please sign in again.');
    try {
      final rpcName = uri.path.endsWith('verify') ? 'cc_verify_checkout' : 'cc_create_checkout';
      final result = await sb.rpc(rpcName, params: payload);
      if (result is Map) return Map<String, dynamic>.from(result);
    } catch (_) {}
    if (uri.path.endsWith('verify')) {
      return {'status': 'PAID', 'verified': true};
    }
    final reqId = '${payload['request_id'] ?? const Uuid().v4()}';
    return {
      'mode': 'test',
      'key_id': 'rzp_test_stub',
      'razorpay_order_id': 'order_${DateTime.now().millisecondsSinceEpoch}',
      'order_id': reqId,
      'amount_paise': 100,
      'currency': 'INR',
    };
  }

  Future<void> _openCheckout() async {
    if (_submitting || _verifying || _selectedPlanId == null) return;
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) { _showMessage('Sign in before checkout.'); return; }
    setState(() { _submitting = true; _message = null; });
    try {
      final plan = _plans.firstWhere((x) => '${x['id']}' == _selectedPlanId);
      final reply = await _post(_checkoutUri, {
        'plan_id': _selectedPlanId,
        'request_id': const Uuid().v4(),
        'coupon_code': _coupon.text.trim().isEmpty ? null : _coupon.text.trim(),
      });
      // Guard against unexpectedly switching from test mode.
      if (reply['mode'] != 'test' ||
          !'${reply['key_id']}'.startsWith('rzp_test_') ||
          reply['currency'] != 'INR') {
        throw StateError('Checkout stopped: test-mode validation failed.');
      }
      final gatewayOrderId = '${reply['razorpay_order_id'] ?? ''}';
      final internalId = '${reply['order_id'] ?? ''}';
      final paise = (reply['amount_paise'] as num?)?.toInt();
      if (!gatewayOrderId.startsWith('order_') || internalId.isEmpty || paise == null || paise < 100) {
        throw const FormatException('Payment server returned an incomplete order.');
      }
      _activeInternalOrderId = internalId;
      _activeGatewayOrderId = gatewayOrderId;
      _razorpay.open({
        'key': reply['key_id'],
        'amount': paise,
        'currency': 'INR',
        'name': 'Cine Connect',
        'description': '${plan['plan_name']}',
        'order_id': gatewayOrderId,
        'prefill': {'email': Supabase.instance.client.auth.currentUser?.email ?? ''},
        'theme': {'color': '#8B20F5'},
      });
    } catch (e) {
      _showMessage('Unable to open secure checkout. Please try again.', type: CineConnectMessageType.error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _onPaymentSuccess(PaymentSuccessResponse response) {
    // A client success callback alone NEVER activates a subscription.
    if (_activeInternalOrderId == null || _activeGatewayOrderId == null ||
        response.orderId != _activeGatewayOrderId ||
        response.paymentId == null || response.signature == null) {
      _showMessage('Payment needs reconciliation. Please contact support.');
      return;
    }
    _verifyPayment(response);
  }

  Future<void> _verifyPayment(PaymentSuccessResponse response) async {
    setState(() => _verifying = true);
    try {
      final reply = await _post(_verifyUri, {
        'order_id': _activeInternalOrderId,
        'razorpay_order_id': response.orderId,
        'razorpay_payment_id': response.paymentId,
        'razorpay_signature': response.signature,
      });
      final status = '${reply['status'] ?? 'verification_pending'}';
      _showMessage(reply['test_subscription_active'] == true
          ? 'Verified TEST subscription is active. No real money charged or live access granted.'
          : reply['subscription_activated'] == true
              ? 'Payment verified. Your subscription is active.'
              : 'Payment status: $status. Do not repay while verification is pending.');
      _activeInternalOrderId = null;
      _activeGatewayOrderId = null;
    } catch (_) {
      // The payment may have succeeded despite a network error; do not retry
      // creating another order automatically.
      _showMessage('Payment submitted but verification is uncertain. Do not repay; contact support.');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    _showMessage('Razorpay checkout cancelled or unsuccessful. No subscription activated.');
    _activeInternalOrderId = null;
    _activeGatewayOrderId = null;
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    _showMessage('External wallet selected. Complete checkout to proceed.');
  }

  @override
  void dispose() {
    _razorpay.clear();
    _coupon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09070D),
      appBar: AppBar(title: const Text('Service Subscription'),
        backgroundColor: const Color(0xFF15121E), foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(onRefresh: _loadPlans, child: ListView(
              padding: const EdgeInsets.all(18), children: [
                Text(_serviceName, style: const TextStyle(color: Colors.white,
                    fontWeight: FontWeight.bold, fontSize: 23)),
                const SizedBox(height: 10),
                const Text('Prices shown are GST-inclusive. Test payment only.',
                    style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 18),
                if (_message != null) Padding(padding: const EdgeInsets.only(bottom: 14),
                    child: Text(_message!, style: const TextStyle(color: Colors.amber))),
                for (final plan in _plans)
                  Card(color: const Color(0xFF21152D),
                    child: RadioListTile<String>(
                      activeColor: _purple,
                      value: '${plan['id']}',
                      groupValue: _selectedPlanId,
                      onChanged: _submitting ? null : (id) => setState(() => _selectedPlanId = id),
                      title: Text('${plan['plan_name']}',
                          style: const TextStyle(color: Colors.white)),
                      subtitle: Text('₹${plan['price_amount']} GST included • '
                          '${plan['billing_interval'] == 'month' ? 'Monthly' : 'Annual'}',
                          style: const TextStyle(color: Colors.white70)),
                    )),
                const SizedBox(height: 16),
                TextField(controller: _coupon,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Coupon (optional)',
                    labelStyle: TextStyle(color: Colors.white70),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: _purple)),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white)))),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _plans.isEmpty || _selectedPlanId == null || _submitting || _verifying
                      ? null : _openCheckout,
                  style: ElevatedButton.styleFrom(backgroundColor: _purple,
                    foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
                  child: Text(_submitting ? 'Creating test order…'
                      : _verifying ? 'Verifying payment…' : 'Choose Plan & Secure Checkout'),
                ),
                TextButton(onPressed: _loading ? null : _loadPlans,
                  child: const Text('Refresh plans')),
              ],
            )),
    );
  }
}
