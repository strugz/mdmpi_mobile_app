import 'package:mdmpi_mobile_app/base/utils/logger.dart';

/// Runs an action again after a short wait when it throws.
///
/// For work that fails for a moment and then succeeds, such as a SQLite write
/// that meets another writer. One attempt, then one more after each of
/// [delays]; the last failure is rethrown.
class BRetry {
  BRetry._();

  static const List<Duration> shortWaits = [
    Duration(milliseconds: 300),
    Duration(seconds: 1),
  ];

  static Future<T> run<T>(
    Future<T> Function() action, {
    List<Duration> delays = shortWaits,
    String label = 'action',
  }) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await action();
      } catch (e) {
        if (attempt >= delays.length) rethrow;
        logDebug('BRetry: $label failed (attempt ${attempt + 1}), '
            'retrying in ${delays[attempt].inMilliseconds} ms: $e');
        await Future<void>.delayed(delays[attempt]);
      }
    }
  }
}
