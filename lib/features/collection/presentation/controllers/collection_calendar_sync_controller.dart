import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/helpers/network_manager.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_engagement_dao.dart';
import 'package:mdmpi_mobile_app/data/repositories/collection/collection_repository.dart';
import 'package:mdmpi_mobile_app/data/repositories/collection/team_activity_repository.dart';
import 'package:mdmpi_mobile_app/features/collection/mappers/team_engagement_archive_mapper.dart';
import 'package:mdmpi_mobile_app/features/collection/models/team_engagement.dart';

/// Loads one month of the collector's own feed.
typedef MonthFeedLoader = Future<Result<TeamActivityFeed>> Function(
    {required DateTime from, required DateTime to, String? collector});

/// Writes one synced month into the archive.
typedef MonthSyncWriter = Future<Result<int>> Function(
    {required DateTime month, required List<CollectionEngagementRecord> records});

/// Keeps the calendar's archive caught up with the server, one month at a
/// time: open or swipe to a month and its engagements are fetched from the
/// team feed and merged in as SYNC rows, so the phone shows what the printed
/// Collection Calendar shows — work on settled invoices, work from another
/// device, work from before a reinstall.
///
/// Online only, and quiet about it: offline or on a failed fetch the calendar
/// keeps showing what the archive already has, and the month is tried again
/// the next time it is opened. A month that synced is not fetched again this
/// session, except the current month, which re-syncs with every download so
/// Download Bucket also refreshes today.
class CollectionCalendarSyncController extends GetxController {
  CollectionCalendarSyncController({
    MonthFeedLoader? loadFeed,
    MonthSyncWriter? applySync,
    String Function()? collectorCode,
    Future<bool> Function()? isOnline,
  })  : _loadFeed = loadFeed ?? _loadFromFeed,
        _applySync = applySync ?? _applyToRepository,
        _collectorCode = collectorCode ?? _defaultCode,
        _isOnline = isOnline ?? _defaultOnline;

  static CollectionCalendarSyncController get instance => Get.find();

  final MonthFeedLoader _loadFeed;
  final MonthSyncWriter _applySync;
  final String Function() _collectorCode;
  final Future<bool> Function() _isOnline;

  /// `yyyy-MM` keys being fetched right now; the month header's spinner.
  final RxSet<String> syncingMonths = <String>{}.obs;

  /// Months that synced this session. Successes only: a failure is forgotten,
  /// so the next swipe to the month tries again.
  final Set<String> _syncedThisSession = {};

  static String monthKey(DateTime m) =>
      '${m.year.toString().padLeft(4, '0')}-'
      '${m.month.toString().padLeft(2, '0')}';

  @override
  void onInit() {
    super.onInit();
    // Every download path bumps localDataVersion, so this is "Download Bucket
    // also re-syncs the current month" without touching the download itself.
    if (Get.isRegistered<CollectionRepository>()) {
      ever(CollectionRepository.instance.localDataVersion,
          (_) => ensureMonthSynced(DateTime.now(), force: true));
    }
  }

  /// Fetch [month]'s engagements from the server and merge them into the
  /// archive, unless this session already has (or [force]). Never throws and
  /// never surfaces an error: the calendar is usable offline and stays so.
  Future<void> ensureMonthSynced(DateTime month, {bool force = false}) async {
    final key = monthKey(month);
    if (syncingMonths.contains(key)) return;
    if (!force && _syncedThisSession.contains(key)) return;

    final collector = _collectorCode().trim();
    if (collector.isEmpty) return;
    if (!await _isOnline()) return;

    syncingMonths.add(key);
    try {
      final first = DateTime(month.year, month.month, 1);
      final last = DateTime(month.year, month.month + 1, 0);
      final feed =
          await _loadFeed(from: first, to: last, collector: collector);
      await feed.fold<Future<void>>(
        onSuccess: (f) async {
          final records = TeamEngagementArchiveMapper.toArchive(
            f.engagements,
            collectorCode: collector,
            onSkipped: (n) => logDebug(
                '[CollectionCalendarSyncController] $key: $n row(s) skipped'),
          );
          final written = await _applySync(month: month, records: records);
          written.fold(
            onSuccess: (removed) {
              _syncedThisSession.add(key);
              logDebug('[CollectionCalendarSyncController] $key synced: '
                  '${records.length} row(s), $removed stale cop(ies) dropped');
            },
            onFailure: (e) =>
                logDebug('[CollectionCalendarSyncController] $key: $e'),
          );
        },
        onFailure: (e) async =>
            logDebug('[CollectionCalendarSyncController] $key: $e'),
      );
    } finally {
      syncingMonths.remove(key);
    }
  }

  static Future<Result<TeamActivityFeed>> _loadFromFeed(
          {required DateTime from, required DateTime to, String? collector}) =>
      TeamActivityRepository.instance
          .load(from: from, to: to, collector: collector);

  static Future<Result<int>> _applyToRepository(
          {required DateTime month,
          required List<CollectionEngagementRecord> records}) =>
      CollectionRepository.instance
          .applyMonthSync(month: month, records: records);

  static String _defaultCode() => Get.isRegistered<CollectionRepository>()
      ? CollectionRepository.instance.collectorCode
      : '';

  static Future<bool> _defaultOnline() => Get.isRegistered<NetworkManager>()
      ? NetworkManager.instance.isConnected()
      : Future.value(false);
}
