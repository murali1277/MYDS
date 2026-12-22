import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Read-only checkout/order ledger for the signed-in Cine Connect member.
class CineCheckoutHistoryScreen extends StatefulWidget {
  const CineCheckoutHistoryScreen({super.key});
  @override
  State<CineCheckoutHistoryScreen> createState() => _CineCheckoutHistoryScreenState();
}

class _CineCheckoutHistoryScreenState extends State<CineCheckoutHistoryScreen> {
  bool _loading=true;
  String? _error;
  List<Map<String,dynamic>> _orders=[];
  @override
  void initState(){super.initState();_load();}
  Future<void> _load() async {
    setState(() {_loading=true;_error=null;});
    try {
      final raw=await Supabase.instance.client.rpc('cc_my_checkout_orders');
      if(mounted)setState(()=>_orders=(raw as List)
        .map((x)=>Map<String,dynamic>.from(x as Map)).toList());
    } catch (_){if(mounted)setState(()=>_error='Unable to load orders. Please try again.');}
    finally {if(mounted)setState(()=>_loading=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:const Color(0xFF0D0914),
    appBar:AppBar(title:const Text('My Orders'),backgroundColor:const Color(0xFF17101F),
      foregroundColor:Colors.white,actions:[IconButton(icon:const Icon(Icons.refresh),onPressed:_load)]),
    body:_loading?const Center(child:CircularProgressIndicator()):
      _error!=null?Center(child:Text(_error!,style:const TextStyle(color:Colors.white))):
      _orders.isEmpty?const Center(child:Text('No checkout orders yet.',style:TextStyle(color:Colors.white70))):
      ListView.builder(padding:const EdgeInsets.all(14),itemCount:_orders.length,
        itemBuilder:(context,i){final o=_orders[i];
          final amount=num.tryParse('${o['total_amount']}') ?? 0;
          final test=o['is_test']==true;
          return Card(color:const Color(0xFF21162D),margin:const EdgeInsets.only(bottom:10),
            shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),
              side:const BorderSide(color:Color(0xFF65347D))),
            child:Padding(padding:const EdgeInsets.all(14),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('${o['product_name']}',style:const TextStyle(color:Colors.white,
                  fontWeight:FontWeight.bold,fontSize:16)),
                const SizedBox(height:4),
                Text('${o['plan_name']} • ₹${amount.toStringAsFixed(2)}',
                  style:const TextStyle(color:Color(0xFFD3A0FF))),
                const SizedBox(height:8),
                Text(test?(o['simulation_complete']==true
                  ? 'Simulation completed — unpaid, no subscription'
                  : 'Test order pending — unpaid'):
                  'Payment status: ${o['status']}',
                  style:const TextStyle(color:Colors.white70,fontSize:12)),
                const SizedBox(height:5),
                Text('Order: ${o['order_id']}',
                  style:const TextStyle(color:Colors.white54,fontSize:10)),
              ])));
        }),
  );
}
