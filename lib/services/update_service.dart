import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

/// A newer release found on GitHub.
class AppUpdate {
  const AppUpdate({
    required this.currentVersion,
    required this.latestVersion,
    required this.apkUrl,
    required this.apkName,
    required this.notes,
    required this.pageUrl,
    this.sizeBytes,
  });

  final String currentVersion;
  final String latestVersion;
  final String apkUrl;
  final String apkName;
  final String notes;
  final String pageUrl;
  final int? sizeBytes;
}

/// Checks the GitHub "latest release" of the Halo repo and returns an
/// [AppUpdate] when its tag (e.g. `v1.2.0`) is newer than the installed
/// version. Release assets should be split-per-ABI APKs named like
/// `halo-v1.2.0-arm64-v8a.apk`; a universal `.apk` is used as a fallback.
class UpdateService {
  const UpdateService._();

  static const String owner = 'Enoch-Tadesse';
  static const String repo = 'Halo';
  static const String releasesPage = 'https://github.com/$owner/$repo/releases';

  /// Only Android builds can self-update from an APK.
  static bool get isSupported => !_isTest && Platform.isAndroid;

  static bool get _isTest => Platform.environment.containsKey('FLUTTER_TEST');

  static Future<String> currentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  /// Returns the update, or null when up to date / offline / no release yet.
  static Future<AppUpdate?> checkForUpdate() async {
    if (!isSupported) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final current = await currentVersion();
      final request = await client.getUrl(
        Uri.parse('https://api.github.com/repos/$owner/$repo/releases/latest'),
      );
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Halo-app');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != 200) {
        await response.drain<void>();
        return null;
      }
      final json = jsonDecode(
        await response.transform(utf8.decoder).join(),
      ) as Map<String, dynamic>;

      final tag = (json['tag_name'] as String?) ?? '';
      if (compareVersions(tag, current) <= 0) return null;

      final assets = ((json['assets'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()
          .where((a) => (a['name'] as String? ?? '').endsWith('.apk'))
          .toList();
      final asset = _pickAsset(assets);
      if (asset == null) return null;

      return AppUpdate(
        currentVersion: current,
        latestVersion: _clean(tag),
        apkUrl: asset['browser_download_url'] as String,
        apkName: asset['name'] as String,
        sizeBytes: asset['size'] as int?,
        notes: ((json['body'] as String?) ?? '').trim(),
        pageUrl: (json['html_url'] as String?) ?? releasesPage,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Map<String, dynamic>? _pickAsset(List<Map<String, dynamic>> apks) {
    if (apks.isEmpty) return null;
    final abiTag = switch (Abi.current()) {
      Abi.androidArm64 => 'arm64-v8a',
      Abi.androidArm => 'armeabi-v7a',
      Abi.androidX64 => 'x86_64',
      _ => null,
    };
    if (abiTag != null) {
      for (final a in apks) {
        if ((a['name'] as String).contains(abiTag)) return a;
      }
    }
    const abiNames = ['arm64-v8a', 'armeabi-v7a', 'x86_64'];
    for (final a in apks) {
      final name = a['name'] as String;
      if (!abiNames.any(name.contains)) return a; // universal APK
    }
    return null;
  }

  static String _clean(String v) {
    var s = v.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    final plus = s.indexOf('+');
    if (plus != -1) s = s.substring(0, plus);
    final dash = s.indexOf('-');
    if (dash != -1) s = s.substring(0, dash);
    return s;
  }

  /// Compares dotted versions (`v1.2` vs `1.10.0`). Positive when [a] > [b].
  static int compareVersions(String a, String b) {
    List<int> parts(String v) =>
        _clean(v).split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final pa = parts(a), pb = parts(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }
}
