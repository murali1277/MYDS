import 'package:flutter/material.dart';
import '../widgets/cine_connect_message_box.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/cine_repository.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  static const _background = Color(0xFF110C1A);
  static const _panel = Color(0xFF21152C);
  static const _purple = Color(0xFFA43AF5);
  static const _privacyPolicyUrl =
      String.fromEnvironment('CINE_CONNECT_PRIVACY_POLICY_URL');

  final _reason = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.tryParse(_privacyPolicyUrl);
    if (uri == null || uri.scheme != 'https') {
      CineConnectMessageBox.show(context, message: 'The privacy policy link is not configured.', type: CineConnectMessageType.warning);
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      CineConnectMessageBox.show(context, message: 'Unable to open the privacy policy.', type: CineConnectMessageType.error);
    }
  }

  Future<void> _requestDeletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Delete account?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'This requests permanent deletion of your account and associated profile data. '
          'Any legally required records may be retained for the required period.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Request deletion'),
          ),
        ],
      ),
    );
    if (confirmed != true || _submitting) return;

    setState(() => _submitting = true);
    try {
      await cineRepo.requestAccountDeletion(reason: _reason.text);
      if (!mounted) return;
      CineConnectMessageBox.show(context, message: 'Deletion request received. We will confirm when processing is complete.', type: CineConnectMessageType.success);
    } catch (_) {
      if (!mounted) return;
      CineConnectMessageBox.show(context, message: 'We could not submit the deletion request. Please try again.', type: CineConnectMessageType.error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          title: const Text('Account & Privacy'),
          backgroundColor: _panel,
          foregroundColor: Colors.white,
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Privacy controls',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Review how Cine Connect handles your account and personal information.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 18),
            Card(
              color: _panel,
              child: ListTile(
                leading: const Icon(Icons.privacy_tip_outlined, color: _purple),
                title: const Text('Privacy Policy',
                    style: TextStyle(color: Colors.white)),
                subtitle: const Text(
                    'View data collection, sharing, and retention details.',
                    style: TextStyle(color: Colors.white70)),
                trailing: const Icon(Icons.open_in_new, color: Colors.white70),
                onTap: _openPrivacyPolicy,
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Delete account',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'You can ask us to permanently delete your Cine Connect account and associated profile content.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _reason,
              maxLength: 500,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                labelStyle: TextStyle(color: Colors.white70),
                enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF59316F))),
                focusedBorder:
                    OutlineInputBorder(borderSide: BorderSide(color: _purple)),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: _submitting ? null : _requestDeletion,
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text(
                  _submitting ? 'Submitting…' : 'Request account deletion'),
            ),
          ],
        ),
      );
}
