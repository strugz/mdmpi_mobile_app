import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_engagement_dao.dart';
import 'package:mdmpi_mobile_app/data/repositories/collection/collection_repository.dart';
import 'package:mdmpi_mobile_app/features/collection/models/team_engagement.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/controllers/collection_calendar_sync_controller.dart';

/// The calendar's month sync. What these protect: moving to a month loads it
/// from the server exactly once per session, quietly skips when offline or
/// failing (the archive's own rows stay on screen), and tries a failed month
/// again the next time it is opened.

class _Harness {
  _Harness({this.online = true, this.failFeed = false});

  bool online;
  bool failFeed;
  int fetches = 0;
  int writes = 0;
  List<CollectionEngagementRecord> lastWritten = const [];
  DateTime? lastFrom;
  DateTime? lastTo;

  /// Completes the fetch when [release] is called, so a test can look at the
  /// controller mid-sync.
  Completer<void>? gate;

  late final controller = CollectionCalendarSyncController(
    collectorCode: () => 'EMP1',
    isOnline: () async => online,
    loadFeed: ({required from, required to, collector}) async {
      fetches++;
      lastFrom = from;
      lastTo = to;
      if (gate != null) await gate!.future;
      if (failFeed) return Result.failure('server down');
      return Result.success(TeamActivityFeed(
        from: '',
        to: '',
        engagements: [
          TeamEngagement(
            kind: 'Engagement',
            id: 1,
            collectorCode: 'EMP1',
            documentId: 'S1',
            status: 'Collected',
            amount: 900,
            date: '2026-11-19T10:15:00',
          ),
        ],
      ));
    },
    applySync: ({required month, required records}) async {
      writes++;
      lastWritten = records;
      return Result.success(0);
    },
  );
}

void main() {
  final november = DateTime(2026, 11, 15);

  tearDown(Get.reset);

  test('fetches the month once per session, mapped rows and all', () async {
    final h = _Harness();
    await h.controller.ensureMonthSynced(november);
    await h.controller.ensureMonthSynced(november);
    await h.controller.ensureMonthSynced(DateTime(2026, 11, 1));

    expect(h.fetches, 1);
    expect(h.writes, 1);
    expect(h.lastFrom, DateTime(2026, 11, 1));
    expect(h.lastTo, DateTime(2026, 11, 30));
    final record = h.lastWritten.single;
    expect(record.kind, 'INVOICE');
    expect(record.source, CollectionEngagementRecord.sourceSync);
    expect(record.collectorCode, 'EMP1');
  });

  test('force refetches a month this session already has', () async {
    final h = _Harness();
    await h.controller.ensureMonthSynced(november);
    await h.controller.ensureMonthSynced(november, force: true);
    expect(h.fetches, 2);
  });

  test('offline is a quiet no: no fetch, nothing marked synced', () async {
    final h = _Harness(online: false);
    await h.controller.ensureMonthSynced(november);
    expect(h.fetches, 0);

    // Back online, the same month loads.
    h.online = true;
    await h.controller.ensureMonthSynced(november);
    expect(h.fetches, 1);
  });

  test('a failed fetch writes nothing and is tried again next time', () async {
    final h = _Harness(failFeed: true);
    await h.controller.ensureMonthSynced(november);
    expect(h.writes, 0);

    h.failFeed = false;
    await h.controller.ensureMonthSynced(november);
    expect(h.fetches, 2);
    expect(h.writes, 1);
  });

  test('the header\'s spinner follows the fetch', () async {
    final h = _Harness();
    h.gate = Completer<void>();

    final sync = h.controller.ensureMonthSynced(november);
    await Future<void>.delayed(Duration.zero);
    expect(h.controller.syncingMonths, contains('2026-11'));

    h.gate!.complete();
    await sync;
    expect(h.controller.syncingMonths, isEmpty);
  });

  test('a second ask while the month is mid-fetch is ignored', () async {
    final h = _Harness();
    h.gate = Completer<void>();

    final first = h.controller.ensureMonthSynced(november);
    await Future<void>.delayed(Duration.zero);
    await h.controller.ensureMonthSynced(november);
    expect(h.fetches, 1);

    h.gate!.complete();
    await first;
  });

  test('a download re-syncs the current month', () async {
    final repo = Get.put(CollectionRepository());
    final h = _Harness();
    Get.put(h.controller); // onInit wires the localDataVersion listener

    await h.controller.ensureMonthSynced(DateTime.now());
    expect(h.fetches, 1);

    repo.localDataVersion.value++;
    await Future<void>.delayed(Duration.zero);
    expect(h.fetches, 2, reason: 'force: the month was already synced');
  });
}
