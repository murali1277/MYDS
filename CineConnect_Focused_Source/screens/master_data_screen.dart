import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import '../theme/runtime_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Admin-only maintenance screen for the existing public.crafts and public.movies
/// tables. Authorization is enforced by Supabase RLS as well as this UI check.
class MasterDataScreen extends StatefulWidget {
  const MasterDataScreen({super.key});

  @override
  State<MasterDataScreen> createState() => _MasterDataScreenState();
}

class _MasterDataScreenState extends State<MasterDataScreen>
    with SingleTickerProviderStateMixin {
  static const _gold = Color(0xFFD6AE63);
  late final TabController _tabs;
  bool _checkingRole = true;
  bool _isAdmin = false;
  String? _accessError;

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _checkAdmin();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _checkAdmin() async {
    try {
      final user = _db.auth.currentUser;
      if (user == null) {
        setState(() {
          _isAdmin = false;
          _checkingRole = false;
          _accessError = 'Please sign in with your administrator account.';
        });
        return;
      }
      final row = await _db
          .from('app_user_profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _isAdmin = row?['role'] == 'admin';
        _checkingRole = false;
        _accessError = _isAdmin
            ? null
            : 'Your account does not have administrator access.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkingRole = false;
        _isAdmin = false;
        _accessError = 'Could not verify administrator access: $e';
      });
    }
  }

  void _message(String message) {
    if (!mounted) return;
    final type = message.startsWith('Could not')
        ? CineConnectMessageType.error
        : message.endsWith('saved.')
            ? CineConnectMessageType.success
            : CineConnectMessageType.information;
    CineConnectMessageBox.show(context, message: message, type: type);
  }

  Future<void> _editCraft([Map<String, dynamic>? row]) async {
    final formKey = GlobalKey<FormState>();
    final key = TextEditingController(text: '${row?['craft_key'] ?? ''}');
    final name = TextEditingController(text: '${row?['craft_name'] ?? ''}');
    final iconKey = TextEditingController(text: '${row?['icon_key'] ?? ''}');
    final mediaKey = TextEditingController(text: '${row?['media_storage_key'] ?? ''}');
    final allSort = TextEditingController(text: '${row?['all_crafts_sort_no'] ?? 0}');
    final homeSort = TextEditingController(text: '${row?['home_sort_no'] ?? 0}');
    String iconType = '${row?['icon_type'] ?? 'material'}';
    bool active = row?['is_active'] != false;
    bool homeVisible = row?['is_home_visible'] == true;
    final editing = row != null;

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(editing ? 'Edit craft' : 'Add craft'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextFormField(
                    controller: key,
                    enabled: !editing,
                    decoration: const InputDecoration(labelText: 'Craft key (unique, lowercase)'),
                    validator: (v) => (v == null || !RegExp(r'^[a-z0-9_]+$').hasMatch(v.trim()))
                        ? 'Use lowercase letters, numbers, and underscores.' : null,
                  ),
                  TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Craft name'), validator: (v) => v == null || v.trim().isEmpty ? 'Name is required.' : null),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: iconType,
                    dropdownColor:RuntimeTheme.dropdownSurface(context),
                    style:RuntimeTheme.dropdownText(context),
                    iconEnabledColor:RuntimeTheme.dropdownArrow(context),
                    decoration: const InputDecoration(labelText: 'Icon type'),
                    items: const [DropdownMenuItem(value: 'material', child: Text('Material icon')), DropdownMenuItem(value: 'image', child: Text('Image from media server'))],
                    onChanged: (v) => setDialogState(() => iconType = v ?? 'material'),
                  ),
                  if (iconType == 'material')
                    TextFormField(controller: iconKey, decoration: const InputDecoration(labelText: 'Material icon key (e.g. movie_creation_outlined)'), validator: (v) => iconType == 'material' && (v == null || v.trim().isEmpty) ? 'Icon key is required.' : null),
                  if (iconType == 'image')
                    TextFormField(controller: mediaKey, decoration: const InputDecoration(labelText: 'Image media storage key'), validator: (v) => iconType == 'image' && (v == null || v.trim().isEmpty) ? 'Media storage key is required.' : null),
                  TextFormField(controller: allSort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'All Crafts order'), validator: _integerValidator),
                  TextFormField(controller: homeSort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Home order'), validator: (v) => homeVisible ? _integerValidator(v) : null),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show on Home'), value: homeVisible, onChanged: (v) => setDialogState(() => homeVisible = v)),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: active, onChanged: (v) => setDialogState(() => active = v)),
                ]),
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('Save'))],
        ),
      ),
    );

    if (save == true) {
      try {
        final values = <String, dynamic>{
          'craft_name': name.text.trim(),
          'icon_type': iconType,
          'icon_key': iconType == 'material' ? iconKey.text.trim() : null,
          'media_storage_key': iconType == 'image' ? mediaKey.text.trim() : null,
          'all_crafts_sort_no': int.parse(allSort.text.trim()),
          'home_sort_no': homeVisible ? int.parse(homeSort.text.trim()) : null,
          'is_home_visible': homeVisible,
          'is_active': active,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };
        if (editing) {
          await _db.from('crafts').update(values).eq('craft_key', key.text.trim());
        } else {
          await _db.from('crafts').insert({'craft_key': key.text.trim(), ...values});
        }
        _message('Craft saved.');
        if (mounted) setState(() {});
      } catch (e) {
        _message('Could not save craft. Please check the details and try again.');
      }
    }
    key.dispose(); name.dispose(); iconKey.dispose(); mediaKey.dispose(); allSort.dispose(); homeSort.dispose();
  }

  String? _integerValidator(String? value) {
    if (value == null || int.tryParse(value.trim()) == null) return 'Enter a whole number.';
    return null;
  }

  Future<void> _editMovie([Map<String, dynamic>? row]) async {
    final formKey = GlobalKey<FormState>();
    final title = TextEditingController(text: '${row?['title'] ?? ''}');
    final slug = TextEditingController(text: '${row?['slug'] ?? ''}');
    final thumb = TextEditingController(text: '${row?['thumbnail_storage_key'] ?? ''}');
    final hls = TextEditingController(text: '${row?['hls_storage_key'] ?? ''}');
    final sort = TextEditingController(text: '${row?['sort_order'] ?? 0}');
    bool published = row?['is_published'] != false;
    final editing = row != null;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(editing ? 'Edit movie' : 'Add movie'),
          content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(
            key: formKey,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Title'), validator: (v) => v == null || v.trim().isEmpty ? 'Title is required.' : null),
              TextFormField(controller: slug, decoration: const InputDecoration(labelText: 'Unique slug (e.g. my-film)'), validator: (v) => v == null || !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(v.trim()) ? 'Use lowercase letters, numbers, and hyphens.' : null),
              TextFormField(controller: thumb, decoration: const InputDecoration(labelText: 'Thumbnail media storage key'), validator: (v) => v == null || v.trim().isEmpty ? 'Thumbnail key is required.' : null),
              TextFormField(controller: hls, decoration: const InputDecoration(labelText: 'HLS media storage key'), validator: (v) => v == null || v.trim().isEmpty ? 'HLS key is required.' : null),
              TextFormField(controller: sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Display order'), validator: _integerValidator),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Published'), value: published, onChanged: (v) => setDialogState(() => published = v)),
              const Align(alignment: Alignment.centerLeft, child: Text('This form saves existing movie metadata only. It does not upload files or generate HLS streams.', style: TextStyle(fontSize: 12, color: Colors.grey))),
            ]),
          ))),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')), FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('Save'))],
        ),
      ),
    );
    if (save == true) {
      try {
        final values = <String, dynamic>{'title': title.text.trim(), 'slug': slug.text.trim(), 'thumbnail_storage_key': thumb.text.trim(), 'hls_storage_key': hls.text.trim(), 'sort_order': int.parse(sort.text.trim()), 'is_published': published};
        if (editing) {
          await _db.from('movies').update(values).eq('id', row['id']);
        } else {
          await _db.from('movies').insert(values);
        }
        _message('Movie saved.');
        if (mounted) setState(() {});
      } catch (e) {
        _message('Could not save movie. Please check the details and try again.');
      }
    }
    title.dispose(); slug.dispose(); thumb.dispose(); hls.dispose(); sort.dispose();
  }

  Future<void> _toggleCraft(Map<String, dynamic> row) async {
    try {
      await _db.from('crafts').update({'is_active': row['is_active'] != true, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('craft_key', row['craft_key']);
      if (mounted) setState(() {});
    } catch (e) { _message('Could not update craft. Please try again.'); }
  }

  Future<void> _toggleMovie(Map<String, dynamic> row) async {
    try {
      await _db.from('movies').update({'is_published': row['is_published'] != true}).eq('id', row['id']);
      if (mounted) setState(() {});
    } catch (e) { _message('Could not update movie. Please try again.'); }
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingRole) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!_isAdmin) return Scaffold(appBar: AppBar(title: const Text('Master Data Configuration')), body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_accessError ?? 'Access denied.', textAlign: TextAlign.center))));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Data Configuration'),
        bottom: TabBar(controller: _tabs, tabs: const [Tab(icon: Icon(Icons.theater_comedy_outlined), text: 'Crafts'), Tab(icon: Icon(Icons.movie_outlined), text: 'Movies')]),
      ),
      body: TabBarView(controller: _tabs, children: [
        _masterList(table: 'crafts', orderBy: 'all_crafts_sort_no', columns: 'craft_key,craft_name,icon_type,icon_key,media_storage_key,all_crafts_sort_no,home_sort_no,is_home_visible,is_active,updated_at', titleField: 'craft_name', onAdd: () => _editCraft(), onEdit: _editCraft, onToggle: _toggleCraft),
        _masterList(table: 'movies', orderBy: 'sort_order', columns: 'id,title,slug,thumbnail_storage_key,hls_storage_key,sort_order,is_published,created_at', titleField: 'title', onAdd: () => _editMovie(), onEdit: _editMovie, onToggle: _toggleMovie),
      ]),
    );
  }

  Widget _masterList({required String table, required String orderBy, required String columns, required String titleField, required Future<void> Function() onAdd, required Future<void> Function(Map<String, dynamic>) onEdit, required Future<void> Function(Map<String, dynamic>) onToggle}) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _db.from(table).select(columns).order(orderBy, ascending: true).limit(500).then((data) => List<Map<String, dynamic>>.from(data)),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Could not load $table. Check the admin RLS policies.\n${snapshot.error}', textAlign: TextAlign.center)));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final rows = snapshot.data!;
        return Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Row(children: [Expanded(child: Text('${rows.length} records', style: const TextStyle(color: Colors.white70))), IconButton(tooltip: 'Refresh', onPressed: () => setState(() {}), icon: const Icon(Icons.refresh)), FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('Add'))])),
          Expanded(child: rows.isEmpty ? Center(child: Text('No $table records found.')) : ListView.separated(padding: const EdgeInsets.all(12), itemCount: rows.length, separatorBuilder: (_, __) => const SizedBox(height: 8), itemBuilder: (context, index) {
            final row = rows[index];
            final enabled = table == 'crafts' ? row['is_active'] == true : row['is_published'] == true;
            final subtitle = table == 'crafts'
                ? 'Key: ${row['craft_key']} • All Crafts: ${row['all_crafts_sort_no']} • Home: ${row['is_home_visible'] == true ? row['home_sort_no'] : 'Hidden'}'
                : 'Slug: ${row['slug']} • Order: ${row['sort_order']} • ${row['thumbnail_storage_key']}';
            return Card(color: const Color(0xFF17191E), child: ListTile(
              leading: Icon(table == 'crafts' ? Icons.theater_comedy_outlined : Icons.movie_outlined, color: _gold),
              title: Text('${row[titleField] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('$subtitle\n${enabled ? (table == 'crafts' ? 'Active' : 'Published') : (table == 'crafts' ? 'Inactive' : 'Unpublished')}', maxLines: 3, overflow: TextOverflow.ellipsis),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(onSelected: (action) { if (action == 'edit') onEdit(row); if (action == 'toggle') onToggle(row); }, itemBuilder: (_) => [const PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'toggle', child: Text(enabled ? (table == 'crafts' ? 'Deactivate' : 'Unpublish') : (table == 'crafts' ? 'Activate' : 'Publish')))]),
            ));
          })),
        ]);
      },
    );
  }
}
