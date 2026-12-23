import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/base/utils/routes/routes.dart';
import 'package:mdmpi_mobile_app/common/widgets/appbar/appbar.dart';
import 'package:mdmpi_mobile_app/common/widgets/chips/status_chip.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_confirm_sheet.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_field_edit_sheet.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_status_action_sheet.dart';
import 'package:mdmpi_mobile_app/base/utils/popups/loaders.dart';

/// One Logistics request as the server holds it, every field labelled. A
/// pencil marks the fields an admin can correct; GPS points and creation
/// details stay as staff recorded them. The status moves only through the one
/// action the server offers (back a step, or undo a cancel).
class AdminRequestDetailScreen extends StatefulWidget {
  const AdminRequestDetailScreen({super.key, required this.ref});

  final AdminRequestRef ref;

  @override
  State<AdminRequestDetailScreen> createState() => _AdminRequestDetailScreenState();
}

class _AdminRequestDetailScreenState extends State<AdminRequestDetailScreen> {
  final controller = Get.find<AdminLogisticsController>();

  @override
  void initState() {
    super.initState();
    controller.openRequest(widget.ref.type, widget.ref.requestId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BAppBar(
        title: Text('#${widget.ref.requestId}'),
        showBackArrow: true,
        actions: [
          IconButton(
            key: const ValueKey('admin-history-button'),
            tooltip: 'History',
            icon: const Icon(Iconsax.clock),
            onPressed: () => Get.toNamed(BRoutes.adminRequestHistory, arguments: widget.ref),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoadingDetail.value) {
          return const Center(child: CircularProgressIndicator());
        }
        final detail = controller.detail.value;
        if (detail == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(BSizes.defaultSpace),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(controller.detailError.value, textAlign: TextAlign.center),
                  const SizedBox(height: BSizes.sm),
                  OutlinedButton(
                    onPressed: () => controller.openRequest(widget.ref.type, widget.ref.requestId),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () => controller.openRequest(widget.ref.type, widget.ref.requestId),
          child: _DetailBody(detail: detail),
        );
      }),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail});

  final AdminRequestDetail detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final action = detail.statusAction;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(BSizes.defaultSpace),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(BSizes.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(detail.typeLabel, style: textTheme.labelLarge)),
                    if (detail.status != null) StatusChip(status: detail.status!, compact: true),
                  ],
                ),
                const SizedBox(height: BSizes.xs),
                Text(detail.clientName ?? detail.clientId ?? '—', style: textTheme.titleMedium),
                if (action != null) ...[
                  const SizedBox(height: BSizes.sm),
                  OutlinedButton.icon(
                    key: const ValueKey('admin-status-action'),
                    onPressed: () => _changeStatus(context, action),
                    icon: const Icon(Iconsax.undo, size: 18),
                    label: Text(action.label),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (detail.cancelRemarks != null) ...[
          const SizedBox(height: BSizes.md),
          _Section(title: 'Cancel remarks', rows: [_Row('Remarks', detail.cancelRemarks)]),
        ],
        for (final section in detail.sections) ...[
          const SizedBox(height: BSizes.md),
          _Section(
            title: section.title,
            rows: [
              for (final field in section.fields)
                _Row(field.label, field.value,
                    editKey: field.key,
                    onEdit: field.isEditable ? () => _edit(context, field) : null),
            ],
          ),
        ],
        const SizedBox(height: BSizes.md),
        _Section(title: 'Attachments', rows: [
          _Row('Document references',
              detail.documentReferences.isEmpty ? null : detail.documentReferences.join(', ')),
          _Row('Items', '${detail.itemCount} line${detail.itemCount == 1 ? '' : 's'}'),
          _Row('Photos and signature',
              detail.imageTypes.isEmpty ? null : detail.imageTypes.join(', ')),
        ]),
        if (detail.type != null) ...[
          const SizedBox(height: BSizes.sm),
          OutlinedButton.icon(
            key: const ValueKey('admin-rows-button'),
            onPressed: () => _openRows(detail.type!),
            icon: const Icon(Iconsax.box, size: 18),
            label: const Text('Items, documents and photos'),
          ),
        ],
        // Clears the system navigation bar (Android edge-to-edge).
        const SafeArea(top: false, child: SizedBox(height: BSizes.md)),
      ],
    );
  }

  /// Reloads on the way back: the counts above may have changed.
  Future<void> _openRows(AdminRequestType type) async {
    await Get.toNamed(BRoutes.adminRequestRows, arguments: AdminRequestRef(type, detail.requestId));
    await Get.find<AdminLogisticsController>().openRequest(type, detail.requestId);
  }

  Future<void> _edit(BuildContext context, AdminField field) async {
    if (await showAdminSheet(
        context,
        AdminFieldEditSheet(
          field: field,
          onSave: (value, reason) => Get.find<AdminLogisticsController>()
              .editField(field, value: value, reason: reason),
        ))) {
      BLoaders.successSnackBar(title: 'Change saved', message: '${field.label} updated.');
    }
  }

  Future<void> _changeStatus(BuildContext context, AdminStatusAction action) async {
    if (await showAdminSheet(context, AdminStatusActionSheet(action: action))) {
      BLoaders.successSnackBar(title: 'Change saved', message: 'Status is now ${action.toStatus}.');
    }
  }
}

class _Row {
  const _Row(this.label, this.value, {this.onEdit, this.editKey});

  final String label;
  final String? value;
  final String? editKey;

  /// Set for fields an admin can correct (shows a pencil).
  final VoidCallback? onEdit;
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: BSizes.xs),
        for (final row in rows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: BSizes.sm),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: theme.dividerColor, width: 0.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: Text(row.label, style: muted)),
                const SizedBox(width: BSizes.sm),
                Expanded(
                  flex: 3,
                  child: Text(row.value ?? '—', textAlign: TextAlign.right),
                ),
                if (row.onEdit != null)
                  InkWell(
                    key: ValueKey('admin-edit-${row.editKey ?? row.label}'),
                    onTap: row.onEdit,
                    child: Padding(
                      padding: const EdgeInsets.only(left: BSizes.sm),
                      child: Icon(Iconsax.edit_2, size: 18, color: theme.colorScheme.primary),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
