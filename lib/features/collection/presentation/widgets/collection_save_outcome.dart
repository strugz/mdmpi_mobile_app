import 'package:mdmpi_mobile_app/base/utils/popups/loaders.dart';

/// Tells the collector how a collection save ended, once it has.
///
/// Saved: the usual confirmation. Not saved (the phone could not store it,
/// even after the repository's own retries): an error that stays up a while
/// with a Retry button. Retry runs the same save again with what was entered,
/// and reports again the same way. Missing the button is safe: the invoice
/// stayed as it was, so it can be recorded again from the list.
class CollectionSaveOutcome {
  CollectionSaveOutcome._();

  static const int notSavedSeconds = 10;

  static Future<void> report(
    Future<bool> save, {
    required Future<bool> Function() retry,
    required String savedMessage,
    required String notSavedMessage,
  }) async {
    if (await save) {
      BLoaders.successSnackBar(title: 'Saved', message: savedMessage);
      return;
    }
    BLoaders.errorSnackBar(
      title: 'Not saved',
      message: notSavedMessage,
      duration: notSavedSeconds,
      actionLabel: 'Retry',
      onAction: () => report(retry(),
          retry: retry,
          savedMessage: savedMessage,
          notSavedMessage: notSavedMessage),
    );
  }
}
