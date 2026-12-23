import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/repositories/admin/admin_logistics_repository.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_request_rows_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/admin_request_rows_screen.dart';

const _reason = 'Matches the paper slip';

List<AdminRowGroup> _groups({String qty = '2'}) => [
      AdminRowGroup.fromJson({
        'kind': 'item',
        'title': 'Items',
        'rowLabel': 'Item',
        'addFields': [
          {'key': 'ItemCode', 'label': 'Item code', 'editKind': 'text', 'maxLength': 100},
          {'key': 'Qty', 'label': 'Quantity', 'editKind': 'number', 'required': true},
        ],
        'rows': [
          {
            'id': 11,
            'summary': 'AB-1 · Qty $qty',
            'canRemove': true,
            'fields': [
              {'key': 'Qty', 'label': 'Quantity', 'value': qty, 'rawValue': qty, 'editKind': 'number', 'required': true},
            ],
          }
        ],
      }),
      AdminRowGroup.fromJson({
        'kind': 'backload', 'title': 'Backloads', 'rowLabel': 'Backload', 'addFields': [], 'rows': [],
      }),
      AdminRowGroup.fromJson({
        'kind': 'photo',
        'title': 'Photos and signature',
        'rowLabel': 'Photo',
        'rows': [
          {'id': 61, 'summary': 'Proof', 'canReplacePhoto': true},
          {'id': 62, 'summary': 'Signature'},
        ],
      }),
    ];

class _FakeRepository extends AdminLogisticsRepository {
  final calls = <Object>[];
  String? failWith;

  Result<List<AdminRowGroup>> _answer(Object call, {String qty = '2'}) {
    calls.add(call);
    return failWith == null ? Result.success(_groups(qty: qty)) : Result.failure(failWith!);
  }

  @override
  Future<Result<List<AdminRowGroup>>> rows(AdminRequestType type, int requestId) async =>
      Result.success(_groups());

  @override
  Future<Result<List<AdminRowGroup>>> editRowField(
          AdminRequestType type, int requestId, String kind, int rowId, String field,
          {required String? value, required String? expected, required String reason}) async =>
      _answer(('edit', kind, rowId, field, value, expected, reason), qty: value ?? '');

  @override
  Future<Result<List<AdminRowGroup>>> addRow(AdminRequestType type, int requestId, String kind,
          {required Map<String, String?> values, required String reason}) async =>
      _answer(('add', kind, values.toString(), reason));

  @override
  Future<Result<List<AdminRowGroup>>> removeRow(AdminRequestType type, int requestId, String kind, int rowId,
          {required String expectedSummary, required String reason}) async =>
      _answer(('remove', kind, rowId, expectedSummary, reason));

  @override
  Future<Result<List<AdminRowGroup>>> replacePhoto(AdminRequestType type, int requestId, int rowId,
          {required Uint8List bytes, required String reason}) async =>
      _answer(('photo', rowId, bytes.length, reason));
}

void main() {
  late _FakeRepository repo;

  setUp(() {
    repo = _FakeRepository();
    Get.put(AdminLogisticsController(repository: repo));
    Get.put(AdminRequestRowsController(repository: repo, pickPhoto: (_) async => null));
  });

  tearDown(Get.reset);

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const GetMaterialApp(
      home: AdminRequestRowsScreen(ref: AdminRequestRef(AdminRequestType.standard, 100)),
    ));
    await tester.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> save(WidgetTester tester) async {
    await tester.enterText(key('admin-edit-reason'), _reason);
    await tester.ensureVisible(key('admin-edit-save'));
    await tester.tap(key('admin-edit-save'));
    await tester.pumpAndSettle();
  }

  Future<void> settleSnackbar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgets('shows only what the server allows', (tester) async {
    await open(tester);

    expect(find.text('Items (1)'), findsOneWidget);
    expect(key('admin-add-item'), findsOneWidget);
    expect(key('admin-add-backload'), findsNothing);
    expect(key('admin-replace-61'), findsOneWidget);
    expect(key('admin-replace-62'), findsNothing);
  });

  testWidgets('a quantity edit sends the value seen and shows the new row', (tester) async {
    await open(tester);
    await tester.tap(key('admin-row-item-11'));
    await tester.pumpAndSettle();
    await tester.tap(key('admin-edit-item-11-Qty'));
    await tester.pumpAndSettle();
    await tester.enterText(key('admin-edit-text'), '3.5');
    await save(tester);

    expect(repo.calls.single, ('edit', 'item', 11, 'Qty', '3.5', '2', _reason));
    expect(find.text('AB-1 · Qty 3.5'), findsOneWidget);
    await settleSnackbar(tester);
  });

  testWidgets('adding needs a reason and sends the typed values', (tester) async {
    await open(tester);
    await tester.tap(key('admin-add-item'));
    await tester.pumpAndSettle();
    await tester.enterText(key('admin-add-ItemCode'), 'AB-3');
    await tester.enterText(key('admin-add-Qty'), '4');
    await tester.ensureVisible(key('admin-edit-save'));
    await tester.tap(key('admin-edit-save'));
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);

    await save(tester);
    expect(repo.calls.single, ('add', 'item', '{ItemCode: AB-3, Qty: 4}', _reason));
    await settleSnackbar(tester);
  });

  testWidgets('a refused removal stays open with the reason', (tester) async {
    repo.failWith = 'This row was changed by someone else meanwhile.';
    await open(tester);
    await tester.tap(key('admin-row-item-11'));
    await tester.pumpAndSettle();
    await tester.tap(key('admin-remove-item-11'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(repo.calls.single, ('remove', 'item', 11, 'AB-1 · Qty 2', _reason));
    expect(find.text(repo.failWith!), findsOneWidget);
  });

  testWidgets('replacing a photo needs a photo', (tester) async {
    await open(tester);
    await tester.ensureVisible(key('admin-replace-61'));
    await tester.tap(key('admin-replace-61'));
    await tester.pumpAndSettle();
    await tester.tap(key('admin-photo-gallery'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(find.text('Pick a photo first.'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  test('a picked photo is sent with its reason', () async {
    final controller = Get.find<AdminRequestRowsController>();
    await controller.open(const AdminRequestRef(AdminRequestType.standard, 100));
    final photo = controller.groups.last.rows.first;

    expect(await controller.replacePhoto(photo, bytes: Uint8List(3), reason: _reason), isNull);
    expect(repo.calls.single, ('photo', 61, 3, _reason));
  });
}
