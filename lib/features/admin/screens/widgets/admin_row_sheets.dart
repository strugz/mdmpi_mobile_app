import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_request_rows_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_confirm_sheet.dart';
import 'package:mdmpi_mobile_app/features/admin/screens/widgets/admin_field_input.dart';

/// Adds an item, batch, document reference or list entry staff left out.
class AdminRowAddSheet extends StatefulWidget {
  const AdminRowAddSheet({super.key, required this.group});

  final AdminRowGroup group;

  @override
  State<AdminRowAddSheet> createState() => _AdminRowAddSheetState();
}

class _AdminRowAddSheetState extends State<AdminRowAddSheet> {
  final _values = <String, String?>{};

  @override
  Widget build(BuildContext context) => AdminConfirmSheet(
        title: 'Add ${widget.group.rowLabel.toLowerCase()}',
        confirmLabel: 'Add',
        reasonHint: 'Left out when the request was made',
        onConfirm: (reason) => Get.find<AdminRequestRowsController>()
            .add(widget.group, values: _values, reason: reason),
        children: [
          for (final field in widget.group.addFields)
            Padding(
              padding: const EdgeInsets.only(bottom: BSizes.sm),
              child: AdminFieldInput(
                field: field,
                textKey: ValueKey('admin-add-${field.key}'),
                onChanged: (value) => _values[field.key] = value,
              ),
            ),
        ],
      );
}

class AdminRowRemoveSheet extends StatelessWidget {
  const AdminRowRemoveSheet({super.key, required this.group, required this.row});

  final AdminRowGroup group;
  final AdminRow row;

  @override
  Widget build(BuildContext context) => AdminConfirmSheet(
        title: 'Remove ${group.rowLabel.toLowerCase()}',
        confirmLabel: 'Remove',
        reasonHint: 'Entered twice',
        onConfirm: (reason) =>
            Get.find<AdminRequestRowsController>().remove(group, row, reason: reason),
        children: [
          Text(row.summary),
          if (group.kind == 'item') ...[
            const SizedBox(height: BSizes.xs),
            Text('Its batches are removed too.', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      );
}

/// Replaces a wrong photo. The earlier file stays on the server.
class AdminPhotoReplaceSheet extends StatefulWidget {
  const AdminPhotoReplaceSheet({super.key, required this.row});

  final AdminRow row;

  @override
  State<AdminPhotoReplaceSheet> createState() => _AdminPhotoReplaceSheetState();
}

class _AdminPhotoReplaceSheetState extends State<AdminPhotoReplaceSheet> {
  final controller = Get.find<AdminRequestRowsController>();
  Uint8List? _bytes;
  String? _pickError;

  Future<void> _pick(ImageSource source) async {
    try {
      final bytes = await controller.pickPhoto(source);
      if (!mounted) return;
      setState(() {
        _bytes = bytes ?? _bytes;
        _pickError = null;
      });
    } catch (_) {
      if (mounted) setState(() => _pickError = "Couldn't open the photo. Check the app's permissions.");
    }
  }

  @override
  Widget build(BuildContext context) => AdminConfirmSheet(
        title: 'Replace photo (${widget.row.summary})',
        confirmLabel: 'Replace',
        reasonHint: 'Photo was of another delivery',
        onConfirm: (reason) => controller.replacePhoto(widget.row, bytes: _bytes, reason: reason),
        children: [
          if (_bytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(BSizes.sm),
              child: Image.memory(_bytes!, height: 180, fit: BoxFit.contain),
            ),
          Row(
            children: [
              // The camera is only on phones; Windows picks a file.
              if (defaultTargetPlatform == TargetPlatform.android)
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Camera'),
                  ),
                ),
              Expanded(
                child: TextButton.icon(
                  key: const ValueKey('admin-photo-gallery'),
                  onPressed: () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          if (_pickError != null)
            Text(_pickError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          Text('The earlier photo stays on the server.', style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}
