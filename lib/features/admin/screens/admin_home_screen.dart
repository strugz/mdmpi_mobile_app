import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/base/utils/routes/routes.dart';
import 'package:mdmpi_mobile_app/common/widgets/appbar/appbar.dart';
import 'package:mdmpi_mobile_app/common/widgets/chips/choice_chip.dart';
import 'package:mdmpi_mobile_app/common/widgets/chips/status_chip.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/helpers/admin_access.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

/// Settings → Admin: search every Logistics request type (read-only, L1).
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final controller = Get.find<AdminLogisticsController>();

  @override
  void initState() {
    super.initState();
    controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BAppBar(title: Text('Logistics admin'), showBackArrow: true),
      body: Obx(() {
        final access = controller.serverAccess.value;
        if (access == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!access) {
          return _Message(
            icon: Iconsax.shield_cross,
            text: controller.accessError.value,
            onRetry: controller.start,
          );
        }
        return const _SearchBody();
      }),
    );
  }
}

class _SearchBody extends StatelessWidget {
  const _SearchBody();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AdminLogisticsController>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              BSizes.defaultSpace, BSizes.sm, BSizes.defaultSpace, 0),
          child: TextField(
            key: const ValueKey('admin-search-field'),
            onChanged: controller.setQuery,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => controller.refreshResults(),
            decoration: const InputDecoration(
              prefixIcon: Icon(Iconsax.search_normal),
              hintText: 'Request no., client, driver, trip ticket',
            ),
          ),
        ),
        const SizedBox(height: BSizes.sm),
        SizedBox(
          height: 44,
          child: Obx(() {
            final selected = controller.type.value;
            return ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: BSizes.defaultSpace),
              children: [
                _chip('All', selected == null, () => controller.setType(null)),
                for (final type in AdminRequestType.values)
                  _chip(type.label, selected == type, () => controller.setType(type)),
                const SizedBox(width: BSizes.sm),
                PopupMenuButton<AdminDateWindow>(
                  key: const ValueKey('admin-window-menu'),
                  initialValue: controller.window.value,
                  onSelected: controller.setWindow,
                  itemBuilder: (_) => [
                    for (final window in AdminDateWindow.values)
                      PopupMenuItem(value: window, child: Text(window.label)),
                  ],
                  child: Chip(
                    avatar: const Icon(Iconsax.calendar_1, size: 16),
                    label: Text(controller.window.value.label),
                  ),
                ),
              ],
            );
          }),
        ),
        const Expanded(child: _Results()),
      ],
    );
  }

  Widget _chip(String text, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: BSizes.sm),
        child: BChoiceChip(text: text, selected: selected, onSelected: (_) => onTap()),
      );
}

class _Results extends StatelessWidget {
  const _Results();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AdminLogisticsController>();
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }
      if (controller.searchError.value.isNotEmpty && controller.results.isEmpty) {
        return _Message(
          icon: Iconsax.wifi_square,
          text: controller.searchError.value,
          onRetry: controller.refreshResults,
        );
      }
      if (controller.results.isEmpty) {
        return const _Message(
          icon: Iconsax.search_status,
          text: 'No requests match. Try another word or a longer date range.',
        );
      }
      final rows = controller.results;
      return RefreshIndicator(
        onRefresh: controller.refreshResults,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: BSizes.defaultSpace),
          itemCount: rows.length + 1,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            if (index == rows.length) return const _ListFooter();
            return _ResultTile(row: rows[index]);
          },
        ),
      );
    });
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.row});

  final AdminRequestSummary row;

  static IconData iconFor(AdminRequestType? type) => switch (type) {
        AdminRequestType.pickUp => Iconsax.box_add,
        AdminRequestType.airSea => Iconsax.airplane,
        AdminRequestType.pullOut => Iconsax.rotate_left,
        _ => Iconsax.truck_fast,
      };

  @override
  Widget build(BuildContext context) {
    final created = row.createdAt;
    final subtitle = [
      '#${row.requestId}',
      row.typeLabel,
      if (row.crew != null) row.crew!,
      if (row.reference != null) row.reference!,
      if (created != null) DateFormat('MMM d').format(created),
    ].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(iconFor(row.type)),
      title: Text(row.clientDisplay, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: row.status == null ? null : StatusChip(status: row.status!, compact: true),
      onTap: row.type == null
          ? null
          : () => Get.toNamed(BRoutes.adminRequest,
              arguments: AdminRequestRef(row.type!, row.requestId)),
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AdminLogisticsController>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: BSizes.md),
      child: Obx(() => Column(
            children: [
              Text(
                'Showing ${controller.results.length} of ${controller.total.value}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              if (controller.searchError.value.isNotEmpty)
                Text(controller.searchError.value,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              if (controller.hasMore)
                controller.isLoadingMore.value
                    ? const Padding(
                        padding: EdgeInsets.all(BSizes.sm),
                        child: CircularProgressIndicator(),
                      )
                    : TextButton(
                        onPressed: controller.loadMore,
                        child: const Text('Load more'),
                      ),
              // Clears the system navigation bar (Android edge-to-edge).
              const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          )),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(BSizes.defaultSpace),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40),
            const SizedBox(height: BSizes.sm),
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: BSizes.sm),
              OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}
