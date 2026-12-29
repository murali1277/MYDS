import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cine_connect/widgets/cine_connect_message_box.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:cine_connect/widgets/cine_connect_app_header.dart';

import '../features/updates/google_drive_version_check.dart';

/// Shows the installed build and the latest release published in Google Drive.
///
/// Version.txt must contain a value such as `V1`, `V2`, etc. The number maps
/// to Android's build number/versionCode (the value after `+` in pubspec.yaml).
class AppDetailsScreen extends StatefulWidget {
  const AppDetailsScreen({
    super.key,
    this.onNotifications,
    this.onChangeLanguage,
    this.onOpenMessages,
    this.onSignOut,
  });

  /// Preserve the same menu actions as the page that opened App Details.
  final VoidCallback? onNotifications;
  final VoidCallback? onChangeLanguage;
  final VoidCallback? onOpenMessages;
  final VoidCallback? onSignOut;

  @override
  State<AppDetailsScreen> createState() => _AppDetailsScreenState();
}

class _AppDetailsScreenState extends State<AppDetailsScreen> {
  // These are the two public Google Drive file IDs already configured in the
  // original AppDetailsScreen. Both files must be shared as "Anyone with link".
  static const String _apkFileId = '18CDb9yBOrh-CVAYD8vsCE5-jNOz71ERu';

  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  String _installedVersion = 'Reading…';
  String _latestVersion = 'Checking…';
  String _statusMessage = '';
  bool _loading = true;
  bool _busy = false;
  double? _downloadProgress;

  @override
  void initState() {
    super.initState();
    _checkVersionsOnOpen();
  }

  Future<void> _checkVersionsOnOpen() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final installed = GoogleDriveVersionCheck.installedReleaseLabel(packageInfo);
      if (mounted) {
        setState(() => _installedVersion = installed);
      }

      final latest = await GoogleDriveVersionCheck.fetchLatestVersion();
      if (!mounted) return;

      setState(() {
        _latestVersion = latest;
        _loading = false;
        _statusMessage = installed == latest
            ? 'You are using the latest version.'
            : 'A new version is available.';
      });
    } catch (error) {
      debugPrint('App details version check failed: ${error.runtimeType}');
      if (!mounted) return;
      setState(() {
        _installedVersion = _installedVersion == 'Reading…'
            ? 'Unavailable'
            : _installedVersion;
        _latestVersion = 'Unavailable';
        _loading = false;
        _statusMessage =
            'Could not read Version.txt. Check your internet connection and tap Update Version to retry.';
      });
    }
  }

  Future<http.StreamedResponse> _openDriveApkDownload(
    http.Client client,
  ) async {
    final initialUri = Uri.https('drive.google.com', '/uc', {
      'export': 'download',
      'id': _apkFileId,
    });

    final initialRequest = http.Request('GET', initialUri)
      ..headers.addAll({'User-Agent': _userAgent});
    final initialResponse = await client
        .send(initialRequest)
        .timeout(const Duration(seconds: 30));

    if (initialResponse.statusCode != 200) {
      await initialResponse.stream.drain<void>();
      throw HttpException(
        'Google Drive APK request failed (HTTP ${initialResponse.statusCode}).',
        uri: initialUri,
      );
    }

    final initialContentType =
        (initialResponse.headers['content-type'] ?? '').toLowerCase();
    if (!initialContentType.contains('text/html')) {
      return initialResponse;
    }

    // Large public Drive files may first return a small confirmation page.
    final html = await initialResponse.stream
        .bytesToString()
        .timeout(const Duration(seconds: 20));
    final confirmMatch = RegExp(
      r"""(?:confirm=|name=["']confirm["']\s+value=["'])([A-Za-z0-9_-]+)""",
      caseSensitive: false,
    ).firstMatch(html);
    final actionMatch = RegExp(
      r"""action=["']([^"']+)["']""",
      caseSensitive: false,
    ).firstMatch(html);

    final actionText = (actionMatch?.group(1) ??
            'https://drive.usercontent.google.com/download')
        .replaceAll('&amp;', '&');
    final actionUri = Uri.parse(actionText);
    final query = <String, String>{
      ...actionUri.queryParameters,
      'id': _apkFileId,
      'export': 'download',
      'confirm': confirmMatch?.group(1) ?? 't',
    };

    final retryRequest = http.Request(
      'GET',
      actionUri.replace(queryParameters: query),
    )..headers.addAll({'User-Agent': _userAgent});
    final retryResponse = await client
        .send(retryRequest)
        .timeout(const Duration(seconds: 60));

    if (retryResponse.statusCode != 200) {
      await retryResponse.stream.drain<void>();
      throw HttpException(
        'Google Drive could not provide the APK (HTTP ${retryResponse.statusCode}).',
      );
    }

    final retryContentType =
        (retryResponse.headers['content-type'] ?? '').toLowerCase();
    if (retryContentType.contains('text/html')) {
      await retryResponse.stream.drain<void>();
      throw const FormatException(
        'Google Drive returned an HTML confirmation page instead of the APK. '
        'Check that the APK is shared as Anyone with the link and can be downloaded.',
      );
    }
    return retryResponse;
  }

  Future<File> _downloadApk() async {
    final client = http.Client();
    File? partialFile;
    IOSink? sink;

    try {
      final response = await _openDriveApkDownload(client);
      final contentType =
          (response.headers['content-type'] ?? '').toLowerCase();
      if (contentType.contains('text/html')) {
        await response.stream.drain<void>();
        throw const FormatException(
          'Google Drive returned a web page, not an APK file.',
        );
      }

      final tempDirectory = await getTemporaryDirectory();
      partialFile = File(
        '${tempDirectory.path}/cine_connect_update.apk.part',
      );
      final finalFile = File(
        '${tempDirectory.path}/cine_connect_update.apk',
      );

      if (await partialFile.exists()) await partialFile.delete();
      if (await finalFile.exists()) await finalFile.delete();

      sink = partialFile.openWrite();
      final expectedLength = response.contentLength;
      var received = 0;
      final firstBytes = <int>[];

      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 60),
      )) {
        if (!mounted) throw StateError('Update screen was closed.');
        if (firstBytes.length < 4) {
          firstBytes.addAll(chunk.take(4 - firstBytes.length));
        }

        received += chunk.length;
        if (received > 500 * 1024 * 1024) {
          throw StateError('The APK download is larger than the 500 MB limit.');
        }
        sink.add(chunk);

        if (mounted) {
          setState(() {
            _downloadProgress = expectedLength != null && expectedLength > 0
                ? (received / expectedLength).clamp(0.0, 1.0)
                : null;
            _statusMessage = expectedLength != null && expectedLength > 0
                ? 'Downloading latest APK… ${(received / expectedLength * 100).toStringAsFixed(0)}%'
                : 'Downloading latest APK… ${(received / 1048576).toStringAsFixed(1)} MB';
          });
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      // APK files are ZIP containers. This rejects Drive login/confirmation
      // pages accidentally saved with an .apk extension.
      final isZip = firstBytes.length >= 4 &&
          firstBytes[0] == 0x50 &&
          firstBytes[1] == 0x4b &&
          firstBytes[2] == 0x03 &&
          firstBytes[3] == 0x04;
      if (!isZip || received < 1024 * 1024) {
        throw const FormatException(
          'The downloaded file does not look like a valid APK.',
        );
      }

      return await partialFile.rename(finalFile.path);
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (partialFile != null && await partialFile.exists()) {
          await partialFile.delete();
        }
      } catch (_) {}
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> _updateVersion() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _downloadProgress = null;
      _statusMessage = 'Checking Version.txt…';
    });

    try {
      if (!Platform.isAndroid) {
        throw UnsupportedError(
          'APK installation is available only on Android devices.',
        );
      }

      final packageInfo = await PackageInfo.fromPlatform();
      final installed = GoogleDriveVersionCheck.installedReleaseLabel(packageInfo);
      final latest = await GoogleDriveVersionCheck.fetchLatestVersion();

      if (!mounted) return;
      setState(() {
        _installedVersion = installed;
        _latestVersion = latest;
      });

      // Compare every time the user taps Update Version. Do not download when
      // Version.txt and the installed Android build number are identical.
      if (installed == latest) {
        setState(() {
          _statusMessage = 'You are already using the latest version.';
        });
        CineConnectMessageBox.show(context, message: 'Cine Connect is up to date.', type: CineConnectMessageType.success);
        return;
      }

      setState(() {
        _statusMessage = 'Latest version found. Preparing APK download…';
        _downloadProgress = 0;
      });
      final apkFile = await _downloadApk();

      if (!mounted) return;
      setState(() {
        _downloadProgress = 1;
        _statusMessage = 'Download complete. Opening Android installer…';
      });

      final result = await OpenFilex.open(
        apkFile.path,
        type: 'application/vnd.android.package-archive',
      );

      if (!mounted) return;
      if (result.type == ResultType.done) {
        setState(() {
          _statusMessage =
              'Android installer opened. Confirm the update on your device.';
        });
      } else {
        setState(() {
          _statusMessage =
              'Could not open the installer. Allow "Install unknown apps" for Cine Connect, then tap Update Version again.';
        });
        CineConnectMessageBox.show(context, message: 'The installer could not be opened. Allow "Install unknown apps" for Cine Connect, then try again.', type: CineConnectMessageType.warning, duration: const Duration(seconds: 8));
      }
    } catch (error) {
      debugPrint('Cine Connect APK update failed: ${error.runtimeType}');
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Unable to update Cine Connect. Please try again.';
        _downloadProgress = null;
      });
      CineConnectMessageBox.show(context, message: 'Unable to update Cine Connect. Please check your connection and try again.', type: CineConnectMessageType.error, duration: const Duration(seconds: 8));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09080E),
      appBar: CineConnectAppHeader(
        onBack: () => Navigator.of(context).pop(),
        onNotifications: widget.onNotifications,
        onChangeLanguage: widget.onChangeLanguage,
        onOpenMessages: widget.onOpenMessages,
        onSignOut: widget.onSignOut,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'App Name: Cine Connect',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Installed Version: $_installedVersion',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                const Text(
                  '----------****----------',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Latest Version : $_latestVersion',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                if (_statusMessage.isNotEmpty)
                  Text(
                    _statusMessage,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                    textAlign: TextAlign.center,
                  ),
                if (_busy && _downloadProgress != null) ...[
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 240,
                    child: LinearProgressIndicator(
                      value: _downloadProgress,
                      backgroundColor: Colors.white12,
                      color: const Color(0xFFE56A18),
                      minHeight: 6,
                    ),
                  ),
                ] else if (_busy && _statusMessage.contains('Downloading')) ...[
                  const SizedBox(height: 18),
                  const SizedBox(
                    width: 240,
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.white12,
                      color: Color(0xFFE56A18),
                      minHeight: 6,
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                OutlinedButton(
                  onPressed: (_loading || _busy) ? null : _updateVersion,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 36,
                      vertical: 14,
                    ),
                    side: BorderSide(
                      color: (_loading || _busy)
                          ? Colors.grey.shade800
                          : const Color(0xFFE56A18),
                      width: 1.8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _busy ? 'Checking / Updating…' : 'Update Version',
                    style: TextStyle(
                      color: (_loading || _busy)
                          ? Colors.grey.shade600
                          : const Color(0xFFE56A18),
                      fontSize: 15,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
