import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/api_environment.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/local/database_helper.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

/// Returns the signed-in user's Firebase ID token, or null when signed out.
typedef AdminTokenProvider = Future<String?> Function();

/// The pick lists the edit sheet suggests from, read from this phone's cache
/// (the same client, staff and vehicle lists the request forms use).
abstract class AdminLookups {
  Future<List<AdminOption>> clients(String query);
  Future<List<AdminOption>> staff();
  Future<List<AdminOption>> vehicles();
}

class LocalAdminLookups implements AdminLookups {
  const LocalAdminLookups();

  @override
  Future<List<AdminOption>> clients(String query) async {
    final text = query.trim();
    if (text.length < 2) return const [];
    final dao = await DatabaseHelper.instance.clientDao;
    final rows = await dao.search(text);
    return rows
        .where((c) => c.id.trim().isNotEmpty)
        .take(30)
        .map((c) => AdminOption(c.id.trim(), '${c.name.trim()} (${c.id.trim()})'))
        .toList();
  }

  @override
  Future<List<AdminOption>> staff() async {
    final dao = await DatabaseHelper.instance.cntmstDao;
    final rows = await dao.getAll();
    final options = <String, AdminOption>{};
    for (final row in rows) {
      final code = row.cntmnn?.trim() ?? '';
      if (code.isEmpty || row.cntsts == '0') continue;
      final name = '${row.cntmfn?.trim() ?? ''} ${row.cntmln?.trim() ?? ''}'.trim();
      options[code] = AdminOption(code, name.isEmpty ? code : '$code · $name');
    }
    return options.values.toList()..sort((a, b) => a.value.compareTo(b.value));
  }

  @override
  Future<List<AdminOption>> vehicles() async {
    final dao = await DatabaseHelper.instance.mobileDao;
    final rows = await dao.getMobiles();
    return rows
        .where((m) => m.mobileID.trim().isNotEmpty)
        .map((m) => AdminOption(m.mobileID.trim(), m.mobileName.trim()))
        .toList();
  }
}

/// The Logistics admin panel's calls to MDMPI.App (`/api4/v1/admin/*`).
/// Every call carries the Firebase ID token; the server checks it and that
/// `Users/{uid}.Admin` is `true` before answering.
class AdminLogisticsRepository extends GetxController {
  AdminLogisticsRepository({
    http.Client? client,
    AdminTokenProvider? token,
    AdminLookups lookups = const LocalAdminLookups(),
  })  : _client = client ?? http.Client(),
        _token = token ?? _firebaseToken,
        _lookups = lookups;

  static const _timeout = Duration(seconds: 20);
  static const _photoTimeout = Duration(seconds: 60);
  static const _base = '/api4/v1/admin';

  final http.Client _client;
  final AdminTokenProvider _token;
  final AdminLookups _lookups;

  static Future<String?> _firebaseToken() async {
    if (Firebase.apps.isEmpty) return null;
    return FirebaseAuth.instance.currentUser?.getIdToken();
  }

  /// Confirms the server sees this user as an admin.
  Future<Result<bool>> verifyAccess() async =>
      (await _send('GET', '$_base/me')).map((_) => true);

  Future<Result<AdminPage<AdminRequestSummary>>> search({
    AdminRequestType? type,
    String query = '',
    DateTime? from,
    DateTime? to,
    int page = 1,
    int pageSize = 30,
  }) async {
    final dateFormat = DateFormat('yyyy-MM-dd');
    final params = <String, String>{
      if (type != null) 'type': type.key,
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (from != null) 'from': dateFormat.format(from),
      if (to != null) 'to': dateFormat.format(to),
      'page': '$page',
      'pageSize': '$pageSize',
    };
    final result = await _send('GET', '$_base/logistics/requests', query: params);
    return result.flatMap((json) => json is Map
        ? Result.success(AdminPage.fromJson(
            Map<String, dynamic>.from(json), AdminRequestSummary.fromJson))
        : Result.failure(_unexpected));
  }

  Future<Result<AdminRequestDetail>> detail(
          AdminRequestType type, int requestId) async =>
      _detail(await _send('GET', '$_base/logistics/requests/${type.key}/$requestId'));

  Future<Result<List<AdminHistoryEntry>>> history(
      AdminRequestType type, int requestId) async {
    final result = await _send(
        'GET', '$_base/logistics/requests/${type.key}/$requestId/history');
    return result.flatMap((json) => json is List
        ? Result.success(json
            .whereType<Map>()
            .map((m) => AdminHistoryEntry.fromJson(Map<String, dynamic>.from(m)))
            .toList())
        : Result.failure(_unexpected));
  }

  /// Corrects one field. [expected] is the raw value the admin saw; the server
  /// refuses (409) when someone changed it meanwhile. Returns the refreshed detail.
  Future<Result<AdminRequestDetail>> editField(
    AdminRequestType type,
    int requestId,
    String field, {
    required String? value,
    required String? expected,
    required String reason,
  }) async =>
      _detail(await _send(
        'PUT',
        '$_base/logistics/requests/${type.key}/$requestId/fields/${Uri.encodeComponent(field)}',
        body: {'value': value, 'expectedValue': expected, 'reason': reason},
      ));

  /// Moves the status back one step or undoes a cancel. The server refuses
  /// (409) when [action] is no longer the one it offers.
  Future<Result<AdminRequestDetail>> applyStatusAction(
    AdminRequestType type,
    int requestId,
    AdminStatusAction action, {
    required String reason,
  }) async =>
      _detail(await _send(
        'POST',
        '$_base/logistics/requests/${type.key}/$requestId/status-action',
        body: {
          'action': action.action,
          'fromStatus': action.fromStatus,
          'toStatus': action.toStatus,
          'reason': reason,
        },
      ));

  /// Items, batches, document references, backloads and photos.
  Future<Result<List<AdminRowGroup>>> rows(
          AdminRequestType type, int requestId) async =>
      _groups(await _send('GET', '${_request(type, requestId)}/rows'));

  Future<Result<List<AdminRowGroup>>> editRowField(
    AdminRequestType type,
    int requestId,
    String kind,
    int rowId,
    String field, {
    required String? value,
    required String? expected,
    required String reason,
  }) async =>
      _groups(await _send(
        'PUT',
        '${_request(type, requestId)}/rows/$kind/$rowId/fields/$field',
        body: {'value': value, 'expectedValue': expected, 'reason': reason},
      ));

  Future<Result<List<AdminRowGroup>>> addRow(
    AdminRequestType type,
    int requestId,
    String kind, {
    required Map<String, String?> values,
    required String reason,
  }) async =>
      _groups(await _send('POST', '${_request(type, requestId)}/rows/$kind',
          body: {'values': values, 'reason': reason}));

  /// The server refuses (409) when the row no longer reads [expectedSummary].
  Future<Result<List<AdminRowGroup>>> removeRow(
    AdminRequestType type,
    int requestId,
    String kind,
    int rowId, {
    required String expectedSummary,
    required String reason,
  }) async =>
      _groups(await _send(
        'POST',
        '${_request(type, requestId)}/rows/$kind/$rowId/remove',
        body: {'expectedSummary': expectedSummary, 'reason': reason},
      ));

  Future<Result<Uint8List>> photo(
          AdminRequestType type, int requestId, int rowId) async =>
      (await _call('GET', '${_request(type, requestId)}/photos/$rowId',
              timeout: _photoTimeout))
          .map((response) => response.bodyBytes);

  /// The server keeps the earlier photo's file.
  Future<Result<List<AdminRowGroup>>> replacePhoto(
    AdminRequestType type,
    int requestId,
    int rowId, {
    required Uint8List bytes,
    required String reason,
  }) async =>
      _groups(await _send(
        'PUT',
        '${_request(type, requestId)}/photos/$rowId',
        body: {'imageBase64': base64Encode(bytes), 'reason': reason},
        timeout: _photoTimeout,
      ));

  static String _request(AdminRequestType type, int requestId) =>
      '$_base/logistics/requests/${type.key}/$requestId';

  static Result<List<AdminRowGroup>> _groups(Result<Object?> result) =>
      result.flatMap((json) => json is List
          ? Result.success(json
              .whereType<Map>()
              .map((m) => AdminRowGroup.fromJson(Map<String, dynamic>.from(m)))
              .toList())
          : Result.failure(_unexpected));

  Future<List<AdminOption>> clientOptions(String query) =>
      _safe(() => _lookups.clients(query));
  Future<List<AdminOption>> staffOptions() => _safe(_lookups.staff);
  Future<List<AdminOption>> vehicleOptions() => _safe(_lookups.vehicles);

  Future<List<AdminOption>> _safe(Future<List<AdminOption>> Function() load) async {
    try {
      return await load();
    } catch (e) {
      logDebug('Admin pick list failed: $e');
      return const [];
    }
  }

  static Result<AdminRequestDetail> _detail(Result<Object?> result) =>
      result.flatMap((json) => json is Map
          ? Result.success(
              AdminRequestDetail.fromJson(Map<String, dynamic>.from(json)))
          : Result.failure(_unexpected));

  static const _unexpected = "The server's answer wasn't readable. Try again.";

  /// Title MDMPI.App sends when the request itself is missing. A 404 without it
  /// means the admin routes aren't on that server.
  static const _requestNotFoundTitle = 'Request not found';
  static const _panelNotOnServer =
      "The server doesn't have the admin panel yet. It needs to be updated first.";

  /// [_call], with the answer read as JSON.
  Future<Result<Object?>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    Duration timeout = _timeout,
  }) async =>
      (await _call(method, path, query: query, body: body, timeout: timeout))
          .flatMap((response) {
        try {
          return Result.success(jsonDecode(response.body));
        } on FormatException {
          return Result.failure(_unexpected);
        }
      });

  Future<Result<http.Response>> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    Duration timeout = _timeout,
  }) async {
    final token = await _token();
    if (token == null || token.isEmpty) {
      return Result.failure('Sign in again to use the admin panel.');
    }
    try {
      final uri = BApiEnvironment.api4Uri(path, query);
      final headers = {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
      };
      final response = await switch (method) {
        'PUT' => _client.put(uri, headers: headers, body: jsonEncode(body)),
        'POST' => _client.post(uri, headers: headers, body: jsonEncode(body)),
        _ => _client.get(uri, headers: headers),
      }
          .timeout(timeout);

      if (response.statusCode == 200) {
        return Result.success(response);
      }
      final detail = _problemText(response.body, 'detail');
      return Result.failure(switch (response.statusCode) {
        401 => 'Your sign-in has expired. Sign in again.',
        403 => "Your account isn't set up as an admin.",
        404 => detail ??
            (_problemText(response.body, 'title') == _requestNotFoundTitle
                ? 'That request no longer exists.'
                : _panelNotOnServer),
        400 || 409 || 503 => detail ?? "The change wasn't saved. Try again.",
        _ => "Couldn't load from the server (${response.statusCode}). Try again.",
      });
    } on TimeoutException {
      return Result.failure('The server took too long. Check your connection.');
    } catch (e) {
      logDebug('Admin request failed: $e');
      return Result.failure("Couldn't reach the server. Check your connection.");
    }
  }

  /// A text field ([key]) from an RFC 7807 body, if any.
  static String? _problemText(String body, String key) {
    try {
      final json = jsonDecode(body);
      final text = json is Map ? json[key] : null;
      return text is String && text.trim().isNotEmpty ? text.trim() : null;
    } catch (_) {
      return null;
    }
  }
}
