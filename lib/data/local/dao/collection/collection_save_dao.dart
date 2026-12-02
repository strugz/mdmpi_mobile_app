import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_dao.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_engagement_dao.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_pending_dao.dart';
import 'package:mdmpi_mobile_app/features/collection/models/collection_item_model.dart';
import 'package:sqflite/sqflite.dart';

/// Saves a collection on an invoice as one unit: the invoice's new balance,
/// the collector's own record of it (Collected this Month, the calendar) and
/// the change queued for upload.
///
/// They used to be three separate writes, the queue last. When the queue
/// write did not happen (the app closed while it waited for a location fix,
/// or the insert failed and was only logged), the phone showed the invoice
/// paid and the collection in the month, Upload had nothing to send, and the
/// next download brought the invoice back unpaid. Now all three land or none
/// does, and a failure reaches the caller.
class CollectionSaveDao {
  CollectionSaveDao(this.db);

  final Database db;

  Future<void> commitInvoiceWork({
    required List<CollectionItemModel> items,
    required List<CollectionEngagementRecord> records,
    required List<PendingChange> changes,
  }) {
    final itemDao = CollectionDao(db);
    final archiveDao = CollectionEngagementDao(db);
    final pendingDao = CollectionPendingDao(db);
    return db.transaction((txn) async {
      for (final item in items) {
        await itemDao.updateCollectionItem(item, executor: txn);
      }
      await archiveDao.upsertAll(records, executor: txn);
      for (final change in changes) {
        await pendingDao.addPendingChange(change, executor: txn);
      }
    });
  }
}
