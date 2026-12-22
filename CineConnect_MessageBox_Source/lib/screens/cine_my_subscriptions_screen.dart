import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Customer's verified subscription history from the central ledger.
/// Simulated payment screens do not insert rows into this ledger.
class CineMySubscriptionsScreen extends StatefulWidget {
  const CineMySubscriptionsScreen({super.key});

  @override
  State<CineMySubscriptionsScreen> createState() =>
      _CineMySubscriptionsScreenState();
}

class _CineMySubscriptionsScreenState extends State<CineMySubscriptionsScreen> {
  static const _bg = Color(0xFF0C0914);
  static const _panel = Color(0xFF21162D);
  static const _purple = Color(0xFFB975FF);
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    setState(() { _loading = true; _error = null; });
    try {
      final raw = await Supabase.instance.client.rpc('cc_my_subscriptions');
      if (!mounted) return;
      setState(() {
        _rows = raw is List ? List<Map<String, dynamic>>.from(
          raw.map((e) => Map<String, dynamic>.from(e as Map))) : [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'Unable to load subscriptions. Check your connection and sign-in.';
      });
    }
  }

  String _date(dynamic raw) {
    final parsed = DateTime.tryParse('${raw ?? ''}');
    if (parsed == null) return 'Not scheduled';
    final date = parsed.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      title: const Text('My Subscriptions'),
      backgroundColor: const Color(0xFF17101F),
      foregroundColor: Colors.white,
      actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))],
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator(color: _purple))
      : RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Your Cine Connect Memberships', style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21)),
              const SizedBox(height: 8),
              const Text('Manage your independent craft, service and premium plans.',
                style: TextStyle(color: Color(0xFFC5B2D4))),
              const SizedBox(height: 20),
              if (_error != null) Text(_error!,
                style: const TextStyle(color: Colors.redAccent)),
              if (_rows.isEmpty && _error == null)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _panel, borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF59316F)),
                  ),
                  child: const Column(children: [
                    Icon(Icons.workspace_premium_outlined, color: _purple, size: 48),
                    SizedBox(height: 10),
                    Text('No verified subscriptions yet', style: TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                    SizedBox(height: 6),
                    Text('Your active plans and renewal dates will appear here after verified checkout.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFC5B2D4))),
                  ]),
                ),
              for (final row in _rows)
                Card(
                  color: _panel,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: const BorderSide(color: Color(0xFF59316F))),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.movie_filter_outlined, color: _purple),
                          const SizedBox(width: 8),
                          Expanded(child: Text('${row['product_name'] ?? 'Subscription'}',
                            style: const TextStyle(color: Colors.white,
                              fontWeight: FontWeight.bold, fontSize: 16))),
                        ]),
                        const SizedBox(height: 7),
                        Text('${row['plan_name'] ?? ''} · ${row['billing_interval'] ?? ''}',
                          style: const TextStyle(color: Color(0xFFD0BADC))),
                        const SizedBox(height: 8),
                        Text('Status: ${row['status'] ?? 'Unknown'}${row['is_test'] == true ? ' (TEST)' : ''}',
                          style: const TextStyle(color: _purple, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('Paid-through: ${_date(row['current_period_end'])}',
                          style: const TextStyle(color: Colors.white70)),
                        Text('Next renewal: ${_date(row['next_renewal_at'])}',
                          style: const TextStyle(color: Colors.white70)),
                        Text('Auto-renewal: ${row['auto_renew'] == true ? 'Enabled' : 'Off'}',
                          style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
  );
}
