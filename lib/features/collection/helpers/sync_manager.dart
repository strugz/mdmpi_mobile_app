import 'dart:async';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/helpers/network_manager.dart';
import 'package:mdmpi_mobile_app/base/utils/logger.dart';
import 'package:mdmpi_mobile_app/data/local/database_helper.dart';
import 'package:mdmpi_mobile_app/data/local/dao/collection/collection_pending_dao.dart';
import 'package:mdmpi_mobile_app/data/repositories/collection/collection_repository.dart';
import 'package:mdmpi_mobile_app/data/services/outbox/recon_attachment_sync_service.dart';
import 'package:mdmpi_mobile_app/features/collection/helpers/upload_reminder.dart';

/// Manages syncing of pending collection changes to the server.
///
/// Responsibilities:
/// - Queue pending changes (CREATE, UPDATE, CLAIM, SAVE_ACTIVITY)
/// - Retry with exponential backoff on failure
/// - Expose sync status observable (idle, syncing, failed)
/// - Listen for network connectivity and trigger sync
class SyncManager extends GetxController {
  static SyncManager get instance => Get.find();

  CollectionPendingDao? _pendingDao;

  /// Observable sync status: 'idle' | 'syncing' | 'failed' | 'error:<message>'
  final RxString syncStatus = 'idle'.obs;

  /// Observable: true if syncing, false otherwise
  final RxBool isSyncing = false.obs;

  /// Observable: true if there are pending changes
  final RxBool hasPendingChanges = false.obs;

  /// Observable: number of pending (un-uploaded) changes
  final RxInt pendingCount = 0.obs;

  /// Observable: error message if sync failed
  final RxnString syncErrorMessage = RxnString();

  /// Upload All progress: changes answered so far, of [uploadTotal].
  final RxInt uploadDone = 0.obs;
  final RxInt uploadTotal = 0.obs;

  /// The last run stopped part-way (no connection, a server error); it is
  /// resumed by itself when the phone is back online ([_resumeWhenOnline]).
  final RxBool uploadInterrupted = false.obs;

  /// The last Upload All run, for the screen's banner; null before one.
  final Rxn<CollectionUploadResult> lastUploadResult =
      Rxn<CollectionUploadResult>();

  Worker? _onlineWorker;

  /// Retry configuration
  static const int maxRetries = 3;
  static const Duration initialRetryDelay = Duration(seconds: 5);

  /// Lazy getter for PendingDao
  Future<CollectionPendingDao> get _dao async {
    if (_pendingDao != null) return _pendingDao!;
    final db = await DatabaseHelper.instance.database;
    _pendingDao = CollectionPendingDao(db);
    return _pendingDao!;
  }

  @override
  void onInit() {
    super.onInit();
    _updatePendingStatus();
    _resumeWhenOnline();
  }

  @override
  void onClose() {
    _onlineWorker?.dispose();
    super.onClose();
  }

  /// A run the connection cut picks up where it stopped once the phone is
  /// online again: what was sent stays sent, the rest goes.
  void _resumeWhenOnline() {
    if (!Get.isRegistered<NetworkManager>()) return;
    _onlineWorker = ever<bool>(NetworkManager.instance.isOnline, (online) {
      if (online && uploadInterrupted.value && !isSyncing.value) {
        logDebug('SyncManager: back online, resuming the upload');
        unawaited(uploadAll());
      }
    });
  }

  /// Update pending changes status observable.
  Future<void> _updatePendingStatus() async {
    final dao = await _dao;
    final count = await dao.getPendingChangeCount();
    pendingCount.value = count;
    hasPendingChanges.value = count > 0;
    logDebug('SyncManager: $count pending changes');
    // The 17:00 nudge follows the queue: on while anything waits, off once
    // it is uploaded or discarded.
    if (Get.isRegistered<BUploadReminder>()) {
      unawaited(Get.find<BUploadReminder>().sync(count));
    }
  }

  /// Re-read the queue count after a change was queued elsewhere (in the
  /// same transaction as the work it uploads).
  Future<void> refreshPendingStatus() => _updatePendingStatus();

  /// Queue a pending change for later sync.
  Future<void> queueChange({
    required String operation,
    required String payload,
    String? itemId,
  }) async {
    try {
      final dao = await _dao;
      final now = DateTime.now().toIso8601String();
      final change = PendingChange(
        operation: operation,
        payload: payload,
        itemId: itemId,
        createdAt: now,
      );

      await dao.addPendingChange(change);
      await _updatePendingStatus();
      logDebug('SyncManager: Queued $operation for $itemId');
    } catch (e) {
      logDebug('SyncManager.queueChange error: $e');
    }
  }

  /// Upload all pending changes (end-of-day "Upload All"), a batch at a
  /// time, with progress in [uploadDone] / [uploadTotal]. Delegates the HTTP
  /// push and queue bookkeeping to [CollectionRepository.uploadAll].
  ///
  /// Returns the run's result, or null when it could not start (offline, or
  /// one already running); details land in [syncErrorMessage]. A run that
  /// stopped part-way sets [uploadInterrupted] and resumes by itself when
  /// the phone is back online.
  Future<CollectionUploadResult?> uploadAll() async {
    if (isSyncing.value) return null;
    final isConnected = await NetworkManager.instance.isConnected();
    if (!isConnected) {
      syncStatus.value = 'idle (offline)';
      syncErrorMessage.value = 'No internet connection.';
      if (pendingCount.value > 0) uploadInterrupted.value = true;
      logDebug('SyncManager: Offline, cannot upload');
      return null;
    }

    isSyncing.value = true;
    syncStatus.value = 'syncing';
    syncErrorMessage.value = null;
    uploadDone.value = 0;
    uploadTotal.value = pendingCount.value;

    try {
      final result = await CollectionRepository.instance.uploadAll(
        onProgress: (done, total) {
          uploadDone.value = done;
          uploadTotal.value = total;
        },
      );
      await _updatePendingStatus();
      uploadInterrupted.value = result.interrupted;
      lastUploadResult.value = result;
      // The upload is what puts reconciliation cases on the server; their
      // photos can follow now instead of waiting for the next app resume.
      if (result.accepted > 0 &&
          Get.isRegistered<ReconAttachmentSyncService>()) {
        unawaited(ReconAttachmentSyncService.instance.flushNow());
      }

      if (result.interrupted) {
        syncStatus.value = 'interrupted';
        syncErrorMessage.value = result.error;
      } else if (hasPendingChanges.value) {
        syncStatus.value = 'failed';
        syncErrorMessage.value =
            'Uploaded ${result.accepted}. ${result.rejectedCount} rejected — review and retry or discard.';
      } else {
        syncStatus.value = 'idle';
        syncErrorMessage.value = null;
      }
      return result;
    } catch (e) {
      syncStatus.value = 'error';
      syncErrorMessage.value = 'Upload failed: $e';
      uploadInterrupted.value = true;
      logDebug('SyncManager.uploadAll error: $e');
      return null;
    } finally {
      isSyncing.value = false;
    }
  }

  /// Backwards-compatible alias for [uploadAll]; returns true when the queue is
  /// fully drained.
  Future<bool> trySync() async {
    final result = await uploadAll();
    return result != null && !hasPendingChanges.value;
  }

  /// Clear a pending change (e.g., if user discards a change).
  Future<void> discardChange(int pendingId) async {
    try {
      final dao = await _dao;
      await dao.removePendingChange(pendingId);
      await _updatePendingStatus();
      logDebug('SyncManager: Discarded pending change $pendingId');
    } catch (e) {
      logDebug('SyncManager.discardChange error: $e');
    }
  }

  /// Clear all pending changes.
  Future<void> discardAllChanges() async {
    try {
      final dao = await _dao;
      await dao.clearAllPendingChanges();
      await _updatePendingStatus();
      logDebug('SyncManager: Cleared all pending changes');
    } catch (e) {
      logDebug('SyncManager.discardAllChanges error: $e');
    }
  }

  /// Get count of pending changes.
  Future<int> getPendingChangeCount() async {
    final dao = await _dao;
    return await dao.getPendingChangeCount();
  }

  /// Debug: Print sync status and pending changes.
  Future<void> printSyncInfo() async {
    try {
      final dao = await _dao;
      final count = await dao.getPendingChangeCount();
      final changes = await dao.getPendingChanges();

      logDebug('=== SyncManager Status ===');
      logDebug('Sync Status: ${syncStatus.value}');
      logDebug('Is Syncing: ${isSyncing.value}');
      logDebug('Pending Changes: $count');
      if (changes.isNotEmpty) {
        for (final change in changes.take(5)) {
          logDebug(
              '  - ${change.operation} for ${change.itemId} (retry: ${change.retryCount})');
        }
      }
      logDebug('==========================');
    } catch (e) {
      logDebug('SyncManager.printSyncInfo error: $e');
    }
  }
}
