import 'package:flutter_test/flutter_test.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_dao.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_engagement_dao.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_pending_dao.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_save_dao.dart';
import 'package:mdmpi_mobile_app/data/local/db_schema.dart';
import 'package:mdmpi_mobile_app/features/collection/models/collection_history_model.dart';
import 'package:mdmpi_mobile_app/features/collection/models/collection_item_model.dart';
import 'package:mdmpi_mobile_app/features/logistics/models/client_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A collection is saved whole or not at all: the invoice's new balance, the
/// collector's record of it and the queued upload. A paid invoice with
/// nothing queued is how SI #700014653 went back to unpaid on the next
/// download (2026-12-02).

final _client = ClientModel(
    id: 'C1',
    code: 'NCR-1',
    name: 'Hospital A',
    address: '',
    contact: '',
    emailAddress: '');

CollectionItemModel _invoice(double due) => CollectionItemModel(
      id: 'SI-1',
      client: _client,
      bpCode: 'NCR-1',
      toBeCollected: due,
    );

CollectionEngagementRecord _record() => CollectionEngagementRecord(
      localRef: CollectionEngagementRecord.buildLocalRef(
          kind: 'INVOICE', subjectId: 'SI-1', engagedAt: '2026-12-02T10:00:00'),
      collectorCode: 'jay',
      collectorName: 'Dela Cruz',
      kind: 'INVOICE',
      itemId: 'SI-1',
      clientId: 'C1',
      clientName: 'Hospital A',
      engagedAt: '2026-12-02T10:00:00',
      engagedOn: '2026-12-02',
      status: 'Collected',
      amount: 1000,
      createdAt: '2026-12-02T10:00:00',
      settled: true,
    );

PendingChange _change() => PendingChange(
      operation: 'SAVE_ACTIVITY',
      payload: '{"Operation":"SAVE_ACTIVITY","ItemId":"SI-1","AmountCollected":1000}',
      itemId: 'SI-1',
      createdAt: '2026-12-02T10:00:00',
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;

  setUp(() async {
    db = await openDatabase(inMemoryDatabasePath, version: 1,
        onCreate: (db, _) async => ensureCollectionTables(db));
    await CollectionDao(db).insertCollectionItems([_invoice(1000)]);
  });

  tearDown(() => db.close());

  CollectionItemModel paid() => _invoice(0).copyWith(
        totalCollected: 1000,
        history: [
          CollectionHistoryModel(
            date: '2026-12-02T10:00:00',
            collectorName: 'Dela Cruz',
            status: 'Collected',
            remarks: '',
            totalCollected: 1000,
          ),
        ],
      );

  test('saves the balance, the record and the upload together', () async {
    await CollectionSaveDao(db).commitInvoiceWork(
        items: [paid()], records: [_record()], changes: [_change()]);

    final item = await CollectionDao(db).getCollectionItemById('SI-1');
    expect(item!.toBeCollected, 0);
    expect(item.history, hasLength(1));
    expect(await CollectionEngagementDao(db).getAll('jay'), hasLength(1));
    final queued = await CollectionPendingDao(db).getPendingChanges();
    expect(queued.single.itemId, 'SI-1');
  });

  test('when the upload cannot be queued, nothing is saved', () async {
    await db.execute('DROP TABLE a_tblCollectionPending');

    await expectLater(
        CollectionSaveDao(db).commitInvoiceWork(
            items: [paid()], records: [_record()], changes: [_change()]),
        throwsA(isA<DatabaseException>()));

    final item = await CollectionDao(db).getCollectionItemById('SI-1');
    expect(item!.toBeCollected, 1000, reason: 'still unpaid on the phone');
    expect(item.history, isEmpty);
    expect(await CollectionEngagementDao(db).getAll('jay'), isEmpty,
        reason: 'not in Collected this Month either');
  });
}
