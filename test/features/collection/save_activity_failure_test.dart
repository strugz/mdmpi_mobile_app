import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/data/repositories/collection/collection_repository.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/collection_status_colors.dart';
import 'package:mdmpi_mobile_app/features/collection/models/collection_item_model.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/controllers/collection_activity_controller.dart';
import 'package:mdmpi_mobile_app/features/logistics/models/client_model.dart';

/// A collection that could not be saved must not look saved: the screen says
/// "Not saved" and the invoice stays as it was, so the collector records it
/// again instead of believing it is on its way to the server.

final _client = ClientModel(
    id: 'C1',
    code: 'NCR-1',
    name: 'Hospital A',
    address: '',
    contact: '',
    emailAddress: '');

CollectionItemModel _invoice(String id, double due) => CollectionItemModel(
      id: id,
      client: _client,
      bpCode: 'NCR-1',
      toBeCollected: due,
      assignedAt: '2026-12-02T08:00:00',
    );

class _FailingRepo extends CollectionRepository {
  @override
  String get collectorName => 'Dela Cruz';

  @override
  Future<void> saveActivity({
    required String id,
    required String status,
    required String remarks,
    double? totalCollected,
    String? bankName,
    String? checkNumber,
    String? checkDate,
    String? purposeOfVisit,
    bool silent = false,
  }) async =>
      throw Exception('queue write failed');

  @override
  Future<void> saveBatchActivity({
    required List<String> ids,
    required Map<String, String> statuses,
    required Map<String, String> remarks,
    required Map<String, double> amounts,
    double totalAmountReceived = 0,
    String? bankName,
    String? checkNumber,
    String? checkDate,
    String? purposeOfVisit,
    bool silent = false,
  }) async =>
      throw Exception('queue write failed');
}

class _Activity extends CollectionActivityController {
  _Activity(this._repo);
  final _FailingRepo _repo;

  @override
  // ignore: must_call_super
  void onInit() => repository = _repo;
}

void main() {
  tearDown(Get.reset);

  _Activity controller() =>
      Get.put<CollectionActivityController>(_Activity(_FailingRepo()))
          as _Activity;

  test('a full payment that was not saved stays unpaid on screen', () async {
    final c = controller();
    c.activityItems.assignAll([_invoice('SI-1', 14353.69)]);

    final saved = await c.saveActivity(
        id: 'SI-1',
        status: CollectionStatusColors.statusCollected,
        remarks: 'Collected',
        totalCollected: 14353.69);

    expect(saved, isFalse);
    expect(c.activityItems.single.toBeCollected, 14353.69);
    expect(c.bucketItems, isEmpty, reason: 'not moved out as paid');
    expect(c.errorMessage.value, isNotNull);
  });

  test('a batch that was not saved leaves every invoice as it was', () async {
    final c = controller();
    c.activityItems.assignAll([_invoice('B1', 800), _invoice('B2', 200)]);

    final saved = await c.saveBatchActivity(
      ids: ['B1', 'B2'],
      statuses: {
        'B1': CollectionStatusColors.statusCollected,
        'B2': CollectionStatusColors.statusCollected,
      },
      remarks: const {},
      amounts: {'B1': 800, 'B2': 200},
      totalAmountReceived: 1000,
    );

    expect(saved, isFalse);
    expect(c.activityItems.map((i) => i.toBeCollected), [800, 200]);
    expect(c.bucketItems, isEmpty);
  });
}
