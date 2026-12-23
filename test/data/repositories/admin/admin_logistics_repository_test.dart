import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mdmpi_mobile_app/data/repositories/admin/admin_logistics_repository.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

void main() {
  test('search sends the bearer token and the filters to /api4/v1/admin', () async {
    late http.Request sent;
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((request) async {
        sent = request;
        return http.Response(
            jsonEncode({'items': [], 'total': 0, 'page': 1, 'pageSize': 30}), 200);
      }),
    );

    final result = await repo.search(
      type: AdminRequestType.pullOut,
      query: ' IRRF ',
      from: DateTime(2026, 11, 22),
      to: DateTime(2026, 12, 21),
    );

    expect(result.isSuccess, isTrue);
    expect(sent.headers['Authorization'], 'Bearer id-token');
    expect(sent.url.path, '/api4/v1/admin/logistics/requests');
    expect(sent.url.queryParameters, {
      'type': 'pullout',
      'q': 'IRRF',
      'from': '2026-11-22',
      'to': '2026-12-21',
      'page': '1',
      'pageSize': '30',
    });
  });

  test('no signed-in user fails without calling the server', () async {
    var called = false;
    final repo = AdminLogisticsRepository(
      token: () async => null,
      client: MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      }),
    );

    final result = await repo.verifyAccess();

    expect(result.isFailure, isTrue);
    expect(called, isFalse);
  });

  test('403 says the account is not an admin', () async {
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((_) async => http.Response('', 403)),
    );

    final result = await repo.verifyAccess();

    expect(result.error, "Your account isn't set up as an admin.");
  });

  test('404 tells a server without the panel from a missing request', () async {
    AdminLogisticsRepository repo(String body) => AdminLogisticsRepository(
          token: () async => 'id-token',
          client: MockClient((_) async => http.Response(body, 404)),
        );

    for (final body in ['', '<html>404</html>', jsonEncode({'title': 'Not Found'})]) {
      expect((await repo(body).verifyAccess()).error,
          "The server doesn't have the admin panel yet. It needs to be updated first.");
    }
    final missing = await repo(jsonEncode({'title': 'Request not found'}))
        .detail(AdminRequestType.standard, 7);
    expect(missing.error, 'That request no longer exists.');
  });

  test('history parses a list and detail parses an object', () async {
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((request) async => request.url.path.endsWith('/history')
          ? http.Response(jsonEncode([
              {'kind': 'step', 'status': 'Delivered'}
            ]), 200)
          : http.Response('{}', 200)),
    );

    final history = await repo.history(AdminRequestType.standard, 7);
    expect(history.value.single.kind, AdminHistoryKind.step);

    final detail = await repo.detail(AdminRequestType.standard, 7);
    expect(detail.isSuccess, isTrue);
  });

  test('editField PUTs the value seen, the new value and the reason', () async {
    late http.Request sent;
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((request) async {
        sent = request;
        return http.Response(jsonEncode({'requestId': 7, 'type': 'standard'}), 200);
      }),
    );

    final result = await repo.editField(AdminRequestType.standard, 7, 'Receiver',
        value: 'J. Dela Cruz', expected: 'J. Dela Crux', reason: 'Typo');

    expect(result.isSuccess, isTrue);
    expect(sent.method, 'PUT');
    expect(sent.url.path, '/api4/v1/admin/logistics/requests/standard/7/fields/Receiver');
    expect(sent.headers['Authorization'], 'Bearer id-token');
    expect(jsonDecode(sent.body),
        {'value': 'J. Dela Cruz', 'expectedValue': 'J. Dela Crux', 'reason': 'Typo'});
  });

  test("a refused edit shows the server's own words", () async {
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((_) async => http.Response(
          jsonEncode({'title': 'Changed meanwhile', 'detail': 'Receiver was changed by someone else meanwhile.'}),
          409)),
    );

    final result = await repo.editField(AdminRequestType.standard, 7, 'Receiver',
        value: 'X', expected: 'Y', reason: 'Typo here');

    expect(result.error, 'Receiver was changed by someone else meanwhile.');
  });

  test('a status action POSTs exactly what the admin confirmed', () async {
    late http.Request sent;
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((request) async {
        sent = request;
        return http.Response(jsonEncode({'requestId': 7, 'type': 'airsea'}), 200);
      }),
    );

    await repo.applyStatusAction(
        AdminRequestType.airSea,
        7,
        const AdminStatusAction(action: 'UNDO_CANCEL', fromStatus: 'Cancelled', toStatus: 'Dispatch'),
        reason: 'Wrong request');

    expect(sent.method, 'POST');
    expect(sent.url.path, '/api4/v1/admin/logistics/requests/airsea/7/status-action');
    expect(jsonDecode(sent.body),
        {'action': 'UNDO_CANCEL', 'fromStatus': 'Cancelled', 'toStatus': 'Dispatch', 'reason': 'Wrong request'});
  });

  test('row changes and photos use the L4 routes', () async {
    final sent = <String>[];
    final bodies = <Object?>[];
    final repo = AdminLogisticsRepository(
      token: () async => 'id-token',
      client: MockClient((request) async {
        sent.add('${request.method} ${request.url.path.split('/requests/').last}');
        if (request.method == 'GET') return http.Response.bytes([1, 2, 3], 200);
        bodies.add(jsonDecode(request.body));
        return http.Response(jsonEncode([{'kind': 'item', 'title': 'Items', 'rowLabel': 'Item'}]), 200);
      }),
    );
    const type = AdminRequestType.standard;

    final edited = await repo.editRowField(type, 7, 'item', 11, 'Qty', value: '3', expected: '2', reason: 'Wrong count');
    await repo.addRow(type, 7, 'reference', values: {'Reference': 'SI-1'}, reason: 'Left out');
    await repo.removeRow(type, 7, 'batch', 21, expectedSummary: 'LOT7', reason: 'Entered twice');
    await repo.replacePhoto(type, 7, 61, bytes: Uint8List.fromList([1, 2, 3]), reason: 'Wrong photo');
    final photo = await repo.photo(type, 7, 61);

    expect(edited.value.single.kind, 'item');
    expect(photo.value, [1, 2, 3]);
    expect(sent, [
      'PUT standard/7/rows/item/11/fields/Qty',
      'POST standard/7/rows/reference',
      'POST standard/7/rows/batch/21/remove',
      'PUT standard/7/photos/61',
      'GET standard/7/photos/61',
    ]);
    expect(bodies, [
      {'value': '3', 'expectedValue': '2', 'reason': 'Wrong count'},
      {'values': {'Reference': 'SI-1'}, 'reason': 'Left out'},
      {'expectedSummary': 'LOT7', 'reason': 'Entered twice'},
      {'imageBase64': 'AQID', 'reason': 'Wrong photo'},
    ]);
  });
}
