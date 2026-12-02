import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mdmpi_mobile_app/base/utils/android_sdk.dart';
import 'package:mdmpi_mobile_app/base/utils/app_build_info.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';
import 'package:mdmpi_mobile_app/base/utils/update_check.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/update/update_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

typedef SdkLoader = Future<int?> Function();
typedef UrlOpener = Future<bool> Function(Uri url);

/// Tells staff when a newer APK is out: once a day over Home (after What's
/// new), and on demand from Settings → About. Android only.
///
/// Which APK a phone should take (regular or SMS) comes from the user's saved
/// choice, else from the Android version (11 and below → SMS), else the
/// dialog asks.
class UpdatePromptController extends GetxController {
  UpdatePromptController({
    GetStorage? storage,
    BUpdateCheck? check,
    BuildInfoLoader? load,
    SdkLoader? sdk,
    DateTime Function()? clock,
    UrlOpener? open,
    bool? enabled,
  })  : _storage = storage ?? GetStorage(),
        _check = check ?? BUpdateCheck(),
        _load = load ?? BAppBuildInfo.current,
        _sdk = sdk ?? BAndroidSdk.version,
        _clock = clock ?? DateTime.now,
        _open = open ?? _launch,
        enabled = enabled ?? GetPlatform.isAndroid;

  final GetStorage _storage;
  final BUpdateCheck _check;
  final BuildInfoLoader _load;
  final SdkLoader _sdk;
  final DateTime Function() _clock;
  final UrlOpener _open;

  /// False on Windows: nothing is checked or shown.
  final bool enabled;

  static const checkedKey = 'UpdateCheckedDate';
  static const buildKey = 'UpdateBuildChoice';

  final sdkInt = Rxn<int>();
  final savedBuild = Rxn<ReleaseBuild>();
  final available = Rxn<AppRelease>();
  final isChecking = false.obs;

  /// The outcome of the last manual check, for About.
  final checkMessage = RxnString();

  bool _showing = false;
  bool _sdkRead = false;
  bool _lastCheckFailed = false;

  static Future<bool> _launch(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  ReleaseBuild? get recommended => ReleaseBuild.recommendedFor(sdkInt.value);

  /// The build this phone follows: the saved choice, else the recommendation.
  ReleaseBuild? get build => savedBuild.value ?? recommended;

  /// Reads the saved choice and the Android version once.
  Future<void> loadSettings() async {
    savedBuild.value = ReleaseBuild.fromName(_storage.read<String>(buildKey));
    if (_sdkRead) return;
    _sdkRead = true;
    sdkInt.value = await _sdk();
  }

  Future<void> chooseBuild(ReleaseBuild build) async {
    savedBuild.value = build;
    await _storage.write(buildKey, build.name);
  }

  /// The newest release of this phone's build if it is newer than the
  /// running one; null when up to date or when it cannot be told.
  Future<AppRelease?> check() async {
    await loadSettings();
    final info = await _load();
    if (!info.hasVersion) return null;
    final result = await _check.latest(build ?? ReleaseBuild.regular);
    final release = result.getOrNull();
    _lastCheckFailed = release == null;
    if (release == null) {
      checkMessage.value = 'Could not check. Try again on Wi-Fi.';
      return null;
    }
    final newer =
        BUpdateCheck.isNewer(release.version, info.version) ? release : null;
    available.value = newer;
    checkMessage.value = newer == null
        ? 'You have the newest version (${info.version}).'
        : 'Version ${newer.version} is available.';
    return newer;
  }

  /// Once a day after login. A failed check is retried on the next open.
  Future<void> showIfDue() async {
    if (!enabled || _showing) return;
    final today = _dateKey(_clock());
    if (_storage.read<String>(checkedKey) == today) return;
    _showing = true;
    try {
      final release = await check();
      if (_lastCheckFailed) return;
      await _storage.write(checkedKey, today);
      if (release == null) return;
      await _prompt(release);
    } catch (e) {
      logDebug('UpdatePromptController: not shown: $e');
    } finally {
      _showing = false;
    }
  }

  /// From About: the same dialog for the release [check] found.
  Future<void> promptAvailable() async {
    final release = available.value;
    if (release != null) await _prompt(release);
  }

  Future<void> _prompt(AppRelease release) async {
    final info = await _load();
    final picked = await Get.dialog<ReleaseBuild>(
      UpdateDialog(
        release: release,
        runningVersion: info.version,
        sdkInt: sdkInt.value,
        build: build,
      ),
    );
    if (picked != null) await openBuild(picked);
  }

  /// Saves [build] as this phone's choice and opens its newest release page
  /// (the releases list when it cannot be found).
  Future<void> openBuild(ReleaseBuild build) async {
    await chooseBuild(build);
    final result = await _check.latest(build);
    final url = result.getOrNull()?.pageUrl ?? BUpdateCheck.releasesUrl;
    try {
      await _open(Uri.parse(url));
    } catch (e) {
      logDebug('UpdatePromptController: page not opened: $e');
    }
  }

  /// About → "Check for update".
  Future<void> checkNow() async {
    if (isChecking.value) return;
    isChecking.value = true;
    try {
      await check();
    } finally {
      isChecking.value = false;
    }
  }

  /// About → "Change": asks which phone this is and saves the answer.
  Future<void> changeBuild() async {
    await loadSettings();
    final picked = await Get.dialog<ReleaseBuild>(
      BuildQuestionDialog(sdkInt: sdkInt.value),
    );
    if (picked != null) await chooseBuild(picked);
  }
}
