import 'package:flutter/material.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_confirm_sheet.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_field_input.dart';

/// Before → after for one field, the right input for its kind, and a required
/// reason. The server re-checks everything and refuses if the field changed
/// since it was opened.
class AdminFieldEditSheet extends StatefulWidget {
  const AdminFieldEditSheet({super.key, required this.field, required this.onSave});

  final AdminField field;

  /// Saves the new raw value. Null when saved, else why it wasn't.
  final Future<String?> Function(String? value, String reason) onSave;

  @override
  State<AdminFieldEditSheet> createState() => _AdminFieldEditSheetState();
}

class _AdminFieldEditSheetState extends State<AdminFieldEditSheet> {
  late String? _value = widget.field.rawValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdminConfirmSheet(
      title: 'Change ${widget.field.label.toLowerCase()}',
      confirmLabel: 'Save change',
      reasonHint: 'Receipt shows the right name',
      onConfirm: (reason) => widget.onSave(_value, reason),
      children: [
        Text('Now: ${widget.field.value ?? '—'}',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)),
        const SizedBox(height: BSizes.md),
        AdminFieldInput(field: widget.field, autofocus: true, onChanged: (value) => _value = value),
      ],
    );
  }
}
