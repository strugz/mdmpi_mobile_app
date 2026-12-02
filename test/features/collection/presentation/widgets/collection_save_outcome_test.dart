import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/features/collection/presentation/widgets/collection_save_outcome.dart';

/// The save screens close at once and report afterwards. These check the
/// report waits for the save, and that it does not run a retry by itself:
/// Retry is the collector's tap.
void main() {
  setUp(() => Get.testMode = true);

  test('waits for the save before reporting', () async {
    var finished = false;
    var retries = 0;
    await CollectionSaveOutcome.report(
      Future(() {
        finished = true;
        return true;
      }),
      retry: () async {
        retries++;
        return true;
      },
      savedMessage: 'Saved',
      notSavedMessage: 'Not saved',
    );
    expect(finished, isTrue);
    expect(retries, 0);
  });

  test('a failed save does not retry on its own', () async {
    var retries = 0;
    await CollectionSaveOutcome.report(
      Future.value(false),
      retry: () async {
        retries++;
        return true;
      },
      savedMessage: 'Saved',
      notSavedMessage: 'Not saved',
    );
    expect(retries, 0);
  });

  test('the Not saved message stays up long enough to reach Retry', () {
    expect(CollectionSaveOutcome.notSavedSeconds, greaterThanOrEqualTo(8));
  });
}
