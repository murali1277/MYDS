import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../widgets/cine_connect_app_header.dart';
import '../theme/runtime_theme.dart';
import 'professional_profile_details_screen.dart';

final _db = Supabase.instance.client;
const _purple = Color(0xFF8B20F5);
const _panel = Color(0xFF15121E);
const _border = Color(0xFF332940);
typedef _Row = Map<String, dynamic>;
List<_Row> _rows(dynamic value) =>
    (value as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
String _s(dynamic value) => value?.toString() ?? '';
Future<int> ccUnreadCollaborationCount() async {
  final v = await _db.rpc('cc_unread_collaboration_count');
  return (v as num).toInt();
}

String get _uid => _db.auth.currentUser?.id ?? '';
String _status(dynamic v) {
  final words = _s(v).replaceAll('_', ' ').trim().split(RegExp(r'\s+'));
  if (words.isEmpty || (words.length == 1 && words.first.isEmpty)) return '';
  return words
      .map((word) => word.isEmpty
          ? word
          : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}')
      .join(' ');
}
void _notice(BuildContext context, String text) =>
    CineConnectMessageBox.show(context, message: text);
void _error(BuildContext context, Object e) {
  debugPrint('CC collaboration: $e');
  CineConnectMessageBox.show(context,
      message: 'Unable to complete the request. Please retry.',
      type: CineConnectMessageType.error);
}

Widget _panelBox(Widget child, {bool highlight = false}) => Builder(
    builder: (context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: RuntimeTheme.paint(context, _panel, 'surface'),
            borderRadius:
                BorderRadius.circular(RuntimeTheme.radius(context, 16)),
            border: Border.all(
                color: highlight
                    ? _purple.withOpacity(0.72)
                    : RuntimeTheme.paint(context, _border, 'border'),
                width: highlight ? 1.4 : 1)),
        child: Material(type: MaterialType.transparency, child: child)));
Widget _heading(String title, String subtitle) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Text(subtitle, style: const TextStyle(color: Colors.white70)),
      const SizedBox(height: 18)
    ]);
Widget _warning() => _panelBox(
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.gpp_maybe_outlined, color: Colors.amber),
        SizedBox(width: 8),
        Expanded(
            child: Text('Zero tolerance for misconduct',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.amber)))
      ]),
      SizedBox(height: 8),
      Text(
          'Misuse, fraud, harassment, exploitation or unlawful conduct may result in a permanent lifetime ban from Cine Connect and legal action where applicable.')
    ]));

class _Master {
  final List<_Row> crafts, options;
  final _Row? terms;
  _Master(this.crafts, this.options, this.terms);
  static Future<_Master> load() async {
    final a = await Future.wait<dynamic>([
      _db
          .from('crafts')
          .select('craft_key,craft_name,is_active')
          .order('craft_name'),
      _db
          .from('actor_profile_master_options')
          .select('id,group_key,option_label,is_active')
          .inFilter('group_key', ['project_types', 'compensation']).order(
              'option_label'),
      _db
          .from('opportunity_terms_versions')
          .select('id,version,terms_content,effective_at')
          .eq('is_active', true)
          .lte('effective_at', DateTime.now().toUtc().toIso8601String())
          .maybeSingle(),
    ]);
    final termsRow = a[2] != null
        ? Map<String, dynamic>.from(a[2] as Map)
        : <String, dynamic>{
            'id': 'c0000000-0000-0000-0000-000000000001',
            'version': 'v1.0',
            'terms_content':
                'Cine Connect Collaboration Terms & Conditions:\n\n1. All collaboration calls posted must represent genuine professional projects.\n2. Project owners must clearly define compensation, credits, ownership, and usage rights before production begins.\n3. Misconduct, exploitation, fraud, or harassment will result in immediate account termination.'
          };
    return _Master(
      (_rows(a[0])
        ..sort((a, b) => _s(a['craft_name'])
            .toLowerCase()
            .compareTo(_s(b['craft_name']).toLowerCase()))),
      (_rows(a[1])
        ..sort((a, b) => _s(a['option_label'])
            .toLowerCase()
            .compareTo(_s(b['option_label']).toLowerCase()))),
      termsRow,
    );
  }

  List<_Row> get activeCrafts =>
      crafts.where((r) => r['is_active'] == true).toList();
  List<_Row> group(String group) => options
      .where((r) => r['group_key'] == group && r['is_active'] == true)
      .toList();
  String craft(dynamic key) => _s(
      crafts.where((r) => r['craft_key'] == key).firstOrNull?['craft_name'] ??
          key);
  String option(dynamic id) =>
      _s(options.where((r) => r['id'] == id).firstOrNull?['option_label'] ??
          'Unavailable');
}

Widget _terms(_Master m) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: Text(m.terms == null
        ? 'Terms not yet available'
        : 'Read Collaboration Terms & Conditions'),
    children: [SelectableText(_s(m.terms?['terms_content']))]);

class CcCollaborationForm extends StatefulWidget {
  final Map<String, dynamic>? editing;
  final bool restoreDraft;
  const CcCollaborationForm(
      {super.key, this.editing, this.restoreDraft = false});
  @override
  State<CcCollaborationForm> createState() => _CcCollaborationFormState();
}

class _CcCollaborationFormState extends State<CcCollaborationForm> {
  final _title = TextEditingController(),
      _city = TextEditingController(),
      _brief = TextEditingController();
  late Future<_Master> _future;
  String? _lead;
  int? _project, _comp;
  final Set<String> _crafts = {};
  bool _accepted = false, _review = false, _busy = false, _expanded = false;
  String _request = const Uuid().v4();
  int _formRevision = 0;
  @override
  void initState() {
    super.initState();
    _future = _loadForm();
    final r = widget.editing;
    if (r != null) {
      _title.text = _s(r['opportunity_name']);
      _city.text = _s(r['preferred_location']);
      _brief.text = _s(r['brief_desc']);
      _lead = _s(r['lead_craft_key']);
      _project = r['project_type_id'] as int?;
      _comp = r['compensation_id'] as int?;
      _crafts.addAll(
          _rows(r['opportunity_crafts']).map((c) => _s(c['craft_key'])));
    }
  }

  Future<_Master> _loadForm() async {
    final m = await _Master.load();
    if (mounted && widget.restoreDraft) {
      await _restoreDraft(m, silent: true);
    }
    if (!m.activeCrafts.any((c) => c['craft_key'] == _lead)) _lead = null;
    if (!m.group('project_types').any((c) => c['id'] == _project))
      _project = null;
    if (!m.group('compensation').any((c) => c['id'] == _comp)) _comp = null;
    _crafts.removeWhere((k) => !m.activeCrafts.any((c) => c['craft_key'] == k));
    return m;
  }

  Future<void> _saveDraft() async {
    if (_busy || widget.editing != null || _uid.isEmpty) return;
    final uid = _uid;
    setState(() => _busy = true);
    try {
      await _db.from('cc_collaboration_drafts').upsert({
        'user_id': uid,
        'request_id': _request,
        'payload': {
          'title': _title.text,
          'city': _city.text,
          'brief': _brief.text,
          'lead': _lead,
          'project': _project,
          'comp': _comp,
          'crafts': _crafts.toList()
        },
        'updated_at': DateTime.now().toUtc().toIso8601String()
      });
      if (mounted && uid == _uid)
        _notice(context, 'Draft saved. Resume from My Collaborations.');
    } catch (e) {
      if (mounted) _error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreDraft(_Master m, {bool silent = false}) async {
    final uid = _uid;
    if (uid.isEmpty) return;
    try {
      final row = await _db
          .from('cc_collaboration_drafts')
          .select('payload,request_id')
          .eq('user_id', uid)
          .maybeSingle();
      if (!mounted || uid != _uid) return;
      if (row == null) {
        if (!silent) _notice(context, 'No saved draft.');
        return;
      }
      final d = Map<String, dynamic>.from(row['payload'] as Map);
      setState(() {
        _title.text = _s(d['title']);
        _city.text = _s(d['city']);
        _brief.text = _s(d['brief']);
        _lead = m.activeCrafts.any((c) => c['craft_key'] == d['lead'])
            ? _s(d['lead'])
            : null;
        _project = m.group('project_types').any((c) => c['id'] == d['project'])
            ? d['project'] as int
            : null;
        _comp = m.group('compensation').any((c) => c['id'] == d['comp'])
            ? d['comp'] as int
            : null;
        _crafts
          ..clear()
          ..addAll((d['crafts'] is List ? d['crafts'] as List : [])
              .map(_s)
              .where((k) => m.activeCrafts.any((c) => c['craft_key'] == k)));
        _request = _s(row['request_id']);
        _accepted = false;
        _review = false;
        _formRevision++;
      });
    } catch (e) {
      if (mounted) _error(context, e);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _city.dispose();
    _brief.dispose();
    super.dispose();
  }

  void _clear() {
    setState(() {
      _title.clear();
      _city.clear();
      _brief.clear();
      _lead = null;
      _project = null;
      _comp = null;
      _crafts.clear();
      _accepted = false;
      _review = false;
      _expanded = false;
      _request = const Uuid().v4();
      _formRevision++;
    });
  }

  bool get _hasYourCraft => _lead?.trim().isNotEmpty == true;
  bool get _hasCraftsNeeded => _crafts.isNotEmpty;
  bool get _craftRequirementsValid => _hasYourCraft && _hasCraftsNeeded;
  bool get _valid =>
      _title.text.trim().isNotEmpty &&
      _brief.text.trim().isNotEmpty &&
      _craftRequirementsValid &&
      _project != null &&
      _comp != null &&
      _accepted;

  Future<void> _publish(_Master m) async {
    if (_busy) return;
    if (!_craftRequirementsValid) {
      _notice(context,
          'Select Your craft and at least one craft under Crafts needed before publishing.');
      return;
    }
    if (!_valid || m.terms == null) return;
    final uid = _uid;
    if (uid.isEmpty) {
      _notice(context, 'Please sign in to publish a collaboration call.');
      return;
    }
    setState(() => _busy = true);
    try {
      late final String oppId;
      if (widget.editing == null) {
        final result = await _db.rpc(
          'cc_publish_collaboration',
          params: {
            'p_title': _title.text.trim(),
            'p_lead': _lead,
            'p_project': _project,
            'p_comp': _comp,
            'p_city': _city.text.trim(),
            'p_brief': _brief.text.trim(),
            'p_crafts': _crafts.toList(),
            'p_terms': m.terms!['id'],
            'p_request': _request,
          },
        );
        oppId = _s(result);
        if (oppId.isEmpty) {
          throw StateError(
              'The collaboration publisher returned no opportunity ID.');
        }
      } else {
        oppId = _s(widget.editing!['id']);
        await _db.rpc(
          'cc_edit_collaboration',
          params: {
            'p_id': oppId,
            'p_title': _title.text.trim(),
            'p_lead': _lead,
            'p_project': _project,
            'p_comp': _comp,
            'p_city': _city.text.trim(),
            'p_brief': _brief.text.trim(),
            'p_crafts': _crafts.toList(),
            'p_terms': m.terms!['id'],
          },
        );
      }

      try {
        await _db.from('cc_collaboration_drafts').delete().eq('user_id', uid);
      } catch (_) {}

      try {
        await _db.from('cc_notifications').insert({
          'recipient_id': uid,
          'opportunity_id': oppId,
          'notification_type': 'opportunity',
          'title': 'Collaboration Call Published: ${_title.text.trim()}',
          'body':
              'Your collaboration call "${_title.text.trim()}" is now live on Cine Connect.',
          'is_read': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } catch (e) {
        debugPrint('Notification insert note: $e');
      }

      if (!mounted) return;
      _clear();
      _notice(context,
          'Collaboration call published! View it in Work Opportunities or My Collaborations.');
      if (widget.editing != null) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Publish collaboration error: $e');
      if (mounted)
        CineConnectMessageBox.show(context,
            message:
                'Could not publish collaboration call. Please check your details and try again.',
            type: CineConnectMessageType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String label, TextEditingController c,
          {int lines = 1, int max = 160}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
              controller: c,
              maxLines: lines,
              maxLength: max,
              style: RuntimeTheme.of(context)?.uiStyle('input', 'fieldText'),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: label, counterText: '')));
  Widget _option(String label, String group, int? value,
          ValueChanged<int?> change, _Master m) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int>(
              key: ValueKey('$group-$_formRevision'),
              isExpanded: true,
              style: RuntimeTheme.dropdownText(context),
              dropdownColor: RuntimeTheme.dropdownSurface(context),
              iconEnabledColor: RuntimeTheme.dropdownArrow(context),
              selectedItemBuilder: RuntimeTheme.of(context) == null
                  ? null
                  : (ctx) => m
                      .group(group)
                      .map((r) => RuntimeTheme.selectedFieldItem(
                          ctx, _s(r['option_label'])))
                      .toList(),
              initialValue:
                  m.group(group).any((c) => c['id'] == value) ? value : null,
              decoration: InputDecoration(labelText: label),
              items: m
                  .group(group)
                  .map((r) => DropdownMenuItem<int>(
                      value: r['id'] as int,
                      child: RuntimeTheme.menuItem(
                          context, _s(r['option_label']),
                          selected: r['id'] == value)))
                  .toList(),
              onChanged: change));
  @override
  Widget build(BuildContext context) => FutureBuilder<_Master>(
      future: _future,
      builder: (context, s) {
        if (s.hasError)
          return Center(
              child: TextButton(
                  onPressed: () => setState(() {
                        _future = _loadForm();
                      }),
                  child:
                      const Text('Unable to load collaboration form. Retry')));
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final m = s.data!;
        return ListView(padding: const EdgeInsets.all(16), children: [
          _heading(
              widget.editing == null
                  ? 'Collaborate'
                  : 'Edit collaboration call',
              widget.editing == null
                  ? 'Call out for Collaboration'
                  : 'Update your published project'),
          Text(widget.editing == null
              ? 'Start a project and bring multiple cinema crafts together to create original work.'
              : 'Your changes update the existing call without removing responses.'),
          const SizedBox(height: 12),
          if (_review) ...[
            _heading(
                widget.editing == null
                    ? 'Publish collaboration call'
                    : 'Review changes',
                'Final review'),
            _panelBox(
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_title.text,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Text(_brief.text),
              const Divider(),
              ListTile(
                  title: const Text('Project type'),
                  subtitle: Text(m.option(_project))),
              ListTile(
                  title: const Text('Lead craft'),
                  subtitle: Text(m.craft(_lead))),
              ListTile(
                  title: const Text('Crafts needed'),
                  subtitle: Text(_crafts.map(m.craft).join(' · '))),
              ListTile(
                  title: const Text('Location & terms'),
                  subtitle: Text('${_city.text} · ${m.option(_comp)}')),
              const Text('Terms accepted'),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: _busy ? null : () => _publish(m),
                  child: Text(_busy
                      ? 'Saving…'
                      : widget.editing == null
                          ? 'Publish'
                          : 'Save changes')),
              TextButton(
                  onPressed:
                      _busy ? null : () => setState(() => _review = false),
                  child: const Text('Back to edit'))
            ]))
          ] else
            _panelBox(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      widget.editing == null
                          ? 'Create a collaboration call'
                          : 'Edit published collaboration',
                      style: RuntimeTheme.typography(
                          context,
                          'section',
                          const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold))),
                  const SizedBox(height: 14),
                  _field('Project title *', _title),
                  _option('Project type *', 'project_types', _project,
                      (v) => setState(() => _project = v), m),
                  DropdownButtonFormField<String>(
                      key: ValueKey('lead-$_formRevision'),
                      isExpanded: true,
                      style: RuntimeTheme.dropdownText(context),
                      dropdownColor: RuntimeTheme.dropdownSurface(context),
                      iconEnabledColor: RuntimeTheme.dropdownArrow(context),
                      selectedItemBuilder: RuntimeTheme.of(context) == null
                          ? null
                          : (ctx) => m.activeCrafts
                              .map((r) => RuntimeTheme.selectedFieldItem(
                                  ctx, _s(r['craft_name'])))
                              .toList(),
                      initialValue:
                          m.activeCrafts.any((c) => c['craft_key'] == _lead)
                              ? _lead
                              : null,
                      decoration: const InputDecoration(
                          labelText: 'Your craft *',
                          helperText:
                              'Required — select the craft you represent.'),
                      items: m.activeCrafts
                          .map((r) => DropdownMenuItem(
                              value: _s(r['craft_key']),
                              child: RuntimeTheme.menuItem(
                                  context, _s(r['craft_name']),
                                  selected: r['craft_key'] == _lead)))
                          .toList(),
                      onChanged: (v) => setState(() => _lead = v)),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      child: Text(
                          'Crafts needed * · ${_crafts.length} selected ${_expanded ? '▴' : '▾'}',
                          style: RuntimeTheme.of(context)
                              ?.uiStyle('label', 'fieldText'))),
                  if (!_hasCraftsNeeded)
                    const Padding(
                        padding: EdgeInsets.only(top: 6, bottom: 8),
                        child: Text(
                            'Required — select at least one craft needed for this collaboration call.',
                            style: TextStyle(color: Colors.amber))),
                  if (_expanded)
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 270),
                        child: ListView(
                            shrinkWrap: true,
                            children: m.activeCrafts
                                .map((r) => CheckboxListTile(
                                    dense: true,
                                    title: Text(_s(r['craft_name'])),
                                    value: _crafts.contains(r['craft_key']),
                                    onChanged: (v) => setState(() {
                                          if (v == true) {
                                            _crafts.add(_s(r['craft_key']));
                                          } else {
                                            _crafts.remove(r['craft_key']);
                                          }
                                        })))
                                .toList())),
                  if (_crafts.isNotEmpty)
                    Wrap(
                        spacing: 4,
                        children: _crafts
                            .map((k) => Chip(label: Text(m.craft(k))))
                            .toList()),
                  const SizedBox(height: 12),
                  _field('Preferred city', _city),
                  _option('Compensation *', 'compensation', _comp,
                      (v) => setState(() => _comp = v), m),
                  _field('Creative brief *', _brief, lines: 5, max: 5000),
                  _warning(),
                  _terms(m),
                  CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _accepted,
                      onChanged: m.terms == null
                          ? null
                          : (v) => setState(() => _accepted = v ?? false),
                      title: const Text(
                          'I accept the current Collaboration Terms & Conditions, confirm this is a genuine professional project and will clarify compensation, ownership, credits, permissions and usage rights before production.')),
                  if (m.terms == null)
                    const Text(
                        'Publishing is unavailable until the approved terms are activated.',
                        style: TextStyle(color: Colors.amber)),
                  FilledButton(
                      onPressed: _valid && m.terms != null
                          ? () => setState(() => _review = true)
                          : null,
                      child: Text(widget.editing == null
                          ? 'Preview collaboration call'
                          : 'Preview changes')),
                  if (widget.editing == null) ...[
                    TextButton(
                        onPressed: _busy ? null : _saveDraft,
                        child: const Text('Save draft')),
                    TextButton(
                        onPressed: _busy ? null : () => _restoreDraft(m),
                        child: const Text('Restore saved draft'))
                  ],
                  if (widget.editing == null)
                    OutlinedButton(
                        onPressed: _busy ? null : _clear,
                        child: const Text('Clear form'))
                  else
                    OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await _confirm(
                                        context, 'Discard unsaved changes?') &&
                                    context.mounted) Navigator.pop(context);
                              },
                        child: const Text('Cancel editing'))
                ]))
        ]);
      });
}

class CcWorkOpportunities extends StatefulWidget {
  const CcWorkOpportunities({super.key});
  @override
  State<CcWorkOpportunities> createState() => _CcWorkOpportunitiesState();
}

class _CcWorkOpportunitiesState extends State<CcWorkOpportunities> {
  late Future<(_Master, List<_Row>, Map<String, String>, Set<String>)> _future;
  String _search = '';
  String? _craft;
  int? _project, _comp;
  String _type = 'All';
  Future<(_Master, List<_Row>, Map<String, String>, Set<String>)> _load() async {
    final uid = _uid;
    if (uid.isEmpty) throw StateError('Sign in required');
    final m = await _Master.load();
    final r = await _db
        .from('opportunities')
        .select('*,opportunity_crafts(craft_key)')
        .eq('status', 'published')
        .neq('created_by', uid)
        .order('published_at', ascending: false)
        .limit(200);
    final calls = _rows(r);
    final responses = calls.isEmpty
        ? <_Row>[]
        : _rows(await _db
            .from('opportunity_responses')
            .select('opportunity_id,response_status')
            .eq('responded_by', uid)
            .inFilter('opportunity_id', calls.map((c) => c['id']).toList()));
    final viewedRows = calls.isEmpty
        ? <_Row>[]
        : _rows(await _db
            .from('cc_opportunity_views')
            .select('opportunity_id')
            .eq('user_id', uid)
            .inFilter('opportunity_id', calls.map((c) => c['id']).toList()));
    if (uid != _uid) throw StateError('Session changed');
    final viewed = viewedRows.map((r) => _s(r['opportunity_id'])).toSet();
    const priority = [
      'selected',
      'shortlisted',
      'under_review',
      'new',
      'not_selected',
      'withdrawn'
    ];
    final statuses = <String, String>{};
    for (final response in responses) {
      final id = _s(response['opportunity_id']);
      final status = _s(response['response_status']);
      final previous = statuses[id];
      final rank = priority.indexOf(status);
      if (previous == null ||
          (rank >= 0 &&
              (priority.indexOf(previous) < 0 ||
                  rank < priority.indexOf(previous)))) {
        statuses[id] = status;
      }
    }
    return (m, calls, statuses, viewed);
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final next = _load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(_Master, List<_Row>, Map<String, String>, Set<String>)>(
          future: _future,
          builder: (context, s) {
            if (s.hasError)
              return Center(
                  child: TextButton(
                      onPressed: _refresh,
                      child:
                          const Text('Unable to load opportunities. Retry')));
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            final (m, rows, statuses, viewed) = s.data!;
            final filtered = rows.where((r) {
              final keys = _rows(r['opportunity_crafts']);
              return (_type == 'All' || r['opportunity_type'] == _type) &&
                  (_craft == null ||
                      keys.any((k) => k['craft_key'] == _craft)) &&
                  (_project == null || r['project_type_id'] == _project) &&
                  (_comp == null || r['compensation_id'] == _comp) &&
                  ('${r['opportunity_name']} ${r['brief_desc']} ${r['preferred_location']}')
                      .toLowerCase()
                      .contains(_search.toLowerCase());
            }).toList();
            return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      _heading('Work Opportunities',
                          'Discover your next creative opportunity.'),
                      TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Search projects or location')),
                      const SizedBox(height: 12),
                      Wrap(
                          spacing: 6,
                          children: [
                            'All',
                            'Collaboration',
                            'Audition',
                            'Production_house'
                          ]
                              .map((t) => ChoiceChip(
                                  label: Text(t.replaceAll('_', ' ')),
                                  selected: _type == t,
                                  onSelected: (_) => setState(() => _type = t)))
                              .toList()),
                      ExpansionTile(title: const Text('Filters'), children: [
                        DropdownButton<String>(
                            isExpanded: true,
                            value: _craft,
                            hint: const Text('All crafts'),
                            items: [
                              const DropdownMenuItem<String>(
                                  value: null, child: Text('All crafts')),
                              ...m.activeCrafts.map((r) => DropdownMenuItem(
                                  value: _s(r['craft_key']),
                                  child: Text(_s(r['craft_name']))))
                            ],
                            onChanged: (v) => setState(() => _craft = v)),
                        DropdownButton<int>(
                            isExpanded: true,
                            value: _project,
                            hint: const Text('All project types'),
                            items: [
                              const DropdownMenuItem<int>(
                                  value: null,
                                  child: Text('All project types')),
                              ...m.group('project_types').map((r) =>
                                  DropdownMenuItem(
                                      value: r['id'] as int,
                                      child: Text(_s(r['option_label']))))
                            ],
                            onChanged: (v) => setState(() => _project = v)),
                        DropdownButton<int>(
                            isExpanded: true,
                            value: _comp,
                            hint: const Text('All compensation types'),
                            items: [
                              const DropdownMenuItem<int>(
                                  value: null,
                                  child: Text('All compensation types')),
                              ...m.group('compensation').map((r) =>
                                  DropdownMenuItem(
                                      value: r['id'] as int,
                                      child: Text(_s(r['option_label']))))
                            ],
                            onChanged: (v) => setState(() => _comp = v))
                      ]),
                      if (filtered.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('No matching opportunities.')),
                      for (final r in filtered)
                        _OpportunityCard(
                            row: r,
                            master: m,
                            onChanged: _refresh,
                            applicationStatus: statuses[_s(r['id'])],
                            isNew: !viewed.contains(_s(r['id'])))
                    ]));
          });
}

String _applicationLabel(String status) => switch (status) {
      'new' => 'Applied',
      'under_review' => 'Under Review',
      'shortlisted' => 'Shortlisted',
      'selected' => 'Selected',
      'not_selected' => 'Not Selected',
      'withdrawn' => 'Withdrawn',
      _ => 'Application Submitted',
    };
Widget _applicationStatusPanel(String status) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        Icon(
            status == 'not_selected'
                ? Icons.info_outline
                : Icons.assignment_turned_in_outlined,
            color: status == 'not_selected'
                ? Colors.redAccent.shade100
                : const Color(0xFFCA9BF5)),
        const SizedBox(width: 8),
        Expanded(
            child: Text(_applicationLabel(status),
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: status == 'not_selected'
                        ? Colors.redAccent.shade100
                        : const Color(0xFFCA9BF5)))),
      ]),
    );

class _OpportunityCard extends StatelessWidget {
  final _Row row;
  final _Master master;
  final VoidCallback onChanged;
  final bool managing;
  final String? applicationStatus;
  final bool isNew;
  const _OpportunityCard(
      {required this.row,
      required this.master,
      required this.onChanged,
      this.managing = false,
      this.applicationStatus,
      this.isNew = false});
  Future<void> _details(BuildContext context) async {
    if (_uid.isNotEmpty &&
        row['created_by'] != _uid &&
        row['status'] == 'published') {
      try {
        await _db.from('cc_opportunity_views').upsert(
            {'user_id': _uid, 'opportunity_id': row['id']},
            onConflict: 'user_id,opportunity_id',
            ignoreDuplicates: true);
      } catch (e) {
        if (context.mounted) _error(context, e);
      }

      // Diagnose the authenticated identity and confirm exactly which
      // collaboration notification rows the database updates.
      final authUserId = _db.auth.currentUser?.id ?? '';
      final opportunityId = _s(row['id']);
      debugPrint('[CC opportunity-read] authUserId=$authUserId; widgetUid=$_uid; opportunityId=$opportunityId');

      if (authUserId.isEmpty || authUserId != _uid) {
        debugPrint('[CC opportunity-read] ABORT: authenticated user ID is empty or differs from widget UID.');
      } else {
        try {
          final updatedRows = await _db
              .from('cc_notifications')
              .update({'is_read': true})
              .eq('recipient_id', authUserId)
              .eq('opportunity_id', opportunityId)
              .eq('notification_type', 'opportunity')
              .eq('is_read', false)
              .select('id');

          debugPrint('[CC opportunity-read] UPDATED ${updatedRows.length} row(s): $updatedRows');

          if (updatedRows.isEmpty) {
            final matchingRows = await _db
                .from('cc_notifications')
                .select('id,recipient_id,opportunity_id,notification_type,is_read')
                .eq('recipient_id', authUserId)
                .eq('opportunity_id', opportunityId)
                .eq('notification_type', 'opportunity');
            debugPrint('[CC opportunity-read] MATCHING ROWS (including already-read): $matchingRows');
          }
        } catch (e, st) {
          debugPrint('[CC opportunity-read] UPDATE ERROR: $e');
          debugPrint('[CC opportunity-read] STACK: $st');
          if (context.mounted) _error(context, e);
        }
      }
    }
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => _OpportunityDetail(
                row: row,
                master: master,
                applicationStatus: applicationStatus)));
    if (context.mounted) onChanged();
  }

  Future<void> _edit(BuildContext context) async {
    if (_uid.isEmpty ||
        row['created_by'] != _uid ||
        row['status'] != 'published') return;
    final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (ctx) => Scaffold(
                appBar: CineConnectAppHeader(onBack: () => Navigator.pop(ctx)),
                body: CcCollaborationForm(editing: row))));
    if (saved == true && context.mounted) {
      _notice(context, 'Collaboration call updated successfully.');
      onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final own = _uid.isNotEmpty && row['created_by'] == _uid;
    return _panelBox(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child: Text(
                '${_s(row['opportunity_type']).toUpperCase()} · ${master.option(row['project_type_id']).toUpperCase()}',
                style:
                    const TextStyle(color: Color(0xFFCA9BF5), fontSize: 11))),
        if (isNew) ...[
          Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                  color: _purple.withOpacity(0.16),
                  border: Border.all(color: _purple.withOpacity(0.65)),
                  borderRadius: BorderRadius.circular(20)),
              child: const Text('NEW',
                  style: TextStyle(
                      color: Color(0xFFD7B5FF),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6)))
        ],
        Text(_status(row['status']),
            style: const TextStyle(color: Colors.greenAccent))
      ]),
      const SizedBox(height: 10),
      Text(_s(row['opportunity_name']),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      if (own &&
          row['status'] == 'published' &&
          row['opportunity_type'] == 'Collaboration')
        Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                    onPressed: () => _edit(context),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit published call')))),
      const SizedBox(height: 8),
      Wrap(spacing: 12, runSpacing: 4, children: [
        Text('📍 ${_s(row['preferred_location'])}'),
        Text(master.option(row['compensation_id']),
            style: const TextStyle(color: Colors.amber))
      ]),
      const SizedBox(height: 10),
      Text(_s(row['brief_desc']), maxLines: 4, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 10),
      const Text('CRAFTS NEEDED',
          style: TextStyle(fontSize: 11, color: Colors.white70)),
      Wrap(
          spacing: 5,
          children: _rows(row['opportunity_crafts'] ?? [])
              .map((r) => Chip(
                  label: Text(master.craft(r['craft_key']),
                      style: const TextStyle(fontSize: 11))))
              .toList()),
      if (!own && applicationStatus != null)
        _applicationStatusPanel(applicationStatus!),
      const Divider(),
      if (!managing)
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: () => _details(context),
                  child: const Text('View details'))),
          const SizedBox(width: 8),
          Expanded(
              child: FilledButton(
                  onPressed: own
                      ? () async {
                          await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const CcMyCollaborations()));
                          if (context.mounted) onChanged();
                        }
                      : applicationStatus != null &&
                              applicationStatus != 'withdrawn'
                          ? null
                          : () => _details(context),
                  child: Text(own
                      ? 'Manage call'
                      : applicationStatus != null &&
                              applicationStatus != 'withdrawn'
                          ? _applicationLabel(applicationStatus!)
                          : "I'm interested")))
        ])
      else
        FilledButton(
            onPressed: () async {
              await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          _ReceivedResponses(row: row, master: master)));
              if (context.mounted) onChanged();
            },
            child: const Text('Manage responses'))
    ]),
        highlight: isNew);
  }
}

Future<void> _profile(BuildContext context, String uid) async {
  if (uid.isEmpty) return;
  try {
    final row = await _db
        .from('professional_profiles')
        .select('user_id,display_name,full_name,city,profile_visibility')
        .eq('user_id', uid)
        .maybeSingle();
    if (!context.mounted) return;
    if (row == null) {
      _notice(context, 'Professional profile unavailable.');
      return;
    }
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => ProfessionalProfileDetailsScreen(
                profile: Map<String, dynamic>.from(row))));
  } catch (e) {
    if (context.mounted) _error(context, e);
  }
}

class _OpportunityDetail extends StatefulWidget {
  final _Row row;
  final _Master master;
  final String? applicationStatus;
  const _OpportunityDetail(
      {required this.row, required this.master, this.applicationStatus});
  @override
  State<_OpportunityDetail> createState() => _OpportunityDetailState();
}

class _OpportunityDetailState extends State<_OpportunityDetail> {
  String? _craft;
  final _message = TextEditingController();
  bool _accept = false, _busy = false;
  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _respond() async {
    if (_busy ||
        (widget.applicationStatus != null &&
            widget.applicationStatus != 'withdrawn') ||
        _craft == null ||
        !_accept ||
        widget.master.terms == null ||
        _message.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await _db.rpc('cc_respond_collaboration', params: {
        'p_id': widget.row['id'],
        'p_craft': _craft,
        'p_message': _message.text.trim(),
        'p_terms': widget.master.terms!['id']
      });
      if (mounted) {
        _notice(context, 'Interest submitted. See My Collaborations.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
    final result = await showDialog<(String, String)>(
        context: context, builder: (_) => const _ReportDialog());
    if (result == null || !mounted) return;
    try {
      await _db.rpc('cc_report_collaboration', params: {
        'p_id': widget.row['id'],
        'p_reason': result.$1,
        'p_description': result.$2
      });
      if (mounted) _notice(context, 'Report received.');
    } catch (e) {
      if (mounted) _error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row, m = widget.master;
    final own = r['created_by'] == _uid;
    return Scaffold(
        appBar: CineConnectAppHeader(onBack: () => Navigator.pop(context)),
        resizeToAvoidBottomInset: true,
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
              _heading(
                  _s(r['opportunity_name']), m.option(r['project_type_id'])),
              _panelBox(Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_s(r['brief_desc'])),
                    const SizedBox(height: 12),
                    Text(
                        '${_s(r['preferred_location'])} · ${m.option(r['compensation_id'])}'),
                    Text('Lead craft: ${m.craft(r['lead_craft_key'])}'),
                    TextButton(
                        onPressed: () => _profile(context, _s(r['created_by'])),
                        child: const Text('View creator profile'))
                  ])),
              if (!own &&
                  widget.applicationStatus != null &&
                  widget.applicationStatus != 'withdrawn')
                _applicationStatusPanel(widget.applicationStatus!),
              if (!own) ...[
                _warning(),
                const Text(
                    'Never pay for guaranteed roles. Verify the creator, meet safely, protect private data and agree written terms.'),
                TextButton.icon(
                    onPressed: _report,
                    icon: const Icon(Icons.flag_outlined),
                    label: const Text('Report opportunity'))
              ],
              if (!own &&
                  (widget.applicationStatus == null ||
                      widget.applicationStatus == 'withdrawn')) ...[
                const Divider(),
                const Text('Express your interest',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                DropdownButtonFormField<String>(
                    initialValue: _craft,
                    isExpanded: true,
                    style: RuntimeTheme.dropdownText(context),
                    dropdownColor: RuntimeTheme.dropdownSurface(context),
                    iconEnabledColor: RuntimeTheme.dropdownArrow(context),
                    decoration:
                        const InputDecoration(labelText: 'Applying craft'),
                    items: (_rows(r['opportunity_crafts'])
                          ..sort((a, b) => m
                              .craft(a['craft_key'])
                              .toLowerCase()
                              .compareTo(
                                  m.craft(b['craft_key']).toLowerCase())))
                        .map((c) => DropdownMenuItem(
                            value: _s(c['craft_key']),
                            child: Text(m.craft(c['craft_key']))))
                        .toList(),
                    onChanged: (v) => setState(() => _craft = v)),
                TextField(
                    controller: _message,
                    maxLines: 4,
                    maxLength: 3000,
                    onChanged: (_) => setState(() {}),
                    decoration:
                        const InputDecoration(labelText: 'Introduction')),
                _terms(m),
                CheckboxListTile(
                    value: _accept,
                    onChanged: m.terms == null
                        ? null
                        : (v) => setState(() => _accept = v ?? false),
                    title: const Text(
                        'I accept the current collaboration terms and agree to professional conduct.')),
                FilledButton(
                    onPressed: !_busy &&
                            _accept &&
                            _craft != null &&
                            _message.text.trim().isNotEmpty &&
                            m.terms != null
                        ? _respond
                        : null,
                    child: Text(_busy ? 'Submitting…' : 'Submit interest'))
              ]
            ])));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String? _reason;
  final _description = TextEditingController();
  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: const Text('Report opportunity'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Reports are confidential and reviewed by authorized personnel.'),
            DropdownButtonFormField<String>(
                initialValue: _reason,
                isExpanded: true,
                style: RuntimeTheme.dropdownText(context),
                dropdownColor: RuntimeTheme.dropdownSurface(context),
                iconEnabledColor: RuntimeTheme.dropdownArrow(context),
                items: [
                  'abuse',
                  'child_safety',
                  'fraud',
                  'harassment',
                  'impersonation',
                  'other',
                  'privacy',
                  'spam'
                ]
                    .map((r) =>
                        DropdownMenuItem(value: r, child: Text(_status(r))))
                    .toList(),
                onChanged: (v) => setState(() => _reason = v)),
            TextField(
                controller: _description,
                maxLength: 4000,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Details'),
                onChanged: (_) => setState(() {}))
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: _reason == null ||
                        (_reason == 'other' && _description.text.trim().isEmpty)
                    ? null
                    : () =>
                        Navigator.pop(context, (_reason!, _description.text)),
                child: const Text('Submit report'))
          ]);
}

class CcMyCollaborations extends StatefulWidget {
  final String? initialOpportunityId;
  const CcMyCollaborations({super.key, this.initialOpportunityId});
  @override
  State<CcMyCollaborations> createState() => _CcMyCollaborationsState();
}

class _CcMyCollaborationsState extends State<CcMyCollaborations> {
  late Future<(_Master, List<_Row>, List<_Row>, List<_Row>)> _future;
  bool _mine = true;
  String _filter = 'all';
  String? _focus;
  Future<dynamic>? _draftFuture;
  Future<(_Master, List<_Row>, List<_Row>, List<_Row>)> _load() async {
    final uid = _uid;
    final m = await _Master.load();
    final calls = _rows(await _db
        .from('opportunities')
        .select('*,opportunity_crafts(craft_key)')
        .eq('created_by', uid)
        .order('created_at', ascending: false));
    final sent = _rows(await _db
        .from('opportunity_responses')
        .select()
        .eq('responded_by', uid)
        .order('created_at', ascending: false));
    final received = calls.isEmpty
        ? <_Row>[]
        : _rows(await _db
            .from('opportunity_responses')
            .select()
            .inFilter('opportunity_id', calls.map((c) => c['id']).toList()));
    if (uid != _uid) throw StateError('Session changed');
    return (m, calls, sent, received);
  }

  @override
  void initState() {
    super.initState();
    _focus = widget.initialOpportunityId;
    _future = _load();
    _draftFuture = _loadDraft();
    if (_focus != null) {
      _future.then<void>((v) {
        if (mounted) setState(() => _mine = v.$2.any((c) => c['id'] == _focus));
      }, onError: (Object e, StackTrace st) {});
    }
  }

  Future<dynamic> _loadDraft() async => _uid.isEmpty
      ? null
      : await _db
          .from('cc_collaboration_drafts')
          .select('payload,updated_at')
          .eq('user_id', _uid)
          .maybeSingle();
  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _future = _load();
      _draftFuture = _loadDraft();
    });
    try {
      await _future;
    } catch (_) {}
  }

  Widget _draftCard() => FutureBuilder<dynamic>(
      future: _draftFuture,
      builder: (context, s) {
        if (s.hasError)
          return TextButton(
              onPressed: _refresh,
              child: const Text('Unable to load draft. Retry'));
        if (!s.hasData) return const SizedBox.shrink();
        final payload = Map<String, dynamic>.from(s.data['payload'] as Map);
        final title = _s(payload['title']).trim();
        return _panelBox(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SAVED DRAFT', style: TextStyle(color: Colors.amber)),
          Text(title.isEmpty ? 'Untitled collaboration' : title,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Row(children: [
            Expanded(
                child: TextButton(
                    onPressed: () async {
                      await Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                              builder: (ctx) => Scaffold(
                                  appBar: CineConnectAppHeader(
                                      onBack: () => Navigator.pop(ctx)),
                                  body: const CcCollaborationForm(
                                      restoreDraft: true))));
                      await _refresh();
                    },
                    child: const Text('Resume draft'))),
            TextButton(
                onPressed: () async {
                  if (!await _confirm(context, 'Discard your saved draft?'))
                    return;
                  try {
                    await _db
                        .from('cc_collaboration_drafts')
                        .delete()
                        .eq('user_id', _uid);
                    await _refresh();
                  } catch (e) {
                    if (context.mounted) _error(context, e);
                  }
                },
                child: const Text('Discard'))
          ])
        ]));
      });
  Widget _callPanel(BuildContext context, _Row c, _Master m,
      List<_Row> received, int number) {
    final responses =
        received.where((r) => r['opportunity_id'] == c['id']).toList();
    final unread = responses.where((r) => r['first_viewed_at'] == null).length;
    final open = c['status'] == 'published';
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: const Color(0xFF21182B),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: PageStorageKey('cc_my_call_${c['id']}'),
            initiallyExpanded: false,
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: _border)),
            collapsedShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: _border)),
            leading: CircleAvatar(
                backgroundColor: const Color(0xFF38204E),
                child: Text('$number',
                    style: const TextStyle(color: Color(0xFFE5CFF9)))),
            title: Text(_s(c['opportunity_name']),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
                '${open ? 'Open' : _status(c['status'])} · ${responses.length} responses · $unread new'),
            children: [
              _OpportunityCard(
                  row: c, master: m, onChanged: _refresh, managing: true)
            ],
          ),
        ));
  }

  Widget _metric(String label, int n, IconData i) => Expanded(
          child: _panelBox(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(i, color: const Color(0xFFCA9BF5)),
        const SizedBox(height: 8),
        Text('$n',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70))
      ])));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: CineConnectAppHeader(onBack: () => Navigator.pop(context)),
      body: FutureBuilder<(_Master, List<_Row>, List<_Row>, List<_Row>)>(
          future: _future,
          builder: (context, s) {
            if (s.hasError)
              return Center(
                  child: TextButton(
                      onPressed: _refresh,
                      child:
                          const Text('Unable to load collaborations. Retry')));
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            final (m, calls, sent, received) = s.data!;
            final visible = calls
                .where((c) =>
                    (_focus == null || c['id'] == _focus) &&
                    (_filter == 'all' || c['status'] == _filter))
                .toList();
            final shownSent = sent
                .where((c) => _focus == null || c['opportunity_id'] == _focus)
                .toList();
            return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      _heading('My Collaborations',
                          'Your ideas. Your people. Your cinema.'),
                      if (_focus != null)
                        TextButton(
                            onPressed: () => setState(() => _focus = null),
                            child: const Text(
                                'Showing linked opportunity · Show all')),
                      Row(children: [
                        _metric('Published calls', calls.length,
                            Icons.movie_outlined),
                        const SizedBox(width: 10),
                        _metric(
                            'Open calls',
                            calls
                                .where((c) => c['status'] == 'published')
                                .length,
                            Icons.radio_button_checked)
                      ]),
                      Row(children: [
                        _metric('Total responses', received.length,
                            Icons.people_outline),
                        const SizedBox(width: 10),
                        _metric(
                            'New responses',
                            received
                                .where((r) => r['first_viewed_at'] == null)
                                .length,
                            Icons.mark_email_unread_outlined)
                      ]),
                      SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: true, label: Text('My Calls')),
                            ButtonSegment(
                                value: false, label: Text('My Responses'))
                          ],
                          selected: {
                            _mine
                          },
                          onSelectionChanged: (s) =>
                              setState(() => _mine = s.first)),
                      const SizedBox(height: 16),
                      if (_mine) ...[
                        if (_focus == null) _draftCard(),
                        Wrap(
                            spacing: 6,
                            children: [
                              'all',
                              'published',
                              'closed',
                              'cancelled',
                              'hidden'
                            ]
                                .map((f) => ChoiceChip(
                                    label: Text(
                                        f == 'published' ? 'Open' : _status(f)),
                                    selected: _filter == f,
                                    onSelected: (_) =>
                                        setState(() => _filter = f)))
                                .toList()),
                        const SizedBox(height: 12),
                        if (visible.isEmpty) const Text('No calls yet.'),
                        for (final (index, c) in visible.indexed)
                          _callPanel(context, c, m, received, index + 1)
                      ] else ...[
                        if (shownSent.isEmpty)
                          const Text('No submitted interests yet.'),
                        for (final r in shownSent)
                          _panelBox(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FutureBuilder<dynamic>(
                                    future: _db
                                        .from('opportunities')
                                        .select('opportunity_name')
                                        .eq('id', r['opportunity_id'])
                                        .maybeSingle(),
                                    builder: (_, s) => Text(
                                        _s(s.data?['opportunity_name'] ??
                                            'Collaboration opportunity'),
                                        style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold))),
                                Text('Applied for: ${m.craft(r['craft_key'])}'),
                                Text(_status(r['response_status']),
                                    style:
                                        const TextStyle(color: Colors.amber)),
                                Text(_s(r['response_message'])),
                                if ([
                                  'new',
                                  'under_review',
                                  'shortlisted',
                                  'selected'
                                ].contains(r['response_status']))
                                  TextButton(
                                      onPressed: () async {
                                        if (!await _confirm(
                                            context, 'Withdraw your interest?'))
                                          return;
                                        try {
                                          await _db.rpc('cc_response_action',
                                              params: {
                                                'p_id': r['id'],
                                                'p_action': 'withdrawn'
                                              });
                                          await _refresh();
                                        } catch (e) {
                                          if (context.mounted)
                                            _error(context, e);
                                        }
                                      },
                                      child: const Text('Withdraw interest'))
                              ]))
                      ]
                    ]));
          }));
}

Future<bool> _confirm(BuildContext context, String title) async =>
    await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(title: Text(title), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Confirm'))
            ])) ??
    false;

class _ReceivedResponses extends StatefulWidget {
  final _Row row;
  final _Master master;
  const _ReceivedResponses({required this.row, required this.master});
  @override
  State<_ReceivedResponses> createState() => _ReceivedResponsesState();
}

class _ReceivedResponsesState extends State<_ReceivedResponses> {
  late Future<List<_Row>> _future;
  String _filter = 'all';
  bool _busy = false, _closed = false;
  Future<List<_Row>> _load() async => _rows(await _db
      .from('opportunity_responses')
      .select()
      .eq('opportunity_id', widget.row['id'])
      .order('created_at', ascending: false));
  @override
  void initState() {
    super.initState();
    _future = _load();
    _closed = widget.row['status'] != 'published';
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final next = _load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {}
  }

  Future<void> _action(_Row r, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _db.rpc('cc_response_action',
          params: {'p_id': r['id'], 'p_action': action});
      await _refresh();
    } catch (e) {
      if (mounted) _error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    if (_busy || !await _confirm(context, 'Close this call to new responses?'))
      return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await _db
          .rpc('cc_close_collaboration', params: {'p_id': widget.row['id']});
      if (mounted) setState(() => _closed = true);
    } catch (e) {
      if (mounted) _error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: CineConnectAppHeader(onBack: () => Navigator.pop(context)),
      body: FutureBuilder<List<_Row>>(
          future: _future,
          builder: (context, s) {
            if (s.hasError)
              return Center(
                  child: TextButton(
                      onPressed: _refresh,
                      child: const Text('Unable to Load Responses. Retry')));
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            final rows = s.data!,
                filtered = rows.where(
                    (r) => _filter == 'all' || r['response_status'] == _filter);
            return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      _heading('Collaboration Responses',
                          _s(widget.row['opportunity_name'])),
                      Text(
                          '${rows.length} responses · ${rows.where((r) => r['first_viewed_at'] == null).length} unread'),
                      if (!_closed)
                        OutlinedButton(
                            onPressed: _busy ? null : _close,
                            child: const Text('Close Call')),
                      if (_closed) const Text('Call Closed'),
                      Wrap(
                          spacing: 6,
                          children: [
                            'all',
                            'new',
                            'under_review',
                            'shortlisted',
                            'selected',
                            'not_selected',
                            'withdrawn'
                          ]
                              .map((f) => ChoiceChip(
                                  label: Text(_status(f)),
                                  selected: _filter == f,
                                  onSelected: (_) =>
                                      setState(() => _filter = f)))
                              .toList()),
                      const SizedBox(height: 12),
                      if (filtered.isEmpty)
                        const Text('No matching responses.'),
                      for (final r in filtered)
                        _panelBox(Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FutureBuilder<dynamic>(
                                  future: _db
                                      .from('professional_profiles')
                                      .select('display_name,full_name,city')
                                      .eq('user_id', r['responded_by'])
                                      .maybeSingle(),
                                  builder: (_, s) => Text(
                                      _s(s.data?['display_name'] ??
                                          s.data?['full_name'] ??
                                          'Professional'),
                                      style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold))),
                              Text(widget.master.craft(r['craft_key'])),
                              Text(_status(r['response_status']),
                                  style: const TextStyle(color: Colors.amber)),
                              const SizedBox(height: 8),
                              Text(_s(r['response_message'])),
                              TextButton.icon(
                                  onPressed: () =>
                                      _profile(context, _s(r['responded_by'])),
                                  icon: const Icon(Icons.person_outline),
                                  label: const Text('View Profile / Contact')),
                              if (r['first_viewed_at'] == null)
                                TextButton(
                                    onPressed:
                                        _busy ? null : () => _action(r, 'view'),
                                    child: const Text('Mark As Read')),
                              if (r['response_status'] != 'withdrawn')
                                Wrap(
                                    spacing: 6,
                                    children: [
                                      'under_review',
                                      'shortlisted',
                                      'selected',
                                      'not_selected'
                                    ]
                                        .map((a) => OutlinedButton(
                                            onPressed: _busy
                                                ? null
                                                : () => _action(r, a),
                                            child: Text(_status(a))))
                                        .toList())
                            ]))
                    ]));
          }));
}
