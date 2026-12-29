import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme/runtime_theme.dart';
import 'data/cine_repository.dart';
import 'data/languages.dart';
import 'l10n/app_localizations.dart';
import 'screens/language_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/post_login_gate.dart';
import 'features/home/cinematic_media_loader.dart';
import 'features/updates/internal_updates.dart';
import 'features/updates/version_reporting.dart';
import 'features/updates/google_drive_version_check.dart';
import 'screens/app_details_screen.dart';

class CineConnectApp extends StatefulWidget {
  const CineConnectApp({super.key, this.initialRuntimeTheme});

  final RuntimeTheme? initialRuntimeTheme;

  @override
  State<CineConnectApp> createState() => _CineConnectAppState();
}

class _CineConnectAppState extends State<CineConnectApp> with WidgetsBindingObserver {
  RuntimeTheme? _runtimeTheme;
  Timer? _themeRefreshTimer;
  bool _themeLoading = false;
  Future<void> _loadRuntimeTheme() async {
    if (_themeLoading) return;
    _themeLoading = true;
    try {
      final theme = await RuntimeTheme.load();
      if (mounted && _runtimeTheme?.config.toString() != theme?.config.toString()) setState(() => _runtimeTheme = theme);
    } finally { _themeLoading = false; }
  }
  final _internalUpdates = InternalUpdates();
  final _versionReporting = VersionReporting();
  GlobalKey<NavigatorState> _updateNavigator = GlobalKey<NavigatorState>();
  Timer? _updateCheckTimer;
  Timer? _startupDriveUpdateTimer;
  bool _startupDriveUpdatePromptOpen = false;

  void _scheduleUpdateCheck() {
    if (_authenticatedThisLaunch) unawaited(_versionReporting.report());
    if (!_internalUpdates.supported || !_authenticatedThisLaunch) return;
    _updateCheckTimer?.cancel();
    _updateCheckTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && _authenticatedThisLaunch) unawaited(_internalUpdates.check(_updateNavigator));
    });
  }

  /// Checks the public Google Drive Version.txt once on every cold app launch.
  /// If it differs from this installation's Android build number, open the
  /// existing App Details screen so the user can review and install the APK.
  /// A network failure never blocks the normal app flow.
  void _scheduleStartupDriveUpdateCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startupDriveUpdateTimer?.cancel();
      _startupDriveUpdateTimer = Timer(const Duration(seconds: 1), () {
        unawaited(_checkStartupDriveUpdate());
      });
    });
  }

  Future<void> _checkStartupDriveUpdate() async {
    if (!mounted || kIsWeb || defaultTargetPlatform != TargetPlatform.android ||
        _startupDriveUpdatePromptOpen) {
      return;
    }

    _startupDriveUpdatePromptOpen = true;
    try {
      final updateAvailable = await GoogleDriveVersionCheck
          .hasUpdateAvailable()
          .timeout(const Duration(seconds: 25));
      if (!updateAvailable || !mounted) return;

      final navigator = _updateNavigator.currentState;
      if (navigator == null || !navigator.mounted) return;

      await navigator.push<void>(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/app-details-update'),
          builder: (_) => const AppDetailsScreen(),
        ),
      );
    } catch (error) {
      debugPrint('Startup Google Drive update check failed: ${error.runtimeType}');
      // Do not block login, language selection, or Home while offline.
    } finally {
      _startupDriveUpdatePromptOpen = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleUpdateCheck();
      if (RuntimeTheme.enabled) unawaited(_loadRuntimeTheme());
    }
  }

  @override
  void dispose() {
    _themeRefreshTimer?.cancel();
    _updateCheckTimer?.cancel();
    _startupDriveUpdateTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  static const _preferenceKey = 'cine_connect_language_code';

  static final Set<String> _supportedLanguageCodes =
      supportedLanguages.map((item) => item.code).toSet();

  Key _appKey = UniqueKey();
  String? language;
  bool _restoringLanguage = true;

  // Intentionally starts false on every app launch. Supabase may restore an
  // old session, but the user must still see the sign-in screen for this launch.
  bool _authenticatedThisLaunch = false;

  @override
  void initState() {
    super.initState();
    _runtimeTheme = widget.initialRuntimeTheme;
    WidgetsBinding.instance.addObserver(this);
    _restoreLanguage();
    _scheduleStartupDriveUpdateCheck();
    if (RuntimeTheme.enabled) {
      unawaited(_loadRuntimeTheme());
      _themeRefreshTimer = Timer.periodic(const Duration(seconds: 60), (_) {
        if (mounted && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) unawaited(_loadRuntimeTheme());
      });
    }
  }

  Future<void> _restoreLanguage() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(_preferenceKey);

      if (!mounted) return;
      setState(() {
        language = _supportedLanguageCodes.contains(saved) ? saved : null;
        _restoringLanguage = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        language = null;
        _restoringLanguage = false;
      });
    }
  }

  Future<void> _selectLanguage(String code) async {
    if (!_supportedLanguageCodes.contains(code)) return;

    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_preferenceKey, code);

    if (!mounted) return;
    setState(() {
      language = code;
    });
  }

  bool _changingLanguage = false;

  Future<void> _changeLanguage() async {
    setState(() => _changingLanguage = true);
  }

  void _onAuthenticated() {
    CineRepository.clearMediaTicket();
    final selectedLanguage = language;

    // Save the preference to the authenticated Supabase user's user metadata.
    // Local storage remains the source used before sign-in on this device.
    if (selectedLanguage != null && Supabase.instance.isInitialized) {
      unawaited(_saveLanguageToUser(selectedLanguage));
    }

    if (!mounted) return;
    setState(() {
      _authenticatedThisLaunch = true;
    });
    _scheduleUpdateCheck();
  }

  bool _ccSigningOut = false;
  String? _ccSignOutNotice;

  Future<void> _signOut() async {
    if (_ccSigningOut || !mounted) return;
    setState(() {
      _ccSigningOut = true;
      _ccSignOutNotice = null;
    });
    String notice;
    try {
      await _ccOriginalSignOut();
      final cleared = !Supabase.instance.isInitialized ||
          Supabase.instance.client.auth.currentSession == null;
      notice = cleared
          ? 'See you on the next take! You have been signed out.'
          : 'Session closure could not be confirmed. Please try signing out again if needed.';
    } catch (_) {
      notice = 'Unable to complete sign out. Please try again.';
    } finally {
      if (mounted) setState(() => _ccSigningOut = false);
    }
    if (!mounted) return;
    setState(() => _ccSignOutNotice = notice);
    Future<void>.delayed(const Duration(seconds: 5), () {
      if (mounted && _ccSignOutNotice == notice) {
        setState(() => _ccSignOutNotice = null);
      }
    });
  }

  Future<void> _ccOriginalSignOut() async {
    _updateCheckTimer?.cancel();
    _internalUpdates.reset();
    try {
      await cineRepo.signOut();
    } catch (_) {}
    CineRepository.clearMediaTicket();
    if (!mounted) return;
    setState(() {
      _authenticatedThisLaunch = false;
      _appKey = UniqueKey();
      _updateNavigator = GlobalKey<NavigatorState>();
    });
  }

  Future<void> _saveLanguageToUser(String code) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      await client.auth.updateUser(
        UserAttributes(data: {'preferred_language': code}),
      );
    } catch (error) {
      // A language-metadata failure must not block a successful login.
      debugPrint('Could not save language preference to user metadata: $error');
    }
  }

  ThemeData _themeForRuntime(ThemeData original) =>
      _runtimeTheme?.apply(original) ?? original;

  @override
  Widget build(BuildContext context) {
    final selectedLocale = Locale(language ?? 'en');

    return MaterialApp(
      builder: (context, child) => Stack(
        children: [
          if (child != null) child,
          if (_ccSigningOut) ...[
            Positioned.fill(child: ModalBarrier(dismissible: false, color: RuntimeTheme.paint(context, const Color(0xD909080E), 'background'))),
            Positioned.fill(
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Material(
                      color: RuntimeTheme.uiPaint(context, const Color(0xFF181320), 'loaderSurface'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(RuntimeTheme.radius(context, 24)),
                        side: RuntimeTheme.of(context) == null ? BorderSide.none : BorderSide(color: RuntimeTheme.uiPaint(context, Colors.transparent, 'loaderBorder')),
                      ),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 360),
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('CINE CONNECT', textAlign: TextAlign.center, style: RuntimeTheme.uiTypography(context, 'loaderTitle', 'loaderText', const TextStyle(color: Color(0xFFC184FF), fontSize: 23, fontWeight: FontWeight.bold))),
                            const SizedBox(height: 26),
                            SizedBox(width: 54, height: 54, child: CircularProgressIndicator(color: RuntimeTheme.uiPaint(context, const Color(0xFFAA58FF), 'loaderAccent'), backgroundColor: RuntimeTheme.of(context)?.uiColor('loaderTrack'), strokeWidth: 3)),
                            const SizedBox(height: 22),
                            Text('Signing you out securely...', textAlign: TextAlign.center, style: RuntimeTheme.uiTypography(context, 'loaderTitle', 'loaderText', const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600))),
                            const SizedBox(height: 12),
                            Text('Thank you for being part of the Cine Connect ecosystem.', textAlign: TextAlign.center, style: RuntimeTheme.uiTypography(context, 'loaderMessage', 'loaderText', const TextStyle(color: Color(0xFFD0C4DA), fontSize: 14))),
                            const SizedBox(height: 14),
                            Text('Every great story deserves a sequel.', textAlign: TextAlign.center, style: RuntimeTheme.uiTypography(context, 'loaderMessage', 'loaderText', const TextStyle(color: Color(0xFFC89AF4), fontStyle: FontStyle.italic))),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ] else if (_ccSignOutNotice != null)
            Positioned(
              left: 16, right: 16, top: 0,
              child: SafeArea(
                bottom: false,
                child: Material(
                  color: RuntimeTheme.paint(context, const Color(0xFF241A31), 'surface'),
                  borderRadius: BorderRadius.circular(RuntimeTheme.radius(context, 16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      Icon(Icons.info_outline, color: RuntimeTheme.paint(context, const Color(0xFFC184FF), 'primary')),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_ccSignOutNotice!, style: RuntimeTheme.typography(context, 'notification', TextStyle(color: RuntimeTheme.paint(context, Colors.white, 'text'))))),
                    ]),
                  ),
                ),
              ),
            ),
        ],
      ),
      key: _appKey,
      navigatorKey: _updateNavigator,
      title: 'CINE CONNECT',
      debugShowCheckedModeBanner: false,
      locale: selectedLocale,
      supportedLocales: supportedLanguages
          .map((item) => Locale(item.code))
          .toList(growable: false),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      onGenerateTitle: (context) => 'CINE CONNECT',
      theme: _themeForRuntime(ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF09080E),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8B20F5),
          brightness: Brightness.dark,
          primary: const Color(0xFF8B20F5),
        ),
        useMaterial3: true,
        cardTheme: CardThemeData(
          color: const Color(0xFF15121E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF181424),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: const BorderSide(color: Color(0xFF8B20F5), width: 1.4),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: const BorderSide(color: Color(0xFF8B20F5), width: 1.4),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: const BorderSide(color: Color(0xFF8B20F5), width: 1.8),
          ),
        ),
      )),
      home: _restoringLanguage
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : (language == null || _changingLanguage)
              ? LanguageScreen(
                  initialLanguageCode: language ?? 'en',
                  onSelected: (code) async {
                    await _selectLanguage(code);
                    setState(() => _changingLanguage = false);
                  },
                )
              : !_authenticatedThisLaunch
                  ? LoginScreen(onAuthenticated: _onAuthenticated)
                  : _AuthenticatedWelcomeStage(
                      languageCode: language!,
                      onChangeLanguage: _changeLanguage,
                      onSignOut: _signOut,
                    ),
    );
  }
}

/// Persistent post-auth welcome, covering account checks AND Home preloading.
/// The artwork and accepted Home UI are not modified or re-laid-out.
class _AuthenticatedWelcomeStage extends StatefulWidget {
  final String languageCode;
  final VoidCallback onChangeLanguage;
  final VoidCallback onSignOut;
  const _AuthenticatedWelcomeStage({
    required this.languageCode,
    required this.onChangeLanguage,
    required this.onSignOut,
  });

  @override
  State<_AuthenticatedWelcomeStage> createState() =>
      _AuthenticatedWelcomeStageState();
}

class _AuthenticatedWelcomeStageState extends State<_AuthenticatedWelcomeStage> {
  bool _checkingAccount = true;
  bool _postLoginComplete = false;
  bool _homePrepared = false;
  double _homeProgress = 0;
  int _assetsReady = 0;
  int _assetsTotal = 0;
  Timer? _startupFailSafe;
  late String _displayName;

  static String _nameFromAuth() {
    if (!Supabase.instance.isInitialized) return 'Cinema Professional';
    final user = Supabase.instance.client.auth.currentUser;
    final data = user?.userMetadata ?? <String, dynamic>{};
    for (final key in ['full_name', 'name', 'display_name', 'first_name']) {
      final value = (data[key] ?? '').toString().trim();
      if (value.isNotEmpty) return value;
    }
    return 'Cinema Professional';
  }

  @override
  void initState() {
    super.initState();
    _displayName = _nameFromAuth();
  }

  void _onDisplayName(String name) {
    if (!mounted || name.trim().isEmpty || name == _displayName) return;
    setState(() => _displayName = name.trim());
  }

  void _onContactDecisionNeeded() {
    if (mounted && _checkingAccount && !_postLoginComplete) {
      setState(() => _checkingAccount = false);
    }
  }

  bool _mediaAuthorizationBusy = false;
  String? _mediaAuthorizationError;
  Timer? _mediaTicketRefresh;

  Future<void> _onGateComplete() async {
    if (!mounted || _postLoginComplete || _mediaAuthorizationBusy) return;
    setState(() {
      _mediaAuthorizationBusy = true;
      _mediaAuthorizationError = null;
    });
    try {
      debugPrint('CC_AUTH_TRACE: media ticket started');
      await cineRepo.ensureMediaTicket(refresh: true);
      debugPrint('CC_AUTH_TRACE: media ticket successful');
    } catch (error) {
      final status = RegExp(r'Media authorization unavailable \((\d{3})\)')
          .firstMatch(error.toString())?.group(1);
      debugPrint(
        'CC_AUTH_TRACE: failure type=${error.runtimeType}; '
        'HTTP=${status ?? "unknown"}; '
        'signedIn=${cineRepo.signedIn}',
      );
      if (!mounted) return;
      setState(() {
        _mediaAuthorizationBusy = false;
        _mediaAuthorizationError = 'Secure media loading is unavailable.';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _postLoginComplete = true;
      _checkingAccount = false;
      _mediaAuthorizationBusy = false;
    });
    _mediaTicketRefresh = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) {
        cineRepo.ensureMediaTicket(refresh: true).catchError((Object error) {
          debugPrint('Media authorization refresh failed: $error');
        });
      }
    });
    // Never block a user indefinitely on a failed content request.
    _startupFailSafe = Timer(const Duration(seconds: 35), _onHomeReady);
  }

  void _onHomeProgress(double fraction, String phase, int done, int total) {
    if (!mounted || _homePrepared || !_postLoginComplete) return;
    setState(() {
      _homeProgress = fraction.clamp(_homeProgress, 0.99);
      _assetsReady = done;
      _assetsTotal = total;
    });
  }

  void _onHomeReady() {
    if (!mounted || _homePrepared) return;
    _startupFailSafe?.cancel();
    setState(() {
      _homePrepared = true;
      _homeProgress = 1;
    });
  }

  @override
  void dispose() {
    _startupFailSafe?.cancel();
    _mediaTicketRefresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showOverlay = _checkingAccount ||
        (_postLoginComplete && !_homePrepared);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_postLoginComplete)
          PostLoginGate(
            onContinue: _onGateComplete,
            onSignOut: widget.onSignOut,
            onWelcome: (_) {}, // The existing toast is intentionally retired.
            onDisplayName: _onDisplayName,
            onContactDecisionNeeded: _onContactDecisionNeeded,
          )
        else
          MainShell(
            languageCode: widget.languageCode,
            onChangeLanguage: widget.onChangeLanguage,
            onSignOut: widget.onSignOut,
            onHomeStartupProgress: _onHomeProgress,
            onHomeStartupReady: _onHomeReady,
          ),
        if (showOverlay)
          Positioned.fill(
            child: ColoredBox(
              color: RuntimeTheme.paint(context, const Color(0xFF09080E), 'background'),
              child: SafeArea(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  CineConnectWelcomeProgress(
                    name: _displayName,
                    indeterminate: !_postLoginComplete || _assetsTotal <= 0,
                    completed: _assetsReady,
                    total: _assetsTotal,
                    phase: !_postLoginComplete
                        ? 'Verifying your Cine Connect account...'
                        : 'Preparing Your Cinema Universe',
                  ),
                  if (_mediaAuthorizationError != null) ...[
                    const SizedBox(height: 18),
                    Text(_mediaAuthorizationError!,
                      style: RuntimeTheme.typography(context, 'error', TextStyle(color: RuntimeTheme.paint(context, Colors.white70, 'error')))),
                    TextButton(
                      onPressed: _mediaAuthorizationBusy ? null : _onGateComplete,
                      child: const Text('Retry secure media loading'),
                    ),
                  ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
