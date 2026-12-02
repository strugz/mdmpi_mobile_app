import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mdmpi_mobile_app/base/utils/android_sdk.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';

/// The two APKs each release ships: the regular one (tag `v1.2.3`, marked
/// Latest) and the one for Android 11 and below (tag `v1.2.3+sms`, a
/// pre-release).
enum ReleaseBuild {
  regular('Regular build (Android 12 and newer)'),
  sms('Build for Android 11 and below');

  const ReleaseBuild(this.label);
  final String label;

  static ReleaseBuild? fromName(String? name) =>
      ReleaseBuild.values.where((b) => b.name == name).firstOrNull;

  /// Android 11 and below → SMS build; null when [sdk] is unknown.
  static ReleaseBuild? recommendedFor(int? sdk) {
    if (sdk == null) return null;
    return sdk <= BAndroidSdk.lastSmsBuildSdk ? sms : regular;
  }
}

/// A published release: its version and tag.
class AppRelease {
  const AppRelease({required this.version, required this.tag});

  final String version;
  final String tag;

  String get pageUrl => BUpdateCheck.releasePageUrl(tag);

  @override
  bool operator ==(Object other) =>
      other is AppRelease && other.version == version && other.tag == tag;

  @override
  int get hashCode => Object.hash(version, tag);

  @override
  String toString() => 'AppRelease($tag)';
}

/// Finds the newest published build on GitHub (public repo, no login).
///
/// Regular: reads the redirect of `releases/latest`, a few hundred bytes and
/// outside the API's 60-per-hour limit. SMS: pre-releases never become
/// "latest", so it lists the last few releases through the API.
class BUpdateCheck {
  BUpdateCheck({http.Client? client}) : _client = client;

  final http.Client? _client;

  static const repo = 'strugz/mdmpi_mobile_app';
  static const releasesUrl = 'https://github.com/$repo/releases';
  static const _latestUrl = '$releasesUrl/latest';
  static const _apiUrl =
      'https://api.github.com/repos/$repo/releases?per_page=10';
  static const _timeout = Duration(seconds: 10);

  static final _tagPattern = RegExp(r'^v(\d+(?:\.\d+)*)(?:\+(.+))?$');

  /// `v1.1.127%2Bsms`: GitHub writes the `+` encoded.
  static String releasePageUrl(String tag) =>
      '$releasesUrl/tag/${Uri.encodeComponent(tag)}';

  /// The version in [tag] (`v1.1.127+sms` → `1.1.127`), or null.
  static String? versionOfTag(String tag) =>
      _tagPattern.firstMatch(tag.trim())?.group(1);

  /// The suffix after `+` in [tag] (`sms`, `test`), or null.
  static String? suffixOfTag(String tag) =>
      _tagPattern.firstMatch(tag.trim())?.group(2);

  /// Compares `major.minor.patch` as numbers; a leading `v` and anything
  /// after `+` are ignored. Negative when [a] is older than [b].
  static int compareVersions(String a, String b) {
    List<int> parts(String v) {
      var s = v.trim();
      if (s.startsWith('v')) s = s.substring(1);
      s = s.split('+').first;
      return s.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    }

    final x = parts(a), y = parts(b);
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d;
    }
    return 0;
  }

  static bool isNewer(String candidate, String running) =>
      compareVersions(candidate, running) > 0;

  /// The tag in a `releases/latest` redirect, e.g.
  /// `.../releases/tag/v1.1.127` → `v1.1.127`.
  static String? tagFromLocation(String location) {
    final i = location.indexOf('/releases/tag/');
    if (i < 0) return null;
    final tag = Uri.decodeComponent(location.substring(i + 14));
    return tag.isEmpty ? null : tag;
  }

  /// The newest `v*+sms` release in a GitHub API release list, skipping
  /// drafts.
  static AppRelease? newestSms(List<dynamic> releases) {
    AppRelease? best;
    for (final r in releases) {
      if (r is! Map || r['draft'] == true) continue;
      final tag = r['tag_name'];
      if (tag is! String || suffixOfTag(tag) != 'sms') continue;
      final version = versionOfTag(tag)!;
      if (best == null || isNewer(version, best.version)) {
        best = AppRelease(version: version, tag: tag);
      }
    }
    return best;
  }

  Future<Result<AppRelease>> latest(ReleaseBuild build) async {
    final client = _client ?? http.Client();
    try {
      return build == ReleaseBuild.sms
          ? await _latestSms(client)
          : await _latestRegular(client);
    } catch (e) {
      logDebug('BUpdateCheck: ${build.name} not checked: $e');
      return Result.failure('Could not check for updates');
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<Result<AppRelease>> _latestRegular(http.Client client) async {
    final request = http.Request('GET', Uri.parse(_latestUrl))
      ..followRedirects = false;
    final response = await client.send(request).timeout(_timeout);
    await response.stream.drain<void>();
    final location = response.headers['location'];
    final tag = location == null ? null : tagFromLocation(location);
    final version = tag == null ? null : versionOfTag(tag);
    if (tag == null || version == null) {
      return Result.failure('No release found (${response.statusCode})');
    }
    return Result.success(AppRelease(version: version, tag: tag));
  }

  Future<Result<AppRelease>> _latestSms(http.Client client) async {
    final response = await client.get(Uri.parse(_apiUrl),
        headers: {'Accept': 'application/vnd.github+json'}).timeout(_timeout);
    if (response.statusCode != 200) {
      return Result.failure('No release list (${response.statusCode})');
    }
    final body = jsonDecode(response.body);
    final release = body is List ? newestSms(body) : null;
    return release == null
        ? Result.failure('No SMS build found')
        : Result.success(release);
  }
}
