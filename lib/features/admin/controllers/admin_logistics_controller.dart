import 'dart:async';

import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/repositories/admin/admin_logistics_repository.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_reason.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

/// The date windows the search offers, newest first.
enum AdminDateWindow {
  days7(7, 'Last 7 days'),
  days30(30, 'Last 30 days'),
  days90(90, 'Last 90 days');

  const AdminDateWindow(this.days, this.label);

  final int days;
  final String label;
}

/// State for the Logistics admin panel: the search list, and the one request
/// opened from it (detail, history and corrections).
class AdminLogisticsController extends GetxController {
  AdminLogisticsController({required AdminLogisticsRepository repository, DateTime Function()? now})
      : _repository = repository,
        _now = now ?? DateTime.now;

  static const pageSize = 30;
  static const _searchDelay = Duration(milliseconds: 400);

  final AdminLogisticsRepository _repository;
  final DateTime Function() _now;

  // Access: null until the server has answered.
  final RxnBool serverAccess = RxnBool();
  final RxString accessError = ''.obs;

  // Search.
  final Rxn<AdminRequestType> type = Rxn<AdminRequestType>();
  final Rx<AdminDateWindow> window = AdminDateWindow.days30.obs;
  final RxString query = ''.obs;
  final RxList<AdminRequestSummary> results = <AdminRequestSummary>[].obs;
  final RxInt total = 0.obs;
  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;
  final RxString searchError = ''.obs;
  int _page = 0;
  int _searchToken = 0;
  Timer? _debounce;

  // The opened request.
  final Rxn<AdminRequestDetail> detail = Rxn<AdminRequestDetail>();
  final RxBool isLoadingDetail = false.obs;
  final RxString detailError = ''.obs;
  final RxList<AdminHistoryEntry> history = <AdminHistoryEntry>[].obs;
  final RxBool isLoadingHistory = false.obs;
  final RxString historyError = ''.obs;

  bool get hasMore => results.length < total.value;

  @override
  void onClose() {
    _debounce?.cancel();
    super.onClose();
  }

  /// Checks access with the server, then loads the first page.
  Future<void> start() async {
    accessError.value = '';
    final access = await _repository.verifyAccess();
    if (access.isFailure) {
      serverAccess.value = false;
      accessError.value = access.error;
      return;
    }
    serverAccess.value = true;
    await refreshResults();
  }

  void setType(AdminRequestType? value) {
    if (type.value == value) return;
    type.value = value;
    refreshResults();
  }

  void setWindow(AdminDateWindow value) {
    if (window.value == value) return;
    window.value = value;
    refreshResults();
  }

  /// Typing waits a moment so each key press doesn't hit the server.
  void setQuery(String value) {
    query.value = value;
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, refreshResults);
  }

  Future<void> refreshResults() async {
    _page = 0;
    results.clear();
    total.value = 0;
    await _loadPage(reset: true);
  }

  Future<void> loadMore() async {
    if (!hasMore || isLoading.value || isLoadingMore.value) return;
    await _loadPage(reset: false);
  }

  Future<void> _loadPage({required bool reset}) async {
    final token = ++_searchToken;
    (reset ? isLoading : isLoadingMore).value = true;
    searchError.value = '';

    final today = _now();
    final to = DateTime(today.year, today.month, today.day);
    final result = await _repository.search(
      type: type.value,
      query: query.value,
      from: to.subtract(Duration(days: window.value.days - 1)),
      to: to,
      page: _page + 1,
      pageSize: pageSize,
    );

    // A newer search started while this one was in flight: drop this answer.
    if (token != _searchToken) return;
    (reset ? isLoading : isLoadingMore).value = false;

    result.fold(
      onSuccess: (page) {
        _page = page.page;
        total.value = page.total;
        results.addAll(page.items);
      },
      onFailure: (error) => searchError.value = error,
    );
  }

  Future<void> openRequest(AdminRequestType requestType, int requestId) async {
    detail.value = null;
    detailError.value = '';
    history.clear();
    historyError.value = '';
    isLoadingDetail.value = true;
    final result = await _repository.detail(requestType, requestId);
    isLoadingDetail.value = false;
    result.fold(
      onSuccess: (value) => detail.value = value,
      onFailure: (error) => detailError.value = error,
    );
  }

  // Corrections.

  /// Corrects one field of the opened request. Returns null when saved, else
  /// the reason it wasn't (shown in the sheet).
  Future<String?> editField(AdminField field,
          {required String? value, required String reason}) =>
      _save(
        reason,
        (type, requestId, reason) => _repository.editField(
          type,
          requestId,
          field.key,
          value: value?.trim().isEmpty ?? true ? null : value!.trim(),
          expected: field.rawValue,
          reason: reason,
        ),
      );

  /// Moves the opened request back one step, or undoes its cancel. Returns
  /// null when saved, else the reason it wasn't.
  Future<String?> applyStatusAction(AdminStatusAction action,
          {required String reason}) =>
      _save(
        reason,
        (type, requestId, reason) => _repository
            .applyStatusAction(type, requestId, action, reason: reason),
      );

  Future<String?> _save(
    String reason,
    Future<Result<AdminRequestDetail>> Function(
            AdminRequestType type, int requestId, String reason)
        send,
  ) async {
    final current = detail.value;
    final requestType = current?.type;
    if (current == null || requestType == null) {
      return 'Open the request again and retry.';
    }
    if (adminReasonError(reason) case final error?) return error;
    final result = await send(requestType, current.requestId, reason.trim());
    return result.fold(
      onSuccess: (updated) {
        detail.value = updated;
        _showStatusInResults(updated);
        return null;
      },
      onFailure: (error) => error,
    );
  }

  /// Keeps the search list behind the detail in step without a new search.
  void _showStatusInResults(AdminRequestDetail updated) {
    final index = results.indexWhere(
        (r) => r.type == updated.type && r.requestId == updated.requestId);
    if (index >= 0) results[index] = results[index].withStatus(updated.status);
  }

  Future<List<AdminOption>> clientOptions(String query) =>
      _repository.clientOptions(query);
  Future<List<AdminOption>> staffOptions() => _repository.staffOptions();
  Future<List<AdminOption>> vehicleOptions() => _repository.vehicleOptions();

  Future<void> loadHistory(AdminRequestType requestType, int requestId) async {
    historyError.value = '';
    isLoadingHistory.value = true;
    final result = await _repository.history(requestType, requestId);
    isLoadingHistory.value = false;
    result.fold(
      onSuccess: history.assignAll,
      onFailure: (error) => historyError.value = error,
    );
  }
}
