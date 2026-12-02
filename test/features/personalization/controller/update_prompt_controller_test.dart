import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mdmpi_mobile_app/base/utils/app_build_info.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/base/utils/update_check.dart';
import 'package:mdmpi_mobile_app/features/personalization/controller/update_prompt_controller.dart';
import 'package:mdmpi_mobile_app/features/personalization/screens/update/update_dialog.dart';

class _FakeStorage implements GetStorage {
  final Map<String, dynamic> data = {};

  @override
  T? read<T>(String key) => data[key] as T?;

  @override
  Future<void> write(String key, dynamic value) async {
    data[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCheck extends BUpdateCheck {
  _FakeCheck(this.releases);

  final Map<ReleaseBuild, AppRelease?> releases;
  final asked = <ReleaseBuild>[];

  @override
  Future<Result<AppRelease>> latest(ReleaseBuild build) async {
    asked.add(build);
    final r = releases[build];
    return r == null ? Result.failure('offline') : Result.success(r);
  }
}

const _regular = AppRelease(version: '1.1.127', tag: 'v1.1.127');
const _sms = AppRelease(version: '1.1.127', tag: 'v1.1.127+sms');

void main() {
  tearDown(Get.reset);

  late _FakeStorage storage;
  late List<Uri> opened;

  UpdatePromptController make({
    int? sdk,
    String running = '1.1.126',
    Map<ReleaseBuild, AppRelease?>? releases,
    _FakeCheck? check,
  }) =>
      UpdatePromptController(
        storage: storage,
        check: check ??
            _FakeCheck(releases ??
                {ReleaseBuild.regular: _regular, ReleaseBuild.sms: _sms}),
        load: () async =>
            AppBuildInfo(appName: 'MDMPI App', version: running, build: ''),
        sdk: () async => sdk,
        clock: () => DateTime(2026, 12, 2, 9),
        open: (url) async {
          opened.add(url);
          return true;
        },
        enabled: true,
      );

  setUp(() {
    storage = _FakeStorage();
    opened = [];
  });

  group('check', () {
    test('Android 11 checks the SMS build, Android 14 the regular', () async {
      final old = _FakeCheck({ReleaseBuild.sms: _sms});
      expect(await make(sdk: 30, check: old).check(), _sms);
      expect(old.asked, [ReleaseBuild.sms]);

      final newer = _FakeCheck({ReleaseBuild.regular: _regular});
      expect(await make(sdk: 34, check: newer).check(), _regular);
      expect(newer.asked, [ReleaseBuild.regular]);
    });

    test('a saved choice wins over the Android version', () async {
      storage.data[UpdatePromptController.buildKey] = 'regular';
      final check = _FakeCheck({ReleaseBuild.regular: _regular});
      await make(sdk: 29, check: check).check();
      expect(check.asked, [ReleaseBuild.regular]);
    });

    test('null when up to date', () async {
      final c = make(sdk: 34, running: '1.1.127');
      expect(await c.check(), isNull);
      expect(c.checkMessage.value, contains('newest version'));
    });
  });

  group('showIfDue', () {
    testWidgets('shows once a day and opens the picked build', (tester) async {
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
      final c = make(sdk: 30);
      final shown = c.showIfDue();
      await tester.pumpAndSettle();

      expect(find.text('Update available'), findsOneWidget);
      expect(find.text(ReleaseBuild.sms.label), findsOneWidget);
      expect(find.text('Recommended for your phone (Android 11)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('update-open')));
      await tester.pumpAndSettle();
      await shown;

      expect(opened.single.toString(), endsWith('/tag/v1.1.127%2Bsms'));
      expect(storage.data[UpdatePromptController.buildKey], 'sms');
      expect(storage.data[UpdatePromptController.checkedKey], '2026-12-02');

      await c.showIfDue();
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);
    });

    testWidgets('unknown Android version asks first', (tester) async {
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
      final shown = make().showIfDue();
      await tester.pumpAndSettle();

      expect(find.text('Is your phone Android 12 or newer?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('update-pick-sms')));
      await tester.pumpAndSettle();
      await shown;
      expect(storage.data[UpdatePromptController.buildKey], 'sms');
      expect(opened.single.toString(), endsWith('%2Bsms'));
    });

    testWidgets('Choose another build switches to the regular one',
        (tester) async {
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
      final shown = make(sdk: 30).showIfDue();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('update-choose')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('update-pick-regular')));
      await tester.pumpAndSettle();
      await shown;
      expect(storage.data[UpdatePromptController.buildKey], 'regular');
      expect(opened.single.toString(), endsWith('/tag/v1.1.127'));
    });

    testWidgets('Later saves nothing but the day', (tester) async {
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
      final shown = make(sdk: 34).showIfDue();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('update-later')));
      await tester.pumpAndSettle();
      await shown;
      expect(opened, isEmpty);
      expect(
          storage.data.containsKey(UpdatePromptController.buildKey), isFalse);
    });

    test('a failed check is retried next time', () async {
      final c = make(sdk: 34, releases: {});
      await c.showIfDue();
      expect(
          storage.data.containsKey(UpdatePromptController.checkedKey), isFalse);
    });

    test('does nothing when disabled (Windows)', () async {
      final check = _FakeCheck({ReleaseBuild.regular: _regular});
      await UpdatePromptController(
              storage: storage, check: check, enabled: false)
          .showIfDue();
      expect(check.asked, isEmpty);
    });
  });

  testWidgets('the build question dialog renders at 360 px', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: BuildQuestionDialog(sdkInt: 29))));
    expect(find.text('This phone reports Android 10.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
