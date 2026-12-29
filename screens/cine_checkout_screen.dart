import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Phase 3 TEST checkout. Does not charge money or activate a subscription.
class CineCheckoutScreen extends StatefulWidget {
  const CineCheckoutScreen({super.key, required this.planId,
    this.couponCode = '', this.productName = ''});
  final String planId;
  final String couponCode;
  final String productName;

  @override
  State<CineCheckoutScreen> createState() => _CineCheckoutScreenState();
}

class _CineCheckoutScreenState extends State<CineCheckoutScreen> {
  static const purple = Color(0xFFA43AF5);
  final _couponController = TextEditingController();
  String _paymentMethod = 'upi';
  bool _busy = false;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _quote;
  Map<String, dynamic>? _order;
  bool _simulationComplete = false;
  late final String _requestId;

  static String _uuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final h = bytes.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
  }

  @override
  void initState() {
    super.initState();
    _requestId = _uuidV4();
    _couponController.text = widget.couponCode;
    _loadQuote();
  }

  @override
  void dispose() { _couponController.dispose(); super.dispose(); }

  Future<void> _loadQuote() async {
    if (_order != null) return; // Do not change price once the order is created.
    setState(() { _loading = true; _error = null; });
    try {
      final raw = await Supabase.instance.client.rpc('cc_subscription_quote', params: {
        'p_plan_id':widget.planId,
        'p_coupon_code': _couponController.text.trim().isEmpty ? null : _couponController.text.trim(),
      });
      if (mounted) setState(() => _quote = Map<String,dynamic>.from(raw as Map));
    } on PostgrestException catch(e) {
      if (mounted) setState(() => _error = e.message.toLowerCase().contains('coupon')
          ? 'That coupon is not available for this plan. Check the code and try again.'
          : 'We could not load this plan. Try again.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to contact subscription pricing. Try again.');
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _createOrder() async {
    if (_busy || _order != null || _quote == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final raw = await Supabase.instance.client.rpc('cc_checkout_create_test_order', params: {
        'p_plan_id':widget.planId, 'p_request_id':_requestId,
        'p_coupon_code':_couponController.text.trim().isEmpty ? null : _couponController.text.trim(),
      });
      if (mounted) setState(() => _order = Map<String,dynamic>.from(raw as Map));
    } on PostgrestException catch(e) {
      if (mounted) setState(() => _error = e.message.toLowerCase().contains('coupon')
          ? 'This coupon has expired or reached its redemption limit.'
          : 'Unable to create a checkout order. Please try again.');
    } catch (_) { if (mounted) setState(() => _error = 'Connection problem. Please retry.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _simulate() async {
    if (_busy || _order == null || _simulationComplete) return;
    setState(() { _busy = true; _error = null; });
    try {
      final raw = await Supabase.instance.client.rpc('cc_checkout_complete_simulation', params: {
        'p_order_id':_order!['order_id'], 'p_payment_method':_paymentMethod,
      });
      final response = Map<String,dynamic>.from(raw as Map);
      if (response['simulation_complete'] == true && mounted) {
        setState(() => _simulationComplete = true);
      }
    } catch (_) { if (mounted) setState(() => _error = 'Simulation could not be recorded. Please retry.'); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  String _money(Object? value) => '₹${(num.tryParse('$value') ?? 0).toStringAsFixed(2)}';
  Widget _line(String name, String value, {bool strong = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(name,style: TextStyle(color:strong?Colors.white:Colors.white70,
          fontWeight:strong?FontWeight.bold:FontWeight.normal)),
      Text(value,style: TextStyle(color:strong?const Color(0xFFD6A2FF):Colors.white,
          fontWeight:FontWeight.bold)),
    ]));

  @override
  Widget build(BuildContext context) {
    final shown = _order ?? _quote;
    return Scaffold(backgroundColor:const Color(0xFF0D0914),
      appBar:AppBar(backgroundColor:const Color(0xFF17101F),foregroundColor:Colors.white,
        title:const Text('Cine Connect Checkout')),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
        Text(_simulationComplete ? 'Checkout simulation completed' :
            (_order == null ? 'Review your subscription' : 'Choose a test payment method'),
          style:const TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),
        Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(
          color:const Color(0xFF34253E),borderRadius:BorderRadius.circular(12)),
          child:const Text('SANDBOX • No money is collected. This does not activate a paid subscription.',
            style:TextStyle(color:Color(0xFFF2D2A3)))),
        const SizedBox(height:20),
        if (_loading) const Center(child:CircularProgressIndicator())
        else if (shown != null) ...[
          Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(
            color:const Color(0xFF21162D),borderRadius:BorderRadius.circular(16),
            border:Border.all(color:const Color(0xFF72408E))),child:Column(children:[
              Align(alignment:Alignment.centerLeft,child:Text(
                '${_quote?['product_name'] ?? widget.productName}',
                style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.bold))),
              const Divider(color:Color(0xFF513367)),
              _line('Plan price',_money(shown['subtotal_amount'])),
              _line('Coupon savings','−${_money(shown['discount_amount'])}'),
              _line('Estimated tax (demo only)',_money(shown['tax_amount'] ?? 0)),
              const Divider(color:Color(0xFF513367)),
              _line('Demo order total',_money(_order?['total_amount'] ??
                _quote?['total_before_tax']),strong:true),
            ])),
          const SizedBox(height:18),
          if (_order == null) ...[
            TextField(controller:_couponController,style:const TextStyle(color:Colors.white),
              decoration:InputDecoration(labelText:'Coupon (optional)',
                labelStyle:const TextStyle(color:Colors.white70),
                border:OutlineInputBorder(borderRadius:BorderRadius.circular(12)),
                suffixIcon:IconButton(onPressed:_loadQuote,
                  icon:const Icon(Icons.refresh,color:purple)))),
            const SizedBox(height:14),
            FilledButton.icon(onPressed:_busy?null:_createOrder,
              icon:const Icon(Icons.receipt_long),
              label:Text(_busy?'Creating order…':'Create Test Order'),
              style:FilledButton.styleFrom(backgroundColor:purple)),
          ] else if (!_simulationComplete) ...[
            const Text('Select a simulated payment method',
              style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
            ...[('upi','UPI'),('card','Debit / Credit Card'),
              ('netbanking','Net Banking'),('wallet','Wallet')].map((method)=>
              RadioListTile<String>(value:method.$1,groupValue:_paymentMethod,
                title:Text(method.$2,style:const TextStyle(color:Colors.white)),
                activeColor:purple,onChanged:(v)=>setState(()=>_paymentMethod=v!))),
            FilledButton.icon(onPressed:_busy?null:_simulate,
              icon:const Icon(Icons.check_circle_outline),
              label:Text(_busy?'Recording…':'Simulate Checkout'),
              style:FilledButton.styleFrom(backgroundColor:purple)),
          ] else ...[
            const Icon(Icons.check_circle,color:Colors.greenAccent,size:64),
            const Text('Simulation recorded successfully',
              textAlign:TextAlign.center,style:TextStyle(color:Colors.white,fontSize:18)),
            const SizedBox(height:8),
            Text('Test order: ${_order!['order_id']}',
              style:const TextStyle(color:Colors.white70,fontSize:11)),
            const SizedBox(height:8),
            const Text('Status: Unpaid • No subscription entitlement created',
              textAlign:TextAlign.center,style:TextStyle(color:Color(0xFFF0C891))),
            const SizedBox(height:10),
            FilledButton(onPressed:()=>Navigator.of(context).pop(),
              style:FilledButton.styleFrom(backgroundColor:purple),
              child:const Text('Back to Plans')),
          ],
        ],
        if (_error != null) Padding(padding:const EdgeInsets.only(top:16),
          child:Text(_error!,style:const TextStyle(color:Colors.redAccent))),
      ])),
    );
  }
}
