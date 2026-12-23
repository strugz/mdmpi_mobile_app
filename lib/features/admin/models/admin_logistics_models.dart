/// Read-only views of Logistics requests for the admin panel, as MDMPI.App's
/// `/api4/v1/admin/logistics/*` returns them. Parsing is defensive: a missing
/// or wrongly typed key becomes an empty value, never an exception.
library;

/// The request types the admin panel covers, with the server's keys.
enum AdminRequestType {
  standard('standard', 'Standard'),
  pickUp('pickup', 'Pick-up'),
  airSea('airsea', 'Air/Sea'),
  pullOut('pullout', 'Pull-out');

  const AdminRequestType(this.key, this.label);

  final String key;
  final String label;

  static AdminRequestType? fromKey(String? key) {
    for (final type in values) {
      if (type.key == key?.trim().toLowerCase()) return type;
    }
    return null;
  }
}

String? _string(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int _int(Object? value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

List<Map<String, dynamic>> _maps(Object? value) => value is List
    ? value.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
    : const [];

List<String> _strings(Object? value) => value is List
    ? value.map(_string).whereType<String>().toList()
    : const [];

class AdminPage<T> {
  const AdminPage({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<T> items;
  final int total;
  final int page;
  final int pageSize;

  bool get hasMore => page * pageSize < total;

  factory AdminPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) item,
  ) =>
      AdminPage(
        items: _maps(json['items']).map(item).toList(),
        total: _int(json['total']),
        page: _int(json['page']),
        pageSize: _int(json['pageSize']),
      );
}

class AdminRequestSummary {
  const AdminRequestSummary({
    required this.requestId,
    required this.type,
    required this.typeLabel,
    this.clientId,
    this.clientName,
    this.status,
    this.createdAt,
    this.crew,
    this.reference,
  });

  final int requestId;
  final AdminRequestType? type;
  final String typeLabel;
  final String? clientId;
  final String? clientName;
  final String? status;
  final DateTime? createdAt;
  final String? crew;
  final String? reference;

  AdminRequestSummary withStatus(String? status) => AdminRequestSummary(
        requestId: requestId,
        type: type,
        typeLabel: typeLabel,
        clientId: clientId,
        clientName: clientName,
        status: status,
        createdAt: createdAt,
        crew: crew,
        reference: reference,
      );

  /// The client's name, else its code, else a dash.
  String get clientDisplay => clientName ?? clientId ?? '—';

  factory AdminRequestSummary.fromJson(Map<String, dynamic> json) =>
      AdminRequestSummary(
        requestId: _int(json['requestId']),
        type: AdminRequestType.fromKey(_string(json['type'])),
        typeLabel: _string(json['typeLabel']) ?? '',
        clientId: _string(json['clientId']),
        clientName: _string(json['clientName']),
        status: _string(json['status']),
        createdAt: _date(json['createdAt']),
        crew: _string(json['crew']),
        reference: _string(json['reference']),
      );
}

/// How an admin enters a corrected value (server `editKind`).
enum AdminEditKind {
  text,
  /// A staff code (initials), suggested from the staff directory.
  staff,
  /// yyyy-MM-dd.
  date,
  /// yyyy-MM-dd HH:mm, Philippine time.
  datetime,
  /// A CRM client id.
  client,
  /// A vehicle id.
  vehicle,
  /// Above zero, at most two decimals.
  number,
  /// One of the field's options.
  choice,
  /// One or more of the field's options, comma-separated.
  choices;

  static AdminEditKind? fromKey(String? key) {
    for (final kind in values) {
      if (kind.name == key) return kind;
    }
    return null;
  }
}

class AdminField {
  const AdminField({
    required this.key,
    required this.label,
    this.value,
    this.rawValue,
    this.editKind,
    this.maxLength,
    this.required = false,
    this.options = const [],
  });

  final String key;
  final String label;

  /// For display: client and vehicle names, formatted dates.
  final String? value;

  /// What an edit compares against and replaces: codes, ids, yyyy-MM-dd.
  final String? rawValue;

  /// Null when an admin can't correct this field.
  final AdminEditKind? editKind;
  final int? maxLength;

  /// True when the field can't be cleared.
  final bool required;

  /// What to pick from, for [AdminEditKind.choice] and [AdminEditKind.choices].
  final List<AdminOption> options;

  bool get isEditable => editKind != null;

  factory AdminField.fromJson(Map<String, dynamic> json) => AdminField(
        key: _string(json['key']) ?? '',
        label: _string(json['label']) ?? '',
        value: _string(json['value']),
        rawValue: _string(json['rawValue']),
        editKind: AdminEditKind.fromKey(_string(json['editKind'])),
        maxLength: json['maxLength'] is int ? json['maxLength'] as int : null,
        required: json['required'] == true,
        options: _maps(json['options'])
            .map((o) => AdminOption(_string(o['value']) ?? '', _string(o['label']) ?? ''))
            .where((o) => o.value.isNotEmpty)
            .toList(),
      );
}

/// A pick-list choice in the edit sheet: what is saved and what is shown.
class AdminOption {
  const AdminOption(this.value, this.label);

  final String value;
  final String label;
}

class AdminFieldSection {
  const AdminFieldSection({required this.title, required this.fields});

  final String title;
  final List<AdminField> fields;

  factory AdminFieldSection.fromJson(Map<String, dynamic> json) =>
      AdminFieldSection(
        title: _string(json['title']) ?? '',
        fields: _maps(json['fields']).map(AdminField.fromJson).toList(),
      );
}

/// The status change open to an admin right now (server `statusAction`).
class AdminStatusAction {
  const AdminStatusAction({
    required this.action,
    required this.fromStatus,
    required this.toStatus,
    this.resets = const [],
  });

  static const undoCancel = 'UNDO_CANCEL';

  final String action;
  final String fromStatus;
  final String toStatus;

  /// What the undone step had filled in, and what it returns to.
  final List<AdminFieldChange> resets;

  bool get isUndoCancel => action == undoCancel;

  String get label => isUndoCancel
      ? 'Undo cancel, back to $toStatus'
      : 'Move back to $toStatus';

  /// Null when the server offers nothing, or offers something incomplete.
  static AdminStatusAction? fromJson(Object? json) {
    if (json is! Map) return null;
    final action = _string(json['action']);
    final from = _string(json['fromStatus']);
    final to = _string(json['toStatus']);
    if (action == null || from == null || to == null) return null;
    return AdminStatusAction(
      action: action,
      fromStatus: from,
      toStatus: to,
      resets: _maps(json['resets']).map(AdminFieldChange.fromJson).toList(),
    );
  }
}

class AdminRequestDetail {
  const AdminRequestDetail({
    required this.requestId,
    required this.type,
    required this.typeLabel,
    this.clientId,
    this.clientName,
    this.status,
    this.sections = const [],
    this.documentReferences = const [],
    this.itemCount = 0,
    this.imageTypes = const [],
    this.cancelRemarks,
    this.statusAction,
  });

  final int requestId;
  final AdminRequestType? type;
  final String typeLabel;
  final String? clientId;
  final String? clientName;
  final String? status;
  final List<AdminFieldSection> sections;
  final List<String> documentReferences;
  final int itemCount;
  final List<String> imageTypes;
  final String? cancelRemarks;
  final AdminStatusAction? statusAction;

  factory AdminRequestDetail.fromJson(Map<String, dynamic> json) =>
      AdminRequestDetail(
        requestId: _int(json['requestId']),
        type: AdminRequestType.fromKey(_string(json['type'])),
        typeLabel: _string(json['typeLabel']) ?? '',
        clientId: _string(json['clientId']),
        clientName: _string(json['clientName']),
        status: _string(json['status']),
        sections: _maps(json['sections']).map(AdminFieldSection.fromJson).toList(),
        documentReferences: _strings(json['documentReferences']),
        itemCount: _int(json['itemCount']),
        imageTypes: _strings(json['imageTypes']),
        cancelRemarks: _string(json['cancelRemarks']),
        statusAction: AdminStatusAction.fromJson(json['statusAction']),
      );
}

/// One item, batch, document reference, backload or photo of a request.
class AdminRow {
  const AdminRow({
    required this.id,
    required this.summary,
    this.canRemove = false,
    this.canReplacePhoto = false,
    this.fields = const [],
  });

  final int id;

  /// The row in one line; sent back when removing it, to prove it is unchanged.
  final String summary;
  final bool canRemove;
  final bool canReplacePhoto;
  final List<AdminField> fields;

  factory AdminRow.fromJson(Map<String, dynamic> json) => AdminRow(
        id: _int(json['id']),
        summary: _string(json['summary']) ?? '—',
        canRemove: json['canRemove'] == true,
        canReplacePhoto: json['canReplacePhoto'] == true,
        fields: _maps(json['fields']).map(AdminField.fromJson).toList(),
      );
}

/// A request's rows of one kind, as the server groups them.
class AdminRowGroup {
  const AdminRowGroup({
    required this.kind,
    required this.title,
    required this.rowLabel,
    this.addFields = const [],
    this.rows = const [],
  });

  static const photo = 'photo';

  final String kind;
  final String title;

  /// What one row is called ("Item").
  final String rowLabel;

  /// The inputs for a new row; empty when rows can't be added.
  final List<AdminField> addFields;
  final List<AdminRow> rows;

  bool get canAdd => addFields.isNotEmpty;
  bool get isPhoto => kind == photo;

  factory AdminRowGroup.fromJson(Map<String, dynamic> json) => AdminRowGroup(
        kind: _string(json['kind']) ?? '',
        title: _string(json['title']) ?? '',
        rowLabel: _string(json['rowLabel']) ?? '',
        addFields: _maps(json['addFields']).map(AdminField.fromJson).toList(),
        rows: _maps(json['rows']).map(AdminRow.fromJson).toList(),
      );
}

class AdminFieldChange {
  const AdminFieldChange({
    required this.field,
    required this.label,
    this.oldValue,
    this.newValue,
  });

  final String field;
  final String label;
  final String? oldValue;
  final String? newValue;

  factory AdminFieldChange.fromJson(Map<String, dynamic> json) =>
      AdminFieldChange(
        field: _string(json['field']) ?? '',
        label: _string(json['label']) ?? '',
        oldValue: _string(json['oldValue']),
        newValue: _string(json['newValue']),
      );
}

/// What a history entry is: created, a staff step, a plain field change, or
/// an admin correction (which carries a reason).
enum AdminHistoryKind {
  created,
  step,
  change,
  admin;

  static AdminHistoryKind fromKey(String? key) => switch (key) {
        'created' => created,
        'step' => step,
        'admin' => admin,
        _ => change,
      };
}

class AdminHistoryEntry {
  const AdminHistoryEntry({
    required this.kind,
    this.at,
    this.by,
    this.status,
    this.reason,
    this.changes = const [],
  });

  final AdminHistoryKind kind;
  final DateTime? at;
  final String? by;
  final String? status;
  final String? reason;
  final List<AdminFieldChange> changes;

  factory AdminHistoryEntry.fromJson(Map<String, dynamic> json) =>
      AdminHistoryEntry(
        kind: AdminHistoryKind.fromKey(_string(json['kind'])),
        at: _date(json['at']),
        by: _string(json['by']),
        status: _string(json['status']),
        reason: _string(json['reason']),
        changes: _maps(json['changes']).map(AdminFieldChange.fromJson).toList(),
      );
}
