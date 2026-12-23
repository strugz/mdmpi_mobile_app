import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/repositories/admin/admin_logistics_repository.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/admin_request_detail_screen.dart';

const _stepBack = AdminStatusAction(
  action: 'STEP_BACK',
  fromStatus: 'Delivered',
  toStatus: 'For Delivery',
  resets: [
    AdminFieldChange(field: 'Receiver', label: 'Receiver', oldValue: 'J. Dela Crux'),
  ],
);

AdminRequestDetail _detail(String receiver,
        {String status = 'Delivered', AdminStatusAction? action = _stepBack}) =>
    AdminRequestDetail(
      requestId: 100,
      type: AdminRequestType.standard,
      typeLabel: 'Standard delivery',
      clientId: 'C001',
      status: status,
      statusAction: action,
      sections: [
        AdminFieldSection(title: 'Delivery', fields: [
          AdminField(
              key: 'Receiver',
              label: 'Receiver',
              value: receiver,
              rawValue: receiver,
              editKind: AdminEditKind.text,
              maxLength: 255),
          const AdminField(key: 'LocationEndAt', label: 'End GPS point', value: 'Recorded'),
          const AdminField(
              key: 'RequestDeliveredEndAt',
              label: 'Delivered at',
              value: '2026-12-19 08:05',
              rawValue: '2026-12-19 08:05',
              editKind: AdminEditKind.datetime,
              required: true),
        ]),
      ],
    );

class _FakeRepository extends AdminLogisticsRepository {
  final edits = <Map<String, Object?>>[];
  String? failWith;
  final statusActions = <(AdminStatusAction, String)>[];

  @override
  Future<Result<AdminRequestDetail>> applyStatusAction(
    AdminRequestType type,
    int requestId,
    AdminStatusAction action, {
    required String reason,
  }) async {
    statusActions.add((action, reason));
    if (failWith != null) return Result.failure(failWith!);
    return Result.success(_detail('', status: action.toStatus, action: null));
  }

  @override
  Future<Result<AdminRequestDetail>> detail(AdminRequestType type, int requestId) async =>
      Result.success(_detail('J. Dela Crux'));

  @override
  Future<Result<AdminRequestDetail>> editField(
    AdminRequestType type,
    int requestId,
    String field, {
    required String? value,
    required String? expected,
    required String reason,
  }) async {
    edits.add({'field': field, 'value': value, 'expected': expected, 'reason': reason});
    if (failWith != null) return Result.failure(failWith!);
    return Result.success(_detail(value ?? ''));
  }
}

void main() {
  late _FakeRepository repo;
  late AdminLogisticsController controller;

  setUp(() {
    repo = _FakeRepository();
    controller = Get.put(AdminLogisticsController(repository: repo));
  });

  tearDown(Get.reset);

  group('controller', () {
    test('a short reason is refused before calling the server', () async {
      await controller.openRequest(AdminRequestType.standard, 100);
      final field = controller.detail.value!.sections.single.fields.first;

      final error = await controller.editField(field, value: 'J. Dela Cruz', reason: 'ok');

      expect(error, contains('reason'));
      expect(repo.edits, isEmpty);
    });

    test('a saved edit sends the value seen and replaces the detail', () async {
      await controller.openRequest(AdminRequestType.standard, 100);
      final field = controller.detail.value!.sections.single.fields.first;

      final error = await controller.editField(field, value: ' J. Dela Cruz ', reason: 'Typo, matches signature');

      expect(error, isNull);
      expect(repo.edits.single,
          {'field': 'Receiver', 'value': 'J. Dela Cruz', 'expected': 'J. Dela Crux', 'reason': 'Typo, matches signature'});
      expect(controller.detail.value!.sections.single.fields.first.value, 'J. Dela Cruz');
    });

    test("the server's reason comes back when the change is refused", () async {
      await controller.openRequest(AdminRequestType.standard, 100);
      final field = controller.detail.value!.sections.single.fields.first;
      repo.failWith = 'Receiver was changed by someone else meanwhile.';

      final error = await controller.editField(field, value: 'X', reason: 'Typo, matches signature');

      expect(error, 'Receiver was changed by someone else meanwhile.');
    });
  });

  testWidgets('pencil only on editable fields; the sheet saves with a reason', (tester) async {
    await tester.pumpWidget(GetMaterialApp(
      home: AdminRequestDetailScreen(ref: const AdminRequestRef(AdminRequestType.standard, 100)),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('admin-edit-Receiver')), findsOneWidget);
    expect(find.byKey(const ValueKey('admin-edit-LocationEndAt')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('admin-edit-Receiver')));
    await tester.pumpAndSettle();
    expect(find.text('Now: J. Dela Crux'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('admin-edit-text')), 'J. Dela Cruz');
    await tester.tap(find.byKey(const ValueKey('admin-edit-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('admin-edit-error')), findsOneWidget);
    expect(repo.edits, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('admin-edit-reason')), 'Typo, matches signature');
    await tester.tap(find.byKey(const ValueKey('admin-edit-save')));
    await tester.pumpAndSettle();

    expect(repo.edits.single['value'], 'J. Dela Cruz');
    expect(find.byKey(const ValueKey('admin-edit-save')), findsNothing);
    expect(find.text('J. Dela Cruz'), findsWidgets);
    // Let the "Change saved" snackbar finish before the tree is torn down.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(GetMaterialApp(
      home: AdminRequestDetailScreen(ref: const AdminRequestRef(AdminRequestType.standard, 100)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('step back lists what resets, needs a reason, then updates the status', (tester) async {
    controller.results.add(const AdminRequestSummary(
        requestId: 100, type: AdminRequestType.standard, typeLabel: 'Standard delivery', status: 'Delivered'));
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('admin-status-action')));
    await tester.pumpAndSettle();
    expect(find.text('Receiver: J. Dela Crux → cleared'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('admin-edit-save')));
    await tester.pumpAndSettle();
    expect(repo.statusActions, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('admin-edit-reason')), 'Tapped at the wrong stop');
    await tester.tap(find.byKey(const ValueKey('admin-edit-save')));
    await tester.pumpAndSettle();

    expect(repo.statusActions.single, (_stepBack, 'Tapped at the wrong stop'));
    expect(controller.detail.value!.status, 'For Delivery');
    expect(controller.results.single.status, 'For Delivery');
    expect(find.byKey(const ValueKey('admin-status-action')), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('a refused step back keeps the sheet open with the reason', (tester) async {
    repo.failWith = 'The request changed since you opened it.';
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('admin-status-action')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('admin-edit-reason')), 'Tapped at the wrong stop');
    await tester.tap(find.byKey(const ValueKey('admin-edit-save')));
    await tester.pumpAndSettle();

    expect(find.text('The request changed since you opened it.'), findsOneWidget);
    expect(controller.detail.value!.status, 'Delivered');
  });

  testWidgets('a time is picked as a date, then a time', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('admin-edit-RequestDeliveredEndAt')));
    await tester.pumpAndSettle();
    expect(find.text('Dec 19, 2026 · 8:05 AM'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('admin-edit-pick-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('18'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('admin-edit-reason')), 'Tapped a day late');
    await tester.tap(find.byKey(const ValueKey('admin-edit-save')));
    await tester.pumpAndSettle();

    expect(repo.edits.single['value'], '2026-12-18 08:05');
    expect(repo.edits.single['expected'], '2026-12-19 08:05');
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });
}
