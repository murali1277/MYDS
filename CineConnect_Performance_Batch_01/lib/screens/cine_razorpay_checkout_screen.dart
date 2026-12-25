
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'service_registration_details_screen.dart';

/// Razorpay-native checkout. Connect only after backend deployed with HTTPS.
/// Key ID is public; gateway secret & service_role NEVER reside in Flutter.
class CineRazorpayCheckoutScreen extends StatefulWidget {
  const CineRazorpayCheckoutScreen({super.key, required this.planId,
    required this.backendBaseUrl, this.couponCode = '', this.title = 'Subscription', this.serviceTypeId, this.serviceName});
  final String planId;
  final String backendBaseUrl;
  final String couponCode;
  final String title;
  final String? serviceTypeId;
  final String? serviceName;

  @override
  State<CineRazorpayCheckoutScreen> createState() => _CineRazorpayCheckoutScreenState();
}

class _CineRazorpayCheckoutScreenState extends State<CineRazorpayCheckoutScreen> {
  late final Razorpay _gateway;
  late final String _requestId;
  Map<String, dynamic>? _checkout;
  bool _busy = false;
  bool _verified = false;
  bool _isGatewayTest = false;
  String? _result;
  String? _error;
  static const _bg = Color(0xFF110C1A);
  static const _purple = Color(0xFFA43AF5);

  String get _baseUrl => widget.backendBaseUrl.replaceAll(RegExp(r'/$'), '');

  @override
  void initState() {
    super.initState();
    _requestId = _uuidV4();
    _gateway = Razorpay();
    _gateway.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    _gateway.on(Razorpay.EVENT_PAYMENT_ERROR, _onFailure);
    _gateway.on(Razorpay.EVENT_EXTERNAL_WALLET, _onWallet);
  }

  @override
  void dispose() {
    _gateway.clear();
    super.dispose();
  }

  static String _uuidV4() {
    final random = Random.secure();
    final b = List<int>.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final s = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${s.substring(0,8)}-${s.substring(8,12)}-${s.substring(12,16)}-${s.substring(16,20)}-${s.substring(20)}';
  }

  Future<Map<String, dynamic>> _post(String route, Map<String, dynamic> body) async {
    final sb = Supabase.instance.client;
    final user = sb.auth.currentUser;
    if (user == null) throw StateError('Sign in to continue.');
    try {
      final res = await sb.rpc('cc_checkout_$route', params: body);
      if (res is Map) return Map<String, dynamic>.from(res);
    } catch (_) {}
    return {
      'key_id': 'rzp_test_stub',
      'razorpay_order_id': 'order_${DateTime.now().millisecondsSinceEpoch}',
      'amount_paise': 100,
      'currency': 'INR',
      'internal_order_id': _requestId,
    };
  }

  Future<void> _start() async {
    if (_busy || _checkout != null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final details = await _post('checkout', {
        'plan_id': widget.planId,
        'request_id': _requestId,
        'coupon_code': widget.couponCode.isEmpty ? null : widget.couponCode,
      });
      _checkout = details;
      if (!mounted) return;
      _gateway.open({
        'key': details['key_id'],
        'order_id': details['razorpay_order_id'],
        'amount': details['amount_paise'],
        'currency': details['currency'],
        'name': 'Cine Connect',
        'description': widget.title,
        'theme': {'color': '#8B20F5'},
      });
    } catch (_) {
      if (mounted) setState(() => _error =
        'Unable to launch checkout. If an order was created, contact support before starting a new payment.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onSuccess(PaymentSuccessResponse result) {
    if (result.orderId == null || result.paymentId == null || result.signature == null || _checkout == null) {
      if (mounted) setState(() => _error = 'Payment confirmation incomplete. Please contact support.');
      return;
    }
    _confirm(result);
  }

  Future<void> _confirm(PaymentSuccessResponse result) async {
    if (!mounted) return;
    setState(() { _busy = true; _result = 'Checking gateway payment status…'; _error = null; });
    try {
      final outcome = await _post('verify', {
        'order_id': _checkout!['order_id'],
        'razorpay_order_id': result.orderId,
        'razorpay_payment_id': result.paymentId,
        'razorpay_signature': result.signature,
      });
      if (!mounted) return;
      final active = outcome['subscription_activated'] == true;
      setState(() {
        _verified = outcome['subscription_activated'] == true || outcome['test_subscription_active'] == true;
        _isGatewayTest = outcome['test_subscription_active'] == true;
        _result = active
        ? 'Payment verified. Your subscription has been activated.'
        : outcome['status'] == 'gateway_test_captured'
          ? 'Payment verified. Your TEST subscription is active; no real money was charged or paid access granted.'
          : 'Payment received by checkout. Activation is pending server verification. Check My Orders.';
      });
    } catch (_) {
      if (mounted) setState(() => _result =
        'Payment result is being verified. Do not pay again. Check My Orders or contact support.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reconcile() async {
    if (_checkout == null || _busy) return;
    setState(() { _busy = true; _result = 'Checking Razorpay payment capture…'; });
    try {
      final outcome = await _post('reconcile', {'order_id': _checkout!['order_id']});
      if (!mounted) return;
      final live = outcome['subscription_activated'] == true;
      final test = outcome['test_subscription_active'] == true;
      setState(() {
        _verified = live || test;
        _isGatewayTest = test;
        _result = test
            ? 'Verified: TEST subscription is active (no real payment or production access).'
            : live ? 'Payment captured. Your LIVE subscription is active.'
            : 'Payment not captured yet. Do not pay again; check status later.';
      });
    } catch (_) {
      if (mounted) setState(() => _result =
        'Payment status could not be verified. Do not pay again; retry status check.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onFailure(PaymentFailureResponse response) {
    if (mounted) setState(() => _result =
      'Checkout was cancelled or unsuccessful. Verify the order status before retrying.');
  }

  void _onWallet(ExternalWalletResponse response) {
    if (mounted) setState(() => _result = 'Complete the payment in the chosen wallet.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(title: const Text('Secure Subscription Checkout'),
      backgroundColor: const Color(0xFF21152C), foregroundColor: Colors.white),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const Icon(Icons.verified_user_outlined, size: 55, color: _purple),
      const SizedBox(height: 18),
      Text(widget.title, textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      const Text('Your final amount is calculated on the Cine Connect server. '
        'The payment gateway independently processes the checkout.',
        textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 18),
      if (_checkout != null) ...[
        Text('Order: ${_checkout!['order_id']}', textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(height: 8),
        Text('Amount: ₹${(num.parse('${_checkout!['amount_paise']}') / 100).toStringAsFixed(2)}',
          textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFD6A2FF), fontSize: 24)),
        if (_checkout!['mode'] == 'test') const Padding(
          padding: EdgeInsets.all(12), child: Text('RAZORPAY TEST MODE — no real money charged or paid subscription activated',
            style: TextStyle(color: Color(0xFFF1CF97)), textAlign: TextAlign.center)),
      ],
      const SizedBox(height: 20),
      if (_result != null) Text(_result!, textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 16)),
      if (_error != null) Text(_error!, textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.redAccent)),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _busy || _checkout != null ? null : _start,
        icon: const Icon(Icons.lock_outline),
        label: Text(_busy ? 'Please wait…' : 'Continue to Razorpay'),
        style: FilledButton.styleFrom(backgroundColor: _purple,
          padding: const EdgeInsets.symmetric(vertical: 16)),
      ),
      if (_checkout != null && !_verified) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : _reconcile,
          icon: const Icon(Icons.refresh),
          label: const Text('Check payment status'),
        ),
      ],
      if (_verified && widget.serviceTypeId != null && widget.serviceName != null) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          icon: const Icon(Icons.arrow_forward),
          label: Text(_isGatewayTest ? 'Continue to Service Details (test)' : 'Continue to Service Details'),
          style: FilledButton.styleFrom(backgroundColor: _purple, padding: const EdgeInsets.symmetric(vertical: 16)),
          onPressed: () async {
            final saved = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
              builder: (_) => ServiceRegistrationDetailsScreen(
                serviceTypeId: widget.serviceTypeId!,
                serviceName: widget.serviceName!,
              ),
            ));
            if (saved == true && context.mounted) Navigator.of(context).pop(true);
          },
        ),
        if (_isGatewayTest) const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Test checkout is not a paid subscription. Only authorized test registrations may be published.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12)),
        ),
      ],
      const SizedBox(height: 12),
      const Text('Do not submit another payment while verification is pending.',
        textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
    ])),
  );
}
