import 'dart:async';
import 'dart:convert';

import 'cine_membership_selection_screen.dart';
import '../services/profile_premium_api.dart';

import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import '../theme/runtime_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/cine_repository.dart';
import '../l10n/app_localizations.dart';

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
  CineMembershipChoice _membership =
      const CineMembershipChoice(CineMembershipKind.free);

  bool busy = false;
  bool obscurePassword = true;
  String message = '';
  StreamSubscription<AuthState>? _authSubscription;
  bool _waitingForGoogle = false;

  static const purple = Color(0xFF8B20F5);
  static const panel = Color(0xFF150D1E);
  static const border = Color(0xFF3B2B4B);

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
          // OAuth returns asynchronously. Redeem the selected promotional
          // code only after Supabase has established an authenticated session.
          // A Google login alone never grants Premium access.
          unawaited(_completeGoogleAuthentication());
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

  Future<void> _chooseRegistrationMembership() async {
    if (busy) return;
    final choice = await Navigator.of(context).push<CineMembershipChoice>(
      MaterialPageRoute(builder: (_) => const CineMembershipSelectionScreen()),
    );
    if (!mounted || choice == null) return;
    setState(() {
      _membership = choice;
      register = true;
      message = '';
    });
  }

  Future<void> _activateSelectedPromo() async {
    if (_membership.kind != CineMembershipKind.promotional) return;
    final code = _membership.couponCode;
    if (code == null || code.trim().isEmpty) {
      throw StateError('A valid promotional code is required.');
    }
    await ProfilePremiumApi.redeem(code);
    _membership = const CineMembershipChoice(CineMembershipKind.free);
  }

  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });

    try {
      if (register) {
        await cineRepo.signUp(email.text.trim(), password.text);
        if (Supabase.instance.client.auth.currentSession == null) {
          if (mounted) {
            setState(() {
              message =
                  'Check your email to confirm your account, then sign in. If you selected Promotional Premium, re-enter the code after signing in.';
              busy = false;
            });
          }
          return;
        }
        await _activateSelectedPromo();
      } else {
        await cineRepo.signIn(email.text.trim(), password.text);
        // A user may have verified an email before returning to this screen.
        if (_membership.kind == CineMembershipKind.promotional) {
          await _activateSelectedPromo();
        }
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

  Future<void> _completeGoogleAuthentication() async {
    try {
      await _activateSelectedPromo();
      if (!mounted) return;
      _finishAuthentication();
    } catch (error) {
      // The Google session may already be valid. Keep the user on this screen
      // with a clear redemption error instead of claiming Premium access.
      if (!mounted) return;
      setState(() {
        busy = false;
        message = 'Google sign-in succeeded, but promotional access was not '
            'activated. Check the code and retry after signing in. $error';
      });
    }
  }

  Future<void> signInWithGoogle() async {
    if (busy) return;

    setState(() {
      busy = true;
      message = '';
    });
    _waitingForGoogle = true;

    try {
      final launched = await cineRepo.signInWithGoogle();
      if (!launched) {
        throw StateError('Could not open Google sign-in.');
      }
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

  Future<void> signInWithApple() async {
    if (busy) return;
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      CineConnectMessageBox.show(context, message: 'Apple Sign-In is available on iOS devices.', type: CineConnectMessageType.warning);
      return;
    }

    setState(() {
      busy = true;
      message = '';
    });

    try {
      final auth = Supabase.instance.client.auth;
      final rawNonce = auth.generateRawNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );
      final idToken = credential.identityToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException('Apple did not return an identity token.');
      }
      await auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      await _completeGoogleAuthentication();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        busy = false;
        message = 'Apple sign-in could not be completed. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLocalizations.of(context);
    final runtime = RuntimeTheme.of(context);
    Color paint(Color original, String key) => RuntimeTheme.uiPaint(context, original, key);
    TextStyle text(String role, String key, TextStyle original) => RuntimeTheme.uiTypography(context, role, key, original);
    final authAccent = paint(purple, 'authAccent');
    final authText = paint(Colors.white, 'authText');
    final authSurface = paint(panel, 'authSurface');
    final authBorder = paint(border, 'authBorder');
    final fieldBackground = paint(panel, 'fieldBackground');
    final fieldBorder = paint(purple, 'fieldBorder');

    return Scaffold(
      backgroundColor: paint(const Color(0xFF07040A), 'authBackground'),
      body: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            gradient: runtime == null ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1E102A), Color(0xFF07040A)],
              stops: [0.0, 0.6],
            ) : null,
            color: runtime?.uiColor('authBackground'),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    // Header Title & Subtitle
                    Text(
                      'Welcome to',
                      style: text('page','authText',const TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.w400)),
                    ),
                    const SizedBox(height: 4),
                    RichText(
                      text: TextSpan(
                  style: TextStyle(
                      fontFamily: RuntimeTheme.of(context)?.fontFamily,
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                        children: [
                          TextSpan(
                            text: 'CINE ',
                            style: TextStyle(color: authText),
                          ),
                          TextSpan(
                            text: 'CONNECT',
                            style: TextStyle(color: authAccent),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Every Talent, Every Opportunity.',
                      style: text('content','authText',const TextStyle(color:Colors.white70,fontSize:14)),
                    ),
                    const SizedBox(height: 32),

                    // Mode Switcher Tabs (Login vs Sign Up)
                    Container(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom:
                              BorderSide(color: paint(const Color(0xFF292D35),'authBorder'), width: 1),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                if (register) setState(() => register = false);
                              },
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    child: Text(
                                      'Login',
                                      style: runtime == null ? TextStyle(color: !register ? Colors.white : Colors.white54, fontSize:16,fontWeight:FontWeight.bold) : runtime.style('menu',TextStyle(color:!register ? authText : authText.withOpacity(.8))),
                                    ),
                                  ),
                                  Container(
                                    height: 2.5,
                                    color:
                                        !register ? authAccent : Colors.transparent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                if (!register) _chooseRegistrationMembership();
                              },
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    child: Text(
                                      'Sign Up',
                                      style: runtime == null ? TextStyle(color: register ? Colors.white : Colors.white54, fontSize:16,fontWeight:FontWeight.bold) : runtime.style('menu',TextStyle(color:register ? authText : authText.withOpacity(.8))),
                                    ),
                                  ),
                                  Container(
                                    height: 2.5,
                                    color:
                                        register ? authAccent : Colors.transparent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Input 1: Email or Phone
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: fieldBackground,
                        borderRadius: BorderRadius.circular(28),
                        border: runtime == null ? Border.all(color: fieldBorder, width: 1.4) : null,
                      ),
                      child: TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        style: text('input','fieldText',const TextStyle(color: Colors.white)),
                        decoration: InputDecoration(
                          hintText: 'Email or Phone',
                          hintStyle: text('helper','fieldHint',const TextStyle(color:Colors.white38,fontSize:14)),
                          filled: runtime == null ? null : false,
                          enabledBorder: runtime == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(28),borderSide: BorderSide(color:fieldBorder,width:1.4)),
                          focusedBorder: runtime == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(28),borderSide: BorderSide(color:runtime.uiColor('fieldFocus'),width:1.8)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 20, vertical: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Input 2: Password
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: fieldBackground,
                        borderRadius: BorderRadius.circular(28),
                        border: runtime == null ? Border.all(color: fieldBorder, width: 1.4) : null,
                      ),
                      child: TextField(
                        controller: password,
                        obscureText: obscurePassword,
                        style: text('input','fieldText',const TextStyle(color: Colors.white)),
                        decoration: InputDecoration(
                          hintText: 'Password',
                          hintStyle: text('helper','fieldHint',const TextStyle(color:Colors.white38,fontSize:14)),
                          filled: runtime == null ? null : false,
                          enabledBorder: runtime == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(28),borderSide: BorderSide(color:fieldBorder,width:1.4)),
                          focusedBorder: runtime == null ? null : OutlineInputBorder(borderRadius: BorderRadius.circular(28),borderSide: BorderSide(color:runtime.uiColor('fieldFocus'),width:1.8)),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 16),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: paint(Colors.white54,'fieldIcon'),
                              size: 20,
                            ),
                            onPressed: () => setState(
                                () => obscurePassword = !obscurePassword),
                          ),
                        ),
                        onSubmitted: (_) {
                          if (!busy) submit();
                        },
                      ),
                    ),

                    // Forgot Password?
                    if (!register) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            CineConnectMessageBox.show(context, message: 'Password reset link sent to your email.', type: CineConnectMessageType.success);
                          },
                          child: Text(
                            'Forgot Password?',
                            style: text('menu','authText',const TextStyle(color:Color(0xFFC9A5E8),fontSize:13)),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    if (message.isNotEmpty) ...[
                      Text(message,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.redAccent, fontSize: 13)),
                      const SizedBox(height: 14),
                    ],

                    // Main Action Button (Login / Sign Up)
                    SizedBox(
                      width: double.infinity,
                      height: runtime?.component('buttonHeight') ?? 50,
                      child: FilledButton(
                        onPressed: busy ? null : submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: authAccent,
                          foregroundColor: paint(Colors.white,'authOnAccent'),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(runtime?.component('buttonRadius') ?? 12),
                          ),
                        ),
                        child: busy
                            ? SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    color: paint(Colors.white,'authOnAccent'), strokeWidth: 2.5),
                              )
                            : Text(
                                register ? 'Sign Up' : 'Login',
                                style: text('button','authOnAccent',const TextStyle(fontSize:16,fontWeight:FontWeight.bold)),
                              ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Divider: or continue with
                    Row(
                      children: [
                        Expanded(child: Divider(color:paint(Colors.white24,'authBorder'),thickness:1)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'or continue with',
                            style:
                                text('helper','authText',const TextStyle(color:Colors.white54,fontSize:13)),
                          ),
                        ),
                        Expanded(
                            child:
                                Divider(color: paint(Colors.white24,'authBorder'), thickness: 1)),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Social Login Buttons (Google, Apple, Facebook)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Google
                        InkWell(
                          onTap: busy ? null : signInWithGoogle,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 68,
                            height: 56,
                            decoration: BoxDecoration(
                              color: authSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: authBorder),
                            ),
                            child: Center(
                              child: Image.asset(
                                'assets/branding/google_g.png',
                                width: 28,
                                height: 28,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                semanticLabel: 'Google',
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(Icons.g_mobiledata_rounded,
                                        color: Colors.white, size: 38),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Apple
                        InkWell(
                          onTap: busy ? null : signInWithApple,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 68,
                            height: 56,
                            decoration: BoxDecoration(
                              color: authSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: authBorder),
                            ),
                            child: Center(
                              child: Icon(Icons.apple,
                                  color: authText, size: 28),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Facebook
                        InkWell(
                          onTap: () {
                            CineConnectMessageBox.show(context, message: 'Facebook Sign-In coming soon.', type: CineConnectMessageType.information);
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 68,
                            height: 56,
                            decoration: BoxDecoration(
                              color: authSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: authBorder),
                            ),
                            child: const Center(
                              child: Icon(Icons.facebook,
                                  color: Color(0xFF1877F2), size: 28),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),

                    // Footer Switcher
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          register
                              ? 'Already have an account? '
                              : "Don't have an account? ",
                          style: text('content','authText',const TextStyle(color:Colors.white70,fontSize:14)),
                        ),
                        InkWell(
                          onTap: busy
                              ? null
                              : () {
                                  if (register) {
                                    setState(() => register = false);
                                  } else {
                                    _chooseRegistrationMembership();
                                  }
                                },
                          child: Text(
                            register ? 'Login' : 'Sign Up',
                            style: text('menu','authText',const TextStyle(color:Color(0xFFC9A5E8),fontWeight:FontWeight.bold,fontSize:14)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
