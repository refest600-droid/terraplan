import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.minSupportedBuild,
    required this.forceUpdate,
    required this.releaseNotes,
    required this.androidApkUrl,
    required this.webAppUrl,
  });

  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final int minSupportedBuild;
  final bool forceUpdate;
  final String releaseNotes;
  final String androidApkUrl;
  final String webAppUrl;

  bool get isUpdateAvailable => latestBuild > currentBuild;

  /// Demands an update when `forceUpdate` is set in the manifest OR when the
  /// installed build falls below `minSupportedBuild`.
  bool get isUpdateRequired =>
      isUpdateAvailable && (forceUpdate || currentBuild < minSupportedBuild);
}

class UpdateCheckService {
  UpdateCheckService({http.Client? client}) : _client = client ?? http.Client();

  static const String defaultManifestUrl =
      'https://refest600-droid.github.io/terraplan/app-version.json';
  static const String defaultApkUrl =
      'https://github.com/refest600-droid/terraplan/releases/latest/download/app-arm64-v8a-release.apk';
  static const String defaultWebUrl =
      'https://refest600-droid.github.io/terraplan/';

  final http.Client _client;

  Future<({String version, int buildNumber})> getInstalledVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final build = int.tryParse(info.buildNumber) ?? 1;
      return (version: info.version, buildNumber: build);
    } catch (_) {
      return (version: '1.0.0', buildNumber: 1);
    }
  }

  Future<AppUpdateInfo?> checkForUpdates({
    String manifestUrl = defaultManifestUrl,
  }) async {
    final installed = await getInstalledVersion();
    try {
      final uri = Uri.parse(
        '$manifestUrl?t=${DateTime.now().millisecondsSinceEpoch}',
      );
      final response = await _client
          .get(uri, headers: const {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 6));

      if (response.statusCode != 200) {
        return null;
      }

      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return null;

      return AppUpdateInfo(
        currentVersion: installed.version,
        currentBuild: installed.buildNumber,
        latestVersion: (data['latestVersion'] as String?) ?? installed.version,
        latestBuild: (data['latestBuild'] as num?)?.toInt() ?? installed.buildNumber,
        minSupportedBuild: (data['minSupportedBuild'] as num?)?.toInt() ?? 1,
        forceUpdate: (data['forceUpdate'] as bool?) ?? false,
        releaseNotes:
            (data['releaseNotes'] as String?) ??
            'A newer version of TerraPlan is ready to install.',
        androidApkUrl: (data['androidApkUrl'] as String?) ?? defaultApkUrl,
        webAppUrl: (data['webAppUrl'] as String?) ?? defaultWebUrl,
      );
    } catch (e) {
      debugPrint('Update check skipped (likely offline): $e');
      return null;
    }
  }
}
