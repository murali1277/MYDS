import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/cine_repository.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localization_lookup.dart';

class LoginScreen extends StatefulWidget {
  /// When supplied, called after successful authentication at app startup.
  /// When omitted, this screen behaves as a pushed login page (e.g. Profile).
  final VoidCallback? onAuthenticated;

  const LoginScreen({super.key, this.onAuthenticated});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();

  bool register = false;
  bool busy = false;
  String message = '';
  StreamSubscription<AuthState>? _authSubscription;
  bool _waitingForGoogle = false;

  // Temporary diagnostic: displays session metadata only, never tokens.
  String _sessionDiagnostic = '';
  String _mediaTestResult = '';
  bool _testingMedia = false;

  @override
  void initState() {
    super.initState();

    if (Supabase.instance.isInitialized) {
      _authSubscription =
          Supabase.instance.client.auth.onAuthStateChange.listen((state) {
        if (state.event == AuthChangeEvent.signedIn &&
            _waitingForGoogle &&
            mounted) {
          _waitingForGoogle = false;
          _finishAuthentication();
        }
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void _checkSessionLocally() {
    final session = Supabase.instance.client.auth.currentSession;
    final hasToken = session?.accessToken.isNotEmpty ?? false;
    final expiresAt = session?.expiresAt;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final notExpired = expiresAt != null && expiresAt > now;

    final result = [
      'Signed in: ${session != null}',
      'Has access token: $hasToken',
      'Token expiry present: ${expiresAt != null}',
      'Token not expired: $notExpired',
    ].join('\n');

    // Never log or display the access token or refresh token.
    debugPrint('Cine Connect session diagnostic:\n$result');

    if (!mounted) return;
    setState(() {
      _sessionDiagnostic = result;
    });
  }

  Future<void> _testMediaServerAuthentication() async {
    if (_testingMedia) return;

    final session = Supabase.instance.client.auth.currentSession;
    final token = session?.accessToken;
    final expiresAt = session?.expiresAt;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    if (token == null || token.isEmpty || expiresAt == null || expiresAt <= now) {
      if (!mounted) return;
      setState(() {
        _mediaTestResult =
            'Not tested: please sign in again to obtain a valid session.';
      });
      return;
    }

    setState(() {
      _testingMedia = true;
      _mediaTestResult = 'Testing authentication with the local media server…';
    });

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);

    try {
      final uri = Uri.parse(
        'http://127.0.0.1:8001/v1/media/upload-intents',
      ).replace(queryParameters: {
        'filename': 'cine_connect_auth_test.jpg',
        'mime_type': 'image/jpeg',
        'byte_size': '1024',
      });

      final request = await client.postUrl(uri).timeout(
        const Duration(seconds: 10),
      );
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      await response.drain<void>().timeout(const Duration(seconds: 5));

      final result = switch (response.statusCode) {
        200 =>
          'PASS: Media server accepted the Supabase session (HTTP 200). '
              'Only a provisional intent was returned; no file was uploaded.',
        401 =>
          'AUTHENTICATION REJECTED (HTTP 401): The media server did not accept '
              'this session. Check server logs/configuration without exposing tokens.',
        503 =>
          'AUTH SERVICE UNAVAILABLE (HTTP 503): The server could not verify '
              'the token with Supabase JWKS. Check laptop internet connectivity.',
        400 || 413 || 415 =>
          'The server received the request but rejected the test metadata '
              '(HTTP ${response.statusCode}). No file was uploaded.',
        _ =>
          'Media server responded with HTTP ${response.statusCode}. '
              'No file was uploaded.',
      };

      if (!mounted) return;
      setState(() {
        _mediaTestResult = result;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _mediaTestResult =
            'Timed out contacting the local media server. Confirm the server '
            'is running on port 8001 and the USB bridge is active.';
      });
    } on SocketException {
      if (!mounted) return;
      setState(() {
        _mediaTestResult =
            'Could not connect to the local media server. Confirm port 8001 '
            'and the USB bridge are active.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mediaTestResult =
            'The diagnostic failed unexpectedly. No token or error details '
            'were displayed; check the local server and try again.';
      });
    } finally {
      client.close(force: true);
      if (mounted) {
        setState(() {
          _testingMedia = false;
        });
      }
    }
  }

  void _finishAuthentication() {
    if (!mounted) return;
    setState(() {
      busy = false;
      message = '';
    });

    final callback = widget.onAuthenticated;
    if (callback != null) {
      callback();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
      _sessionDiagnostic = '';
    });

    try {
      if (register) {
        await cineRepo.signUp(email.text.trim(), password.text);
        // Supabase projects may require email confirmation after registration.
        // Do not treat sign-up without an authenticated session as login.
        if (Supabase.instance.client.auth.currentSession == null) {
          if (mounted) {
            setState(() {
              message =
                  'Check your email to confirm your account, then sign in.';
              busy = false;
            });
          }
          return;
        }
      } else {
        await cineRepo.signIn(email.text.trim(), password.text);
      }
      _finishAuthentication();
    } catch (e) {
      if (mounted) {
        setState(() {
          message = e.toString();
          busy = false;
        });
      }
    }
  }

  Future<void> signInWithGoogle() async {
    if (busy) return;

    setState(() {
      busy = true;
      message = '';
      _sessionDiagnostic = '';
    });
    _waitingForGoogle = true;

    try {
      final launched = await cineRepo.signInWithGoogle();
      if (!launched) {
        throw StateError('Could not open Google sign-in.');
      }
      // OAuth completion is handled by the auth-state listener above.
    } catch (e) {
      _waitingForGoogle = false;
      if (mounted) {
        setState(() {
          busy = false;
          message = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('auth.sign_in', 'Sign in'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              decoration: InputDecoration(
                labelText: l10n.text('auth.email', 'Email / Username'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: l10n.text('auth.password', 'Password'),
              ),
              onSubmitted: (_) {
                if (!busy) submit();
              },
            ),
            const SizedBox(height: 16),
            if (message.isNotEmpty)
              Text(message, style: const TextStyle(color: Colors.redAccent)),
            OutlinedButton.icon(
              onPressed: busy ? null : signInWithGoogle,
              icon: const Icon(Icons.g_mobiledata, size: 28),
              label: Text('Google · ${l10n.text('auth.sign_in', 'Sign in')}'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(
                busy
                    ? l10n.text('auth.please_wait', 'Please wait')
                    : register
                        ? l10n.text('auth.create_account', 'Create account')
                        : l10n.text('auth.sign_in', 'Sign in'),
              ),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                        register = !register;
                        _sessionDiagnostic = '';
                      }),
              child: Text(
                register
                    ? l10n.text(
                        'auth.already_have_account',
                        'Already have an account? Sign in',
                      )
                    : l10n.text(
                        'auth.switch_to_sign_in',
                        'Create account',
                      ),
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            Text(
              'Developer diagnostic',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            const Text(
              'Checks whether a Supabase session exists. '
              'It never displays your access or refresh token.',
            ),
            OutlinedButton.icon(
              onPressed: Supabase.instance.isInitialized
                  ? _checkSessionLocally
                  : null,
              icon: const Icon(Icons.verified_user_outlined),
              label: const Text('Check Supabase session'),
            ),
            if (_sessionDiagnostic.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(
                _sessionDiagnostic,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: (!Supabase.instance.isInitialized || _testingMedia)
                  ? null
                  : _testMediaServerAuthentication,
              icon: _testingMedia
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_done_outlined),
              label: Text(
                _testingMedia
                    ? 'Testing media authentication…'
                    : 'Test media server authentication',
              ),
            ),
            if (_mediaTestResult.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_mediaTestResult),
            ],
          ],
        ),
      ),
    );
  }
}
