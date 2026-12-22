import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsScreen extends StatefulWidget {
  final ValueChanged<String>? onOpenFeature;

  const NotificationsScreen({super.key, this.onOpenFeature});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationCategory {
  final String label;
  final String destination;
  final IconData icon;
  final Color color;
  final bool Function(Map<String, dynamic>) matches;

  const _NotificationCategory({
    required this.label,
    required this.destination,
    required this.icon,
    required this.color,
    required this.matches,
  });
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _purple = Color(0xFF8B20F5);
  static const _panel = Color(0xFF15121E);
  static const _border = Color(0xFF2B223B);
  static const _lavender = Color(0xFFC9A5E8);

  final SupabaseClient _db = Supabase.instance.client;
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  bool _clearing = false;
  String? _loadError;
  StreamSubscription<List<Map<String, dynamic>>>? _notificationSubscription;
  late final List<_NotificationCategory> _categories;

  @override
  void initState() {
    super.initState();
    _categories = [
      _NotificationCategory(
        label: 'Messages', destination: 'Messages',
        icon: Icons.chat_bubble_outline, color: _purple,
        matches: (n) => _type(n) == 'message' || _type(n) == 'messages',
      ),
      _NotificationCategory(
        label: 'Announcements', destination: 'Announcements',
        icon: Icons.campaign_outlined, color: const Color(0xFF29B6F6),
        matches: (n) => _type(n) == 'announcement' || _type(n) == 'announcements',
      ),
      _NotificationCategory(
        label: 'Reminders', destination: 'Reminders',
        icon: Icons.alarm_outlined, color: const Color(0xFFD6AE63),
        matches: (n) => _type(n) == 'reminder' || _type(n) == 'reminders',
      ),
      _NotificationCategory(
        label: 'New Followers', destination: 'Followers',
        icon: Icons.person_add_alt_1_outlined, color: const Color(0xFF3FBF6B),
        matches: (n) => const {'follow', 'follower', 'followers', 'new_follower'}
            .contains(_type(n)),
      ),
      _NotificationCategory(
        label: 'Collaboration Calls', destination: 'Collaboration Calls',
        icon: Icons.groups_outlined, color: const Color(0xFFC9A5E8),
        matches: (n) => _matchesOpportunity(n, const ['collaboration']),
      ),
      _NotificationCategory(
        label: 'Casting Calls', destination: 'Casting Calls',
        icon: Icons.movie_creation_outlined, color: const Color(0xFFFF8A65),
        matches: (n) => _matchesOpportunity(n, const ['casting']),
      ),
      _NotificationCategory(
        label: 'Production House Calls', destination: 'Production House Calls',
        icon: Icons.business_outlined, color: const Color(0xFF80CBC4),
        matches: (n) => _matchesOpportunity(n, const ['production house', 'production_house']),
      ),
      _NotificationCategory(
        label: 'Work Opportunities', destination: 'Work Opportunities',
        icon: Icons.work_outline, color: const Color(0xFFD6AE63),
        matches: (n) => _type(n) == 'opportunity' && !_matchesOpportunity(n, const [
          'collaboration', 'casting', 'production house', 'production_house',
        ]),
      ),
      _NotificationCategory(
        label: 'Other Notifications', destination: 'Notifications',
        icon: Icons.notifications_none, color: _lavender,
        matches: (n) => !_knownCategoryMatch(n),
      ),
    ];

    final uid = _db.auth.currentUser?.id;
    if (uid != null) {
      _notificationSubscription = _db
          .from('cc_collaboration_notifications')
          .stream(primaryKey: ['id'])
          .eq('recipient_id', uid)
          .order('created_at', ascending: false)
          .listen((rows) {
        if (mounted && uid == _db.auth.currentUser?.id) {
          setState(() => _notifications = rows);
        }
      }, onError: (_) {
        if (mounted) setState(() => _loadError = 'Live notification updates are unavailable. Tap refresh to retry.');
      });
    }
    _load();
  }

  static String _type(Map<String, dynamic> item) =>
      (item['notification_type'] ?? '').toString().trim().toLowerCase();

  static String _searchableText(Map<String, dynamic> item) =>
      '${item['title'] ?? ''} ${item['body'] ?? ''}'.toLowerCase();

  static bool _matchesOpportunity(Map<String, dynamic> item, List<String> terms) {
    if (_type(item) != 'opportunity') return false;
    final text = _searchableText(item);
    return terms.any(text.contains);
  }

  bool _knownCategoryMatch(Map<String, dynamic> item) {
    for (final category in _categories.take(8)) {
      if (category.matches(item)) return true;
    }
    return false;
  }

  int _unreadCount(_NotificationCategory category) => _notifications
      .where((item) => item['is_read'] != true && category.matches(item))
      .length;

  int get _readCount => _notifications.where((item) => item['is_read'] == true).length;
  int get _unreadCountTotal => _notifications.where((item) => item['is_read'] != true).length;

  List<_NotificationCategory> get _visibleCategories {
    final visible = _categories.take(7).toList();
    for (final category in _categories.skip(7)) {
      if (_notifications.any(category.matches)) visible.add(category);
    }
    return visible;
  }

  Future<void> _load() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) setState(() { _notifications = []; _loading = false; });
      return;
    }
    if (mounted) setState(() { _loading = true; _loadError = null; });
    try {
      final rows = await _db
          .from('cc_collaboration_notifications')
          .select('id,notification_type,title,body,is_read,created_at,opportunity_id')
          .eq('recipient_id', uid)
          .order('created_at', ascending: false);
      if (mounted && uid == _db.auth.currentUser?.id) {
        setState(() => _notifications = List<Map<String, dynamic>>.from(rows));
      }
    } catch (_) {
      if (mounted) setState(() => _loadError = 'Unable to load notification counts. Tap refresh to retry.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clearReadNotifications() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null || _loading || _clearing || _readCount == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Clear all read notifications?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This permanently deletes notifications you have already read. Unread notifications and chat messages will be kept.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Clear read')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _clearing = true);
    try {
      final deleted = await _db
          .from('cc_collaboration_notifications')
          .delete()
          .eq('recipient_id', uid)
          .eq('is_read', true)
          .select('id');
      await _load();
      if (mounted) {
        CineConnectMessageBox.show(context, message: '${(deleted as List).length} read notification(s) cleared. Unread notifications were kept.', type: CineConnectMessageType.success);
      }
    } catch (_) {
      if (mounted) {
        await _load();
        CineConnectMessageBox.show(context, message: 'Unable to clear read notifications. Please retry.', type: CineConnectMessageType.error);
      }
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  void _openCategory(_NotificationCategory category) {
    // Category selection is navigation only. It does not mark every item in
    // that category as read; destination screens own item-level read behaviour.
    final callback = widget.onOpenFeature;
    if (callback != null) {
      callback(category.destination);
    } else {
      CineConnectMessageBox.show(context, message: 'Unable to open ${category.destination} from here.', type: CineConnectMessageType.warning);
    }
  }

  @override
  void dispose() {
    _notificationSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09080E),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Notifications', style: TextStyle(
                      color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold,
                    )),
                  ),
                  TextButton(
                    onPressed: _loading || _clearing || _readCount == 0 ? null : _clearReadNotifications,
                    child: const Text('Clear All Read', style: TextStyle(
                      color: _lavender, fontSize: 13, fontWeight: FontWeight.bold,
                    )),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _summaryPill('Unread', _unreadCountTotal, _purple),
                  const SizedBox(width: 8),
                  _summaryPill('Read', _readCount, Colors.white38),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Refresh notification counts',
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: _purple))
                    : _loadError != null
                        ? Center(child: TextButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh),
                            label: Text(_loadError!, textAlign: TextAlign.center),
                          ))
                        : ListView.separated(
                            itemCount: _visibleCategories.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) => _categoryTile(_visibleCategories[index]),
                          ),
              ),
              if (_clearing)
                const LinearProgressIndicator(minHeight: 2, color: _purple, backgroundColor: _panel),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryPill(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Text('$label ($count)', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  Widget _categoryTile(_NotificationCategory category) {
    final count = _unreadCount(category);
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: () => _openCategory(category),
        borderRadius: BorderRadius.circular(15),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(color: category.color.withOpacity(0.14), shape: BoxShape.circle),
                child: Icon(category.icon, color: category.color, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(category.label, style: const TextStyle(
                  color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600,
                )),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 34),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: count > 0 ? _purple.withOpacity(0.22) : const Color(0xFF211C2B),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: count > 0 ? _purple.withOpacity(0.65) : _border),
                ),
                child: Text('$count', textAlign: TextAlign.center, style: TextStyle(
                  color: count > 0 ? _lavender : Colors.white54,
                  fontSize: 13, fontWeight: FontWeight.bold,
                )),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.chevron_right, color: Colors.white54, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
