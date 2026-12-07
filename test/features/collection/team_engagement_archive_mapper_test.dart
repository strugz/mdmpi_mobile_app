import 'package:flutter_test/flutter_test.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_engagement_dao.dart';
import 'package:mdmpi_mobile_app/features/collection/mappers/team_engagement_archive_mapper.dart';
import 'package:mdmpi_mobile_app/features/collection/models/team_engagement.dart';

/// The month sync's mapping of the server's team feed into archive rows. What
/// these protect: a synced month groups on the calendar exactly like a month
/// this phone recorded itself.

TeamEngagement _feedRow({
  String kind = 'Engagement',
  int id = 1,
  String documentId = '',
  String activityType = 'Field',
  String status = '',
  double amount = 0,
  String date = '2026-11-19T10:15:00',
  String remarks = '',
  String? purposeOfVisit,
  String? bankName,
  String? referenceNo,
  String? checkNo,
  String? checkDate,
  bool settled = false,
}) =>
    TeamEngagement(
      kind: kind,
      id: id,
      collectorCode: 'EMP1',
      collectorName: 'Juan',
      clientCode: 'NCR-300',
      clientName: 'Hospital A',
      documentId: documentId,
      activityType: activityType,
      status: status,
      amount: amount,
      date: date,
      remarks: remarks,
      purposeOfVisit: purposeOfVisit,
      bankName: bankName,
      referenceNo: referenceNo,
      checkNo: checkNo,
      checkDate: checkDate,
      settled: settled,
    );

List<CollectionEngagementRecord> _map(List<TeamEngagement> rows,
        {void Function(int)? onSkipped}) =>
    TeamEngagementArchiveMapper.toArchive(rows,
        collectorCode: 'EMP1', onSkipped: onSkipped);

void main() {
  test('an invoice engagement becomes an INVOICE row, cheque and all', () {
    final record = _map([
      _feedRow(
        documentId: 'S1',
        status: 'Collected',
        amount: 900,
        bankName: 'BDO',
        checkNo: 'C-900',
        checkDate: '2026-11-19',
        purposeOfVisit: 'Follow up',
        settled: true,
      )
    ]).single;

    expect(record.kind, 'INVOICE');
    expect(record.itemId, 'S1');
    expect(record.clientId, 'NCR-300');
    expect(record.clientName, 'Hospital A');
    expect(record.status, 'Collected');
    expect(record.amount, 900);
    expect(record.bankName, 'BDO');
    expect(record.checkNumber, 'C-900');
    expect(record.checkDate, '2026-11-19');
    expect(record.purposeOfVisit, 'Follow up');
    expect(record.settled, isTrue);
    expect(record.collectorCode, 'EMP1');
    expect(record.source, CollectionEngagementRecord.sourceSync);
    expect(record.engagedAt, '2026-11-19T10:15:00');
    expect(record.engagedOn, '2026-11-19');
    expect(record.localRef, 'INVOICE|S1|2026-11-19T10:15:00',
        reason: 'the same ref the phone built when it recorded the visit, '
            'so the LOCAL twin wins the collision');
  });

  test('an account-level engagement (a deferral) becomes an ACCOUNT row', () {
    final record = _map([
      _feedRow(activityType: 'Deferred', status: 'Refused to Pay')
    ]).single;

    expect(record.kind, 'ACCOUNT');
    expect(record.itemId, '');
    expect(record.status, 'Refused to Pay');
    expect(record.settled, isFalse);
    expect(record.documentIds, isEmpty,
        reason: 'the feed does not carry which invoices it released');
    expect(record.localRef, 'ACCOUNT|NCR-300|2026-11-19T10:15:00');
  });

  test('a status-less engagement falls back to its activity type', () {
    final record =
        _map([_feedRow(documentId: 'S3', activityType: 'Reconciliation')])
            .single;
    expect(record.status, 'Reconciliation',
        reason: 'so reconciliationMerge folds it like a local one');
  });

  test('an activity becomes an OFFICE row', () {
    final record =
        _map([_feedRow(kind: 'Activity', activityType: 'CWT Pick-up')]).single;
    expect(record.kind, 'OFFICE');
    expect(record.status, 'CWT Pick-up');
  });

  test('a deposit becomes an OFFICE Deposit, reference in checkNumber', () {
    final record = _map([
      _feedRow(
          kind: 'Deposit',
          activityType: 'Deposit',
          amount: 2500,
          bankName: 'BPI',
          referenceNo: '1254897')
    ]).single;

    expect(record.kind, 'OFFICE');
    expect(record.status, 'Deposit');
    expect(record.amount, 2500);
    expect(record.bankName, 'BPI');
    expect(record.checkNumber, '1254897');
  });

  test('a row with no readable date is left out, and counted', () {
    int? skipped;
    final records = _map(
      [_feedRow(date: ''), _feedRow(documentId: 'S1')],
      onSkipped: (n) => skipped = n,
    );
    expect(records.map((r) => r.itemId), ['S1']);
    expect(skipped, 1);
  });

  test('a kind this build does not know is left out, not misfiled', () {
    int? skipped;
    final records =
        _map([_feedRow(kind: 'Advance')], onSkipped: (n) => skipped = n);
    expect(records, isEmpty);
    expect(skipped, 1);
  });

  test('the new feed keys parse, and an older server reads as absent', () {
    final row = TeamEngagement.fromJson(const {
      'Kind': 'Engagement',
      'Id': 7,
      'CollectorCode': 'EMP1',
      'DocumentId': 'S1',
      'Date': '2026-11-19T10:15:00',
      'CheckNo': 'C-900',
      'CheckDate': '2026-11-19',
      'Settled': true,
    });
    expect(row.checkNo, 'C-900');
    expect(row.checkDate, '2026-11-19');
    expect(row.settled, isTrue);

    final old = TeamEngagement.fromJson(const {
      'Kind': 'Engagement',
      'Id': 8,
      'CollectorCode': 'EMP1',
      'Date': '2026-11-19T10:15:00',
    });
    expect(old.checkNo, isNull);
    expect(old.checkDate, isNull);
    expect(old.settled, isFalse);
  });
}
