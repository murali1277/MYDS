import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Reads the public Google Drive Version.txt and compares it with the
/// installed Android build number. A release such as V3 maps to build number 3.
class GoogleDriveVersionCheck {
  GoogleDriveVersionCheck._();

  static const String versionTxtFileId =
      '1IOlsJ-wx0xHm0D39lJ58kSNFhc_wRoUy';

  static const String _userAgent =
      'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  /// Returns true only when Version.txt was fetched and differs from the
  /// installed release. Network/format errors are allowed to reach the caller
  /// so they can be logged without interrupting normal app startup.
  static Future<bool> hasUpdateAvailable() async {
    if (!Platform.isAndroid) return false;

    final packageInfo = await PackageInfo.fromPlatform();
    final installed = installedReleaseLabel(packageInfo);
    final latest = await fetchLatestVersion();
    return installed != latest;
  }

  static String installedReleaseLabel(PackageInfo info) {
    final namedVersion = RegExp(
      r'\bV\s*(\d+)\b',
      caseSensitive: false,
    ).firstMatch(info.version);
    if (namedVersion != null) {
      return 'V${int.parse(namedVersion.group(1)!)}';
    }

    final buildNumber = int.tryParse(info.buildNumber.trim());
    if (buildNumber == null || buildNumber < 0) {
      throw StateError(
        'The installed Android build number is not a valid release number.',
      );
    }
    return 'V$buildNumber';
  }

  static String parseVersionTxt(String body) {
    final content = body.replaceFirst('\uFEFF', '').trim();
    if (content.isEmpty ||
        RegExp(r'<\s*(!doctype|html|head|body)', caseSensitive: false)
            .hasMatch(content)) {
      throw const FormatException(
        'Google Drive did not return the plain-text Version.txt file.',
      );
    }

    final versionMatch = RegExp(
      r'\bV\s*(\d+)\b',
      caseSensitive: false,
    ).firstMatch(content);
    if (versionMatch != null) {
      return 'V${int.parse(versionMatch.group(1)!)}';
    }

    final numberOnly = RegExp(r'^\s*(\d+)\s*$').firstMatch(content);
    if (numberOnly != null) {
      return 'V${int.parse(numberOnly.group(1)!)}';
    }

    throw const FormatException(
      'Version.txt must contain a release value such as V3.',
    );
  }

  static Future<String> fetchLatestVersion() async {
    final uri = Uri.https('drive.google.com', '/uc', {
      'export': 'download',
      'id': versionTxtFileId,
    });

    final response = await http
        .get(
          uri,
          headers: {
            'User-Agent': _userAgent,
            'Cache-Control': 'no-cache, no-store, max-age=0',
            'Pragma': 'no-cache',
          },
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw HttpException(
        'Version.txt request failed (HTTP ${response.statusCode}).',
        uri: uri,
      );
    }
    return parseVersionTxt(response.body);
  }
}
