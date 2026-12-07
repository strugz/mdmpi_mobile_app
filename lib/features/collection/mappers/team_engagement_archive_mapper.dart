import 'package:mdmpi_mobile_app/base/utils/formatters/formatters.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_engagement_dao.dart';
import 'package:mdmpi_mobile_app/features/collection/models/team_engagement.dart';

/// Turns one month of the server's team feed into archive rows, so the
/// calendar's month sync can recover history this phone never recorded: work
/// on settled invoices, work from another device, work from before a
/// reinstall.
///
/// Pure: feed rows in, [CollectionEngagementRecord]s out, every one marked
/// [CollectionEngagementRecord.sourceSync]. The mapping mirrors what
/// `CollectionRepository._backfill` writes from the bucket cache, so a synced
/// month groups on the calendar exactly like a locally recorded one:
///
///  * `Engagement` with an invoice → `INVOICE` (outcome, amount, cheque,
///    settled);
///  * `Engagement` without one (a deferral or Clear) → `ACCOUNT`. The feed
///    does not carry which invoices a deferral released, so [documentIds]
///    stays empty and the card's "N invoices" count is absent for
///    other-device deferrals;
///  * `Activity` (CWT Pick-up, Routing of Documents, …) → `OFFICE`;
///  * `Deposit` → `OFFICE` with status `Deposit`, as the local form records
///    it. The deposit's reference number rides in [checkNumber].
///
/// Advances are not in the feed until they are applied (they come back as
/// "Advanced Payment Applied" engagements); this device's own `ADVANCE` rows
/// keep covering the rest.
///
/// The server echoes each engagement's uploaded date string verbatim, so a
/// row this device uploaded builds the same [localRef] as its LOCAL twin and
/// the DAO can keep the recorded one.
class TeamEngagementArchiveMapper {
  TeamEngagementArchiveMapper._();

  /// [skipped], when given, receives how many rows had no readable date and
  /// are not in the result.
  static List<CollectionEngagementRecord> toArchive(
    List<TeamEngagement> rows, {
    required String collectorCode,
    void Function(int skipped)? onSkipped,
  }) {
    final records = <CollectionEngagementRecord>[];
    var skipped = 0;
    final now = DateTime.now().toIso8601String();

    for (final row in rows) {
      final engagedOn = BFormatter.localDayKey(row.date);
      if (engagedOn == null) {
        skipped++;
        continue;
      }

      final String kind;
      final String itemId;
      final String status;
      String? bankName;
      String? checkNumber;
      String? checkDate;
      var settled = false;

      switch (row.kind) {
        case 'Engagement':
          if (row.documentId.isNotEmpty) {
            kind = 'INVOICE';
            itemId = row.documentId;
            settled = row.settled;
          } else {
            kind = 'ACCOUNT';
            itemId = '';
          }
          status = row.status.isNotEmpty ? row.status : row.activityType;
          bankName = row.bankName;
          checkNumber = row.checkNo;
          checkDate = row.checkDate;
        case 'Activity':
          kind = 'OFFICE';
          itemId = '';
          status = row.activityType;
        case 'Deposit':
          kind = 'OFFICE';
          itemId = '';
          status = 'Deposit';
          bankName = row.bankName;
          checkNumber = row.referenceNo;
        default:
          // A kind this build does not know (a newer server): leave it out
          // rather than file it under the wrong one.
          skipped++;
          continue;
      }

      final subjectId = itemId.isEmpty ? row.clientCode : itemId;
      records.add(CollectionEngagementRecord(
        localRef: CollectionEngagementRecord.buildLocalRef(
          kind: kind,
          subjectId: subjectId,
          engagedAt: row.date,
        ),
        collectorCode: collectorCode,
        collectorName: row.collectorLabel,
        kind: kind,
        itemId: itemId,
        clientId: row.clientCode,
        clientName: row.clientName,
        engagedAt: row.date,
        engagedOn: engagedOn,
        status: status,
        remarks: row.remarks,
        amount: row.amount,
        bankName: bankName,
        checkNumber: checkNumber,
        checkDate: checkDate,
        purposeOfVisit: row.purposeOfVisit,
        createdAt: now,
        source: CollectionEngagementRecord.sourceSync,
        settled: settled,
      ));
    }

    if (skipped > 0) onSkipped?.call(skipped);
    return records;
  }
}
