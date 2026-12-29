import 'package:flutter/material.dart';
import 'service_registration_details_screen.dart';

/// UI-only success confirmation for local checkout testing.
/// Never represents a charged payment, verified order or active subscription.
class ServiceTestPaymentSuccessScreen extends StatelessWidget {
  final String serviceTypeId;
  final String serviceName;
  final String paymentMethod;
  final String? couponCode;
  final Map<String, dynamic> quote;

  const ServiceTestPaymentSuccessScreen({
    super.key,
    required this.serviceTypeId,
    required this.serviceName,
    required this.paymentMethod,
    required this.quote,
    this.couponCode,
  });

  String _money(Object? raw) {
    final value = raw is num ? raw.toDouble() : double.tryParse('$raw') ?? 0;
    return '₹${value.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF9B35F5);
    const soft = Color(0xFFC9B7D9);
    return Scaffold(
      backgroundColor: const Color(0xFF0B0910),
      appBar: AppBar(
        title: const Text('Payment Simulation'),
        backgroundColor: const Color(0xFF15101B),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF281438), Color(0xFF17101F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: purple.withOpacity(.75)),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded,
                        size: 76, color: Color(0xFF59DCA0)),
                    const SizedBox(height: 14),
                    const Text('Test Payment Successful!',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    const SizedBox(height: 6),
                    const Text('Cinema connections start here. 🎬',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: soft, fontSize: 14)),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        color: const Color(0xFF381F32),
                        border: Border.all(color: const Color(0xFFBD9470)),
                      ),
                      child: const Row(children: [
                        Icon(Icons.science_outlined, color: Color(0xFFF2C583)),
                        SizedBox(width: 10),
                        Expanded(child: Text(
                          'DEMO ONLY — No money was charged. This is not a receipt, and no subscription has been activated.',
                          style: TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                        )),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    _detail('Service', serviceName),
                    _detail('Payment option (demo)', paymentMethod),
                    _detail('Coupon', (couponCode?.isNotEmpty ?? false) ? couponCode! : 'None'),
                    _detail('Simulated total', _money(quote['final_amount'])),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: () async {
                        final saved = await Navigator.of(context).push<bool>(
                          MaterialPageRoute<bool>(
                            builder: (_) => ServiceRegistrationDetailsScreen(
                              serviceTypeId: serviceTypeId,
                              serviceName: serviceName,
                            ),
                          ),
                        );
                        if (saved == true && context.mounted) {
                          Navigator.of(context).pop(true);
                        }
                      },
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Continue to Service Details'),
                      style: FilledButton.styleFrom(
                        backgroundColor: purple,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: Color(0xFFC9B7D9)))),
      Flexible(child: Text(value,
          textAlign: TextAlign.end,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
    ]),
  );
}
