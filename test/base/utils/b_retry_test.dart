import 'package:flutter_test/flutter_test.dart';
import 'package:mdmpi_mobile_app/base/utils/b_retry.dart';

/// Saving a collection tries again when the write fails for a moment, and
/// gives up loudly when it keeps failing.
void main() {
  const quick = [Duration(milliseconds: 1), Duration(milliseconds: 1)];

  test('works first time: runs once', () async {
    var calls = 0;
    final result = await BRetry.run(() async {
      calls++;
      return 'saved';
    }, delays: quick);
    expect(result, 'saved');
    expect(calls, 1);
  });

  test('fails for a moment, then works: the caller only sees success',
      () async {
    var calls = 0;
    final result = await BRetry.run(() async {
      calls++;
      if (calls < 3) throw StateError('database is locked');
      return 'saved';
    }, delays: quick);
    expect(result, 'saved');
    expect(calls, 3);
  });

  test('keeps failing: three tries, then the last error reaches the caller',
      () async {
    var calls = 0;
    await expectLater(
        BRetry.run<void>(() async {
          calls++;
          throw StateError('disk full $calls');
        }, delays: quick),
        throwsA(isA<StateError>()
            .having((e) => e.message, 'message', 'disk full 3')));
    expect(calls, 3);
  });

  test('the default waits are short', () {
    expect(BRetry.shortWaits.fold(Duration.zero, (a, b) => a + b),
        lessThan(const Duration(seconds: 2)));
  });
}
