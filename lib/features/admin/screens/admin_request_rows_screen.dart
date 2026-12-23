import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/base/utils/popups/loaders.dart';
import 'package:mdmpi_mobile_app/base/utils/result.dart';
import 'package:mdmpi_mobile_app/common/widgets/appbar/appbar.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_request_rows_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_confirm_sheet.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_field_edit_sheet.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_row_sheets.dart';

/// A request's items, batches, document references, backloads and photos, each
/// group with what an admin may correct, add or remove. The server decides
/// what is allowed; signatures are view-only.
class AdminRequestRowsScreen extends StatefulWidget {
  const AdminRequestRowsScreen({super.key, required this.ref});

  final AdminRequestRef ref;

  @override
  State<AdminRequestRowsScreen> createState() => _AdminRequestRowsScreenState();
}

class _AdminRequestRowsScreenState extends State<AdminRequestRowsScreen> {
  final controller = Get.find<AdminRequestRowsController>();

  @override
  void initState() {
    super.initState();
    controller.open(widget.ref);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: BAppBar(title: Text('Items and photos · #${widget.ref.requestId}'), showBackArrow: true),
        body: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.error.value.isNotEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(BSizes.defaultSpace),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(controller.error.value, textAlign: TextAlign.center),
                  const SizedBox(height: BSizes.sm),
                  OutlinedButton(
                    onPressed: () => controller.open(widget.ref),
                    child: const Text('Try again'),
                  ),
                ]),
              ),
            );
          }
          final groups = controller.groups.toList();
          return RefreshIndicator(
            onRefresh: () => controller.open(widget.ref),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(BSizes.defaultSpace),
              children: [
                for (final group in groups) _GroupSection(group: group),
                // Clears the system navigation bar (Android edge-to-edge).
                const SafeArea(top: false, child: SizedBox.shrink()),
              ],
            ),
          );
        }),
      );
}

class _GroupSection extends StatelessWidget {
  const _GroupSection({required this.group});

  final AdminRowGroup group;

  Future<void> _open(BuildContext context, Widget sheet, String saved) async {
    if (await showAdminSheet(context, sheet)) {
      BLoaders.successSnackBar(title: 'Change saved', message: saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: BSizes.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('${group.title} (${group.rows.length})', style: theme.textTheme.titleSmall)),
              if (group.canAdd)
                TextButton.icon(
                  key: ValueKey('admin-add-${group.kind}'),
                  onPressed: () => _open(context, AdminRowAddSheet(group: group), '${group.rowLabel} added.'),
                  icon: const Icon(Iconsax.add, size: 18),
                  label: const Text('Add'),
                ),
            ],
          ),
          if (group.rows.isEmpty)
            Text('None', style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor)),
          for (final row in group.rows)
            group.isPhoto ? _photo(context, row) : _row(context, row),
        ],
      ),
    );
  }

  Widget _photo(BuildContext context, AdminRow row) => ListTile(
        key: ValueKey('admin-row-${group.kind}-${row.id}'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Iconsax.image),
        title: Text(row.summary),
        subtitle: Text(row.canReplacePhoto ? 'Tap to view' : 'Tap to view. Signatures can\'t be changed.'),
        onTap: () => showDialog<void>(context: context, builder: (_) => _PhotoDialog(row: row)),
        trailing: row.canReplacePhoto
            ? TextButton(
                key: ValueKey('admin-replace-${row.id}'),
                onPressed: () => _open(context, AdminPhotoReplaceSheet(row: row), '${row.summary} photo replaced.'),
                child: const Text('Replace'),
              )
            : null,
      );

  Widget _row(BuildContext context, AdminRow row) {
    final theme = Theme.of(context);
    final controller = Get.find<AdminRequestRowsController>();
    return ExpansionTile(
      key: ValueKey('admin-row-${group.kind}-${row.id}'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(left: BSizes.md),
      title: Text(row.summary, style: theme.textTheme.bodyMedium),
      children: [
        for (final field in row.fields)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(field.label, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            subtitle: Text(field.value ?? '—', style: theme.textTheme.bodyMedium),
            trailing: field.isEditable
                ? IconButton(
                    key: ValueKey('admin-edit-${group.kind}-${row.id}-${field.key}'),
                    tooltip: 'Change ${field.label.toLowerCase()}',
                    icon: Icon(Iconsax.edit_2, size: 18, color: theme.colorScheme.primary),
                    onPressed: () => _open(
                      context,
                      AdminFieldEditSheet(
                        field: field,
                        onSave: (value, reason) =>
                            controller.editField(group, row, field, value: value, reason: reason),
                      ),
                      '${field.label} updated.',
                    ),
                  )
                : null,
          ),
        if (row.canRemove)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: ValueKey('admin-remove-${group.kind}-${row.id}'),
              style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: () =>
                  _open(context, AdminRowRemoveSheet(group: group, row: row), '${group.rowLabel} removed.'),
              icon: const Icon(Iconsax.trash, size: 18),
              label: Text('Remove ${group.rowLabel.toLowerCase()}'),
            ),
          ),
      ],
    );
  }
}

class _PhotoDialog extends StatefulWidget {
  const _PhotoDialog({required this.row});

  final AdminRow row;

  @override
  State<_PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends State<_PhotoDialog> {
  late final Future<Result<Uint8List>> _photo = Get.find<AdminRequestRowsController>().photo(widget.row);

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.row.summary),
        content: FutureBuilder<Result<Uint8List>>(
          future: _photo,
          builder: (context, snapshot) {
            final result = snapshot.data;
            if (result == null) {
              return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
            }
            return result.isFailure
                ? Text(result.error)
                : InteractiveViewer(
                    child: Image.memory(result.value,
                        errorBuilder: (_, __, ___) => const Text("This photo's file can't be shown.")),
                  );
          },
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close'))],
      );
}
