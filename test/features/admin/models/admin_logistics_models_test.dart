import 'package:flutter_test/flutter_test.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

void main() {
  test('search page parses rows and knows whether more remain', () {
    final page = AdminPage.fromJson({
      'items': [
        {
          'requestId': 2612001,
          'type': 'standard',
          'typeLabel': 'Standard delivery',
          'clientId': 'C001',
          'clientName': 'Hospital A',
          'status': 'Delivered',
          'createdAt': '2026-12-19T08:05:00',
          'crew': 'Santos / Reyes',
          'reference': 'TT-0412',
        },
        'not a row',
      ],
      'total': 31,
      'page': 1,
      'pageSize': 30,
    }, AdminRequestSummary.fromJson);

    expect(page.items, hasLength(1));
    final row = page.items.single;
    expect(row.type, AdminRequestType.standard);
    expect(row.clientDisplay, 'Hospital A');
    expect(row.createdAt, DateTime(2026, 12, 19, 8, 5));
    expect(page.hasMore, isTrue);
  });

  test('missing or odd keys become empty values, never exceptions', () {
    final row = AdminRequestSummary.fromJson({'requestId': '42', 'type': 'nope', 'clientId': ' '});

    expect(row.requestId, 42);
    expect(row.type, isNull);
    expect(row.clientId, isNull);
    expect(row.clientDisplay, '—');
  });

  test('detail parses sections and attachments', () {
    final detail = AdminRequestDetail.fromJson({
      'requestId': 7,
      'type': 'airsea',
      'typeLabel': 'Air/Sea',
      'status': 'In Transit',
      'sections': [
        {
          'title': 'Dispatch',
          'fields': [
            {'key': 'WaybillNumber', 'label': 'Waybill', 'value': '778812'},
            {'key': 'Driver', 'label': 'Driver', 'value': null},
          ],
        }
      ],
      'documentReferences': ['DR-1'],
      'itemCount': 3,
      'imageTypes': ['Proof'],
    });

    expect(detail.type, AdminRequestType.airSea);
    expect(detail.sections.single.fields.first.value, '778812');
    expect(detail.sections.single.fields.last.value, isNull);
    expect(detail.itemCount, 3);
    expect(detail.imageTypes, ['Proof']);
  });

  test('history entries map their kind and changes', () {
    final entry = AdminHistoryEntry.fromJson({
      'kind': 'admin',
      'at': '2026-12-19T09:12:00',
      'by': 'Admin One',
      'reason': 'Typo',
      'changes': [
        {'field': 'Receiver', 'label': 'Receiver', 'oldValue': 'Dela Crux', 'newValue': 'Dela Cruz'}
      ],
    });

    expect(entry.kind, AdminHistoryKind.admin);
    expect(entry.changes.single.newValue, 'Dela Cruz');
    expect(AdminHistoryKind.fromKey('unknown'), AdminHistoryKind.change);
  });

  test('fields carry what an admin may edit', () {
    final editable = AdminField.fromJson({
      'key': 'Receiver', 'label': 'Receiver', 'value': 'J. Dela Cruz', 'rawValue': 'J. Dela Cruz',
      'editKind': 'text', 'maxLength': 255, 'required': false,
    });
    final locked = AdminField.fromJson({'key': 'LocationEndAt', 'label': 'End GPS point', 'value': 'Recorded'});
    final client = AdminField.fromJson({'key': 'ClientID', 'editKind': 'client', 'required': true, 'rawValue': 'C001'});

    expect(editable.isEditable, isTrue);
    expect(editable.editKind, AdminEditKind.text);
    expect(editable.maxLength, 255);
    expect(locked.isEditable, isFalse);
    expect(client.required, isTrue);
    expect(AdminEditKind.fromKey('nope'), isNull);
  });

  test('a status action needs an action and both statuses', () {
    final action = AdminStatusAction.fromJson({
      'action': 'STEP_BACK', 'fromStatus': 'Delivered', 'toStatus': 'For Delivery',
      'resets': [{'field': 'Receiver', 'label': 'Receiver', 'oldValue': 'J. Dela Cruz'}],
    });

    expect(action!.label, 'Move back to For Delivery');
    expect(action.resets.single.newValue, isNull);
    expect(AdminStatusAction.fromJson(null), isNull);
    expect(AdminStatusAction.fromJson({'action': 'STEP_BACK', 'fromStatus': 'Delivered'}), isNull);
    expect(AdminEditKind.fromKey('datetime'), AdminEditKind.datetime);
  });
}
