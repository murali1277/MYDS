import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config/secure_config.dart';
import 'data/cine_repository.dart';
import 'theme/runtime_theme.dart';
import 'services/fcm_push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const envUrl = String.fromEnvironment('SUPABASE_URL');
  const envKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  final url = envUrl.isNotEmpty ? envUrl : SecureConfig.supabaseUrl;
  final key = envKey.isNotEmpty ? envKey : SecureConfig.supabasePublishableKey;

  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(
      url: url,
      publishableKey: key,
    );
    // Public media URLs are built synchronously by several image/video
    // widgets, so resolve the current tunnel before the first screen renders.
    try {
      await cineRepo.getMediaApiBaseUrl().timeout(const Duration(seconds: 5));
    } catch (_) {
      // The repository retains the runtime/local endpoint fallback.
    }
  } else {
    debugPrint('CINE_CONNECT_CONFIG_MISSING');
  }

  // Seed the first Flutter frame with the last accepted theme. On a fresh
  // install, try the bounded cloud loader before presenting the welcome UI.
  final initialTheme = await RuntimeTheme.loadCached() ?? await RuntimeTheme.load();
  runApp(CineConnectApp(initialRuntimeTheme: initialTheme));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (Supabase.instance.isInitialized) {
      unawaited(_refreshExistingSession());
      unawaited(FcmPushService.instance.initialize());
    }
  });
}

Future<void> _refreshExistingSession() async {
  final auth = Supabase.instance.client.auth;

  try {
    final session = auth.currentSession;
    if (session == null) {
      debugPrint('CINE_CONNECT_REFRESH=NO_ACTIVE_SESSION');
      return;
    }

    final response = await auth.refreshSession();
    final refreshedSession = response.session;
    if (refreshedSession != null && refreshedSession.accessToken.isNotEmpty) {
      debugPrint('CINE_CONNECT_REFRESH=SUCCESS');
    } else {
      debugPrint('CINE_CONNECT_REFRESH=NO_SESSION_RETURNED');
    }
  } on AuthException catch (e) {
    debugPrint('CINE_CONNECT_REFRESH_FAILED=${e.message}');
  } catch (e) {
    debugPrint('CINE_CONNECT_REFRESH_FAILED=${e.runtimeType}');
  }
}
