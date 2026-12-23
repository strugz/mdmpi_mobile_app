import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/common/widgets/chips/status_chip.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_confirm_sheet.dart';

/// Confirms a step back or an undone cancel: from which status to which, and
/// every field the move resets.
class AdminStatusActionSheet extends StatelessWidget {
  const AdminStatusActionSheet({super.key, required this.action});

  final AdminStatusAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
    return AdminConfirmSheet(
      title: action.label,
      confirmLabel: action.isUndoCancel ? 'Undo cancel' : 'Move back',
      reasonHint: action.isUndoCancel
          ? 'Cancelled the wrong request'
          : 'Tapped at the wrong stop',
      onConfirm: (reason) => Get.find<AdminLogisticsController>()
          .applyStatusAction(action, reason: reason),
      children: [
        Wrap(
          spacing: BSizes.sm,
          runSpacing: BSizes.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusChip(status: action.fromStatus, compact: true),
            const Icon(Icons.arrow_forward, size: 16),
            StatusChip(status: action.toStatus, compact: true),
          ],
        ),
        if (action.resets.isNotEmpty) ...[
          const SizedBox(height: BSizes.md),
          Text('These will change', style: theme.textTheme.labelLarge),
          const SizedBox(height: BSizes.xs),
          for (final reset in action.resets)
            Text('${reset.label}: ${reset.oldValue ?? '—'} → ${reset.newValue ?? 'cleared'}'),
        ],
        const SizedBox(height: BSizes.sm),
        Text(
          action.isUndoCancel
              ? 'The cancel remarks move to the change history. No text message is sent.'
              : 'Photos and signature stay. When staff redo the step, its text message may go out again.',
          style: muted,
        ),
      ],
    );
  }
}
