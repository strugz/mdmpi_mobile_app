import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/repositories/admin/admin_logistics_repository.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_reason.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

typedef AdminPhotoPicker = Future<Uint8List?> Function(ImageSource source);

/// The opened request's items, batches, document references, backloads and
/// photos. Every change returns null when saved, else why it wasn't.
class AdminRequestRowsController extends GetxController {
  AdminRequestRowsController({required AdminLogisticsRepository repository, AdminPhotoPicker? pickPhoto})
      : _repository = repository,
        pickPhoto = pickPhoto ?? _pickPhoto;

  final AdminLogisticsRepository _repository;
  final AdminPhotoPicker pickPhoto;

  final RxList<AdminRowGroup> groups = <AdminRowGroup>[].obs;
  final RxBool isLoading = false.obs;
  final RxString error = ''.obs;
  AdminRequestRef? _ref;

  /// Sized like the delivery proofs, so an upload stays small.
  static Future<Uint8List?> _pickPhoto(ImageSource source) async =>
      (await ImagePicker().pickImage(source: source, imageQuality: 70, maxWidth: 1600))?.readAsBytes();

  Future<void> open(AdminRequestRef ref) async {
    _ref = ref;
    groups.clear();
    error.value = '';
    isLoading.value = true;
    final result = await _repository.rows(ref.type, ref.requestId);
    if (_ref != ref) return;
    isLoading.value = false;
    result.fold(onSuccess: groups.assignAll, onFailure: (e) => error.value = e);
  }

  Future<String?> editField(AdminRowGroup group, AdminRow row, AdminField field,
          {required String? value, required String reason}) =>
      _save(
        reason,
        (ref, reason) => _repository.editRowField(
          ref.type,
          ref.requestId,
          group.kind,
          row.id,
          field.key,
          value: _blankToNull(value),
          expected: field.rawValue,
          reason: reason,
        ),
      );

  Future<String?> add(AdminRowGroup group,
          {required Map<String, String?> values, required String reason}) =>
      _save(
        reason,
        (ref, reason) => _repository.addRow(ref.type, ref.requestId, group.kind,
            values: values.map((key, value) => MapEntry(key, _blankToNull(value))),
            reason: reason),
      );

  Future<String?> remove(AdminRowGroup group, AdminRow row, {required String reason}) => _save(
        reason,
        (ref, reason) => _repository.removeRow(ref.type, ref.requestId, group.kind, row.id,
            expectedSummary: row.summary, reason: reason),
      );

  Future<Result<Uint8List>> photo(AdminRow row) async => _ref == null
      ? Result.failure('Open the request again and retry.')
      : _repository.photo(_ref!.type, _ref!.requestId, row.id);

  Future<String?> replacePhoto(AdminRow row, {required Uint8List? bytes, required String reason}) async =>
      bytes == null
          ? 'Pick a photo first.'
          : _save(
              reason,
              (ref, reason) => _repository.replacePhoto(ref.type, ref.requestId, row.id,
                  bytes: bytes, reason: reason),
            );

  Future<String?> _save(
    String reason,
    Future<Result<List<AdminRowGroup>>> Function(AdminRequestRef ref, String reason) send,
  ) async {
    final ref = _ref;
    if (ref == null) return 'Open the request again and retry.';
    if (adminReasonError(reason) case final error?) return error;
    final result = await send(ref, reason.trim());
    return result.fold(
      onSuccess: (updated) {
        if (_ref == ref) groups.assignAll(updated);
        return null;
      },
      onFailure: (e) => e,
    );
  }

  static String? _blankToNull(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
