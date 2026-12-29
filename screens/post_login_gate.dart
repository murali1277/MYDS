import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Zero-cost contact collection after Google/email authentication.
/// A user-confirmed WhatsApp number is NOT an OTP-verified number.
class PostLoginGate extends StatefulWidget {
  final VoidCallback onContinue;
  final VoidCallback onSignOut;
  final void Function(String message) onWelcome;
  final ValueChanged<String>? onDisplayName;
  final VoidCallback? onContactDecisionNeeded;

  const PostLoginGate({
    super.key,
    required this.onContinue,
    required this.onSignOut,
    required this.onWelcome,
    this.onDisplayName,
    this.onContactDecisionNeeded,
  });

  @override
  State<PostLoginGate> createState() => _PostLoginGateState();
}

class _PostLoginGateState extends State<PostLoginGate> {
  static const _purple = Color(0xFF8B20F5);
  final TextEditingController _phone = TextEditingController(text: '+91');
  bool _loading = true;
  bool _saving = false;
  bool _numberIsWhatsApp = false;
  bool _marketingConsent = false;
  String _name = 'Cinema Professional';
  String? _error;

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _inspect();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String get _normalizedPhone =>
      _phone.text.trim().replaceAll(RegExp(r'[\s()\-]'), '');

  bool _validPhone(String input) =>
      RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(input);

  Future<void> _inspect() async {
    try {
      final current = _db.auth.currentUser;
      if (current == null) throw StateError('Please sign in again.');
      final fresh = (await _db.auth.getUser()).user;
      if (fresh == null || fresh.id != current.id) {
        throw StateError('Your session has expired. Please sign in again.');
      }
      final raw = await _db.rpc('cine_contact_setup_status');
      final data = Map<String, dynamic>.from(raw as Map);
      final givenName = (data['display_name'] ?? '').toString().trim();
      if (givenName.isNotEmpty) {
        _name = givenName;
        widget.onDisplayName?.call(givenName);
      }
      if (!mounted) return;
      if (data['contact_saved'] == true) {
        _proceed('Welcome back to Cine Connect, $_name! 🎬');
        return;
      }
      // An already OTP-confirmed Auth phone can be suggested, but is never
      // automatically treated as a WhatsApp number without user confirmation.
      final suggestion = (data['auth_verified_phone'] ?? '').toString();
      if (suggestion.isNotEmpty) _phone.text = suggestion;
      setState(() => _loading = false);
      widget.onContactDecisionNeeded?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Could not check contact preferences. You may skip for now. ($e)';
      });
      widget.onContactDecisionNeeded?.call();
    }
  }

  void _proceed(String message) {
    if (!mounted) return;
    // The MainShell displays the cinematic welcome once for two seconds.
    // Do not invoke the old app-level welcome snackbar/toast as well.
    widget.onContinue();
  }

  Future<void> _save() async {
    if (_saving) return;
    final number = _normalizedPhone;
    if (!_validPhone(number)) {
      setState(() => _error =
          'Enter a valid number including country code, e.g. +919876543210.');
      return;
    }
    if (!_numberIsWhatsApp) {
      setState(
          () => _error = 'Confirm that this is your WhatsApp-enabled number.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _db.rpc('cine_save_whatsapp_contact', params: {
        'p_phone': number,
        'p_whatsapp_self_declared': true,
        'p_whatsapp_opt_in': _marketingConsent,
      });
      if (!mounted) return;
      // Important: this message is in-app only. No WhatsApp API request is made.
      _proceed('Welcome to Cine Connect, $_name! 🎬');
    } catch (e) {
      if (!mounted) return;
      setState(() =>
          _error = 'Could not save your contact. Please retry or skip. ($e)');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _tick({
    required bool value,
    required ValueChanged<bool?> onChanged,
    required String title,
    required String subtitle,
  }) =>
      CheckboxListTile(
        value: value,
        activeColor: _purple,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: _saving ? null : onChanged,
        title: Text(title, style: const TextStyle(fontSize: 13)),
        subtitle: Text(subtitle,
            style: const TextStyle(fontSize: 11, color: Colors.white60)),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      // The app-owned welcome overlay remains mounted throughout this stage.
      return const Scaffold(backgroundColor: Color(0xFF09080E));
    }
    return Scaffold(
      backgroundColor: const Color(0xFF09080E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF09080E),
        title: const Text('CINE CONNECT'),
        actions: [
          TextButton(
              onPressed: _saving ? null : widget.onSignOut,
              child: const Text('Sign out')),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.chat_outlined,
                      size: 64, color: Color(0xFF25D366)),
                  const SizedBox(height: 16),
                  const Text('Stay connected with cinema',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text(
                    'Add your WhatsApp number for cinema opportunities and important account updates. No SMS or OTP is required.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 25),
                  TextField(
                    controller: _phone,
                    enabled: !_saving,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp number (with country code)',
                      hintText: '+919876543210',
                      prefixIcon: Icon(Icons.phone_android_outlined),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _tick(
                    value: _numberIsWhatsApp,
                    onChanged: (value) =>
                        setState(() => _numberIsWhatsApp = value ?? false),
                    title: 'This is my WhatsApp-enabled number',
                    subtitle:
                        'I understand it will be stored as unverified until ownership is checked.',
                  ),
                  _tick(
                    value: _marketingConsent,
                    onChanged: (value) =>
                        setState(() => _marketingConsent = value ?? false),
                    title:
                        'I agree to receive Cine Connect messages on WhatsApp',
                    subtitle:
                        'Optional. No automatic message will be sent at this stage. You can withdraw consent later.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _purple,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save & Continue'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ],
                  if (_saving)
                    const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(child: CircularProgressIndicator())),
                  const SizedBox(height: 20),
                  const Text(
                    'Your number stays private. Saving it does not give your account a verified badge.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => _proceed('Welcome back to Cine Connect! 🎬'),
                    child: const Text('Not now — remind me next login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
