const _minReasonLength = 5;

/// Why [reason] can't go with an admin change, or null. The server checks again.
String? adminReasonError(String reason) => reason.trim().length < _minReasonLength
    ? 'Write a reason for the change (at least $_minReasonLength characters).'
    : null;
