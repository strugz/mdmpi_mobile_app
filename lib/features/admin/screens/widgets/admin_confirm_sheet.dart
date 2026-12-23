import 'package:flutter/material.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';

/// Opens an admin sheet. Resolves true when its change was saved.
Future<bool> showAdminSheet(BuildContext context, Widget sheet) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => sheet,
  );
  return saved ?? false;
}

/// The frame every admin change shares: what is changing ([children]), a
/// required reason, the server's answer when it refuses, and the buttons.
class AdminConfirmSheet extends StatefulWidget {
  const AdminConfirmSheet({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.reasonHint,
    required this.onConfirm,
    required this.children,
  });

  final String title;
  final String confirmLabel;
  final String reasonHint;

  /// Saves with the reason typed. Null when saved, else why it wasn't.
  final Future<String?> Function(String reason) onConfirm;
  final List<Widget> children;

  @override
  State<AdminConfirmSheet> createState() => _AdminConfirmSheetState();
}

class _AdminConfirmSheetState extends State<AdminConfirmSheet> {
  final _reason = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    final error = await widget.onConfirm(_reason.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _error = error;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Keyboard clearance once, here; the navigation bar inset is added once below.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          BSizes.defaultSpace,
          0,
          BSizes.defaultSpace,
          BSizes.defaultSpace + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: BSizes.sm),
            ...widget.children,
            const SizedBox(height: BSizes.md),
            TextField(
              key: const ValueKey('admin-edit-reason'),
              controller: _reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Reason (required)',
                hintText: widget.reasonHint,
              ),
            ),
            if (_error != null) ...[
              Text(_error!, key: const ValueKey('admin-edit-error'), style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: BSizes.sm),
            ],
            Text('Saved to the change history under your name.', style: theme.textTheme.labelSmall),
            const SizedBox(height: BSizes.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: BSizes.sm),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('admin-edit-save'),
                    onPressed: _saving ? null : _confirm,
                    child: _saving
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(widget.confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
