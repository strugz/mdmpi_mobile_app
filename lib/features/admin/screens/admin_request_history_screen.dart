import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/common/widgets/appbar/appbar.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

/// A request's history, newest first: staff steps and field changes from the
/// history tables, and admin corrections (with their reason) in the accent colour.
class AdminRequestHistoryScreen extends StatefulWidget {
  const AdminRequestHistoryScreen({super.key, required this.ref});

  final AdminRequestRef ref;

  @override
  State<AdminRequestHistoryScreen> createState() => _AdminRequestHistoryScreenState();
}

class _AdminRequestHistoryScreenState extends State<AdminRequestHistoryScreen> {
  final controller = Get.find<AdminLogisticsController>();

  @override
  void initState() {
    super.initState();
    controller.loadHistory(widget.ref.type, widget.ref.requestId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BAppBar(title: Text('History · #${widget.ref.requestId}'), showBackArrow: true),
      body: Obx(() {
        if (controller.isLoadingHistory.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.historyError.value.isNotEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(BSizes.defaultSpace),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(controller.historyError.value, textAlign: TextAlign.center),
                const SizedBox(height: BSizes.sm),
                OutlinedButton(
                  onPressed: () => controller.loadHistory(widget.ref.type, widget.ref.requestId),
                  child: const Text('Try again'),
                ),
              ]),
            ),
          );
        }
        if (controller.history.isEmpty) {
          return const Center(child: Text('No history recorded for this request.'));
        }
        final entries = controller.history;
        return ListView.builder(
          padding: const EdgeInsets.all(BSizes.defaultSpace),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) => index == entries.length
              // Clears the system navigation bar (Android edge-to-edge).
              ? const SafeArea(top: false, child: SizedBox.shrink())
              : _EntryTile(entry: entries[index]),
        );
      }),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final AdminHistoryEntry entry;

  static String title(AdminHistoryEntry entry) => switch (entry.kind) {
        AdminHistoryKind.created => 'Created${entry.status == null ? '' : ' · ${entry.status}'}',
        AdminHistoryKind.step => entry.status ?? 'Status changed',
        AdminHistoryKind.admin => 'Admin: ${entry.status ?? 'correction'}',
        AdminHistoryKind.change => entry.status ?? 'Details changed',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAdmin = entry.kind == AdminHistoryKind.admin;
    final dotColor = isAdmin ? theme.colorScheme.primary : theme.disabledColor;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
    final meta = [
      if (entry.by != null) entry.by!,
      if (entry.at != null) DateFormat('MMM d, y · h:mm a').format(entry.at!),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: BSizes.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: BSizes.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title(entry), style: theme.textTheme.titleSmall),
                for (final change in entry.changes)
                  Text('${change.label}: ${change.oldValue ?? '—'} → ${change.newValue ?? '—'}'),
                if (entry.reason != null) Text('"${entry.reason}"', style: muted),
                if (meta.isNotEmpty) Text(meta, style: muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
