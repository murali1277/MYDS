import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class VersionReporting {
  bool _busy = false;
  String? _lastKey;
  DateTime? _lastSuccess;

  void _log(String message) {
    debugPrint('CC_ARMS_VERSION_REPORT_$message');
  }

  Future<void> report() async {
    if (kIsWeb || _busy) return;

    if (!Supabase.instance.isInitialized) {
      _log('SKIPPED_SUPABASE_NOT_READY');
      return;
    }

    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };

    if (platform == null) return;

    final auth = Supabase.instance.client.auth;
    final session = auth.currentSession;

    if (session == null) {
      _log('SKIPPED_NO_SESSION');
      return;
    }

    _busy = true;

    try {
      final info = await PackageInfo.fromPlatform();

      final channel = platform == 'android' &&
              const bool.fromEnvironment('CC_INTERNAL_UPDATES')
          ? 'internal'
          : const String.fromEnvironment(
              'CC_RELEASE_CHANNEL',
              defaultValue: 'production',
            );

      final key =
          '${session.user.id}|$platform|$channel|${info.version}|${info.buildNumber}';

      if (_lastKey == key &&
          _lastSuccess != null &&
          DateTime.now().difference(_lastSuccess!) <
              const Duration(minutes: 15)) {
        return;
      }

      _log('STARTED');
      _log('PLATFORM=$platform');
      _log('CHANNEL=$channel');
      _log('VERSION=${info.version}');
      _log('BUILD=${info.buildNumber}');

      final prefs = await SharedPreferences.getInstance();

      var installation = prefs.getString(
        'cc_version_installation_id',
      );

      if (installation == null) {
        installation = const Uuid().v4();

        if (!await prefs.setString(
          'cc_version_installation_id',
          installation,
        )) {
          _log('INSTALLATION_ID_SAVE_FAILED');
          return;
        }
      }

      _lastKey = key;
      _lastSuccess = DateTime.now();
      _log('SUCCESS');
      return;
    } catch (error) {
      _log('ERROR_TYPE=${error.runtimeType}');
    } finally {
      _busy = false;
    }
  }
}