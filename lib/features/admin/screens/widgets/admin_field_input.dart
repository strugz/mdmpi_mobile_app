import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mdmpi_mobile_app/base/utils/constants/sizes.dart';
import 'package:mdmpi_mobile_app/features/admin/controllers/admin_logistics_controller.dart';
import 'package:mdmpi_mobile_app/features/admin/models/admin_logistics_models.dart';

/// The right input for a field's [AdminEditKind], starting from its current
/// value. [onChanged] gets the raw value as the server expects it.
class AdminFieldInput extends StatefulWidget {
  const AdminFieldInput({
    super.key,
    required this.field,
    required this.onChanged,
    this.autofocus = false,
    this.textKey = const ValueKey('admin-edit-text'),
  });

  final AdminField field;
  final ValueChanged<String?> onChanged;
  final bool autofocus;
  final Key textKey;

  @override
  State<AdminFieldInput> createState() => _AdminFieldInputState();
}

class _AdminFieldInputState extends State<AdminFieldInput> {
  final controller = Get.find<AdminLogisticsController>();
  final _text = TextEditingController();
  final _staffFocus = FocusNode();
  List<AdminOption> _staff = const [];
  List<AdminOption> _vehicles = const [];
  String? _value;
  String? _valueLabel;

  AdminField get field => widget.field;

  String get _label => field.required ? '${field.label} (required)' : field.label;

  @override
  void initState() {
    super.initState();
    _value = field.rawValue;
    _valueLabel = field.value;
    _text.text = field.rawValue ?? '';
    _text.addListener(() => widget.onChanged(_text.text));
    switch (field.editKind) {
      case AdminEditKind.staff:
        controller.staffOptions().then((v) => mounted ? setState(() => _staff = v) : null);
      case AdminEditKind.vehicle:
        controller.vehicleOptions().then((v) => mounted ? setState(() => _vehicles = v) : null);
      default:
        break;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _staffFocus.dispose();
    super.dispose();
  }

  void _set(String? value) {
    setState(() => _value = value);
    widget.onChanged(value);
  }

  Future<void> _pickDateTime(DateTime? current) async {
    final initial = current ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null || !mounted) return;
    _set(DateFormat('yyyy-MM-dd HH:mm').format(
        DateTime(date.year, date.month, date.day, time.hour, time.minute)));
  }

  @override
  Widget build(BuildContext context) {
    switch (field.editKind) {
      case AdminEditKind.date:
        final current = DateTime.tryParse(_value ?? '');
        return Row(
          children: [
            Expanded(
              child: Text(
                  current == null
                      ? '${field.label}: no date'
                      : DateFormat('MMM d, y').format(current),
                  style: Theme.of(context).textTheme.titleSmall),
            ),
            TextButton(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: current ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  _set(DateFormat('yyyy-MM-dd').format(picked));
                }
              },
              child: const Text('Pick date'),
            ),
            if (!field.required && _value != null)
              TextButton(onPressed: () => _set(null), child: const Text('Clear')),
          ],
        );
      case AdminEditKind.datetime:
        final current = DateTime.tryParse(_value ?? '');
        return Row(
          children: [
            Expanded(
              child: Text(
                current == null ? 'No time' : DateFormat('MMM d, y · h:mm a').format(current),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton(
              key: const ValueKey('admin-edit-pick-time'),
              onPressed: () => _pickDateTime(current),
              child: const Text('Pick time'),
            ),
            if (!field.required && _value != null)
              TextButton(onPressed: () => _set(null), child: const Text('Clear')),
          ],
        );
      case AdminEditKind.vehicle:
        final known = _vehicles.any((v) => v.value == _value);
        return DropdownButtonFormField<String?>(
          initialValue: known ? _value : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Vehicle',
            helperText: _vehicles.isEmpty ? 'No vehicles saved on this phone yet. Open a request form once to load them.' : null,
          ),
          items: [
            if (!field.required) const DropdownMenuItem<String?>(value: null, child: Text('None')),
            for (final v in _vehicles) DropdownMenuItem<String?>(value: v.value, child: Text(v.label)),
          ],
          onChanged: _set,
        );
      case AdminEditKind.client:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Autocomplete<AdminOption>(
              displayStringForOption: (o) => o.label,
              optionsBuilder: (text) => controller.clientOptions(text.text),
              onSelected: (o) {
                _valueLabel = o.label;
                _set(o.value);
              },
              fieldViewBuilder: (context, textController, focusNode, onSubmit) => TextField(
                key: const ValueKey('admin-edit-client'),
                controller: textController,
                focusNode: focusNode,
                decoration: const InputDecoration(labelText: 'Search client name or code'),
              ),
            ),
            const SizedBox(height: BSizes.xs),
            Text('Will save: ${_valueLabel ?? _value ?? '—'}'),
          ],
        );
      case AdminEditKind.staff:
        return RawAutocomplete<AdminOption>(
          textEditingController: _text,
          focusNode: _staffFocus,
          displayStringForOption: (o) => o.value,
          optionsBuilder: (text) {
            final query = text.text.trim().toLowerCase();
            if (query.isEmpty) return const Iterable<AdminOption>.empty();
            return _staff.where((o) => o.label.toLowerCase().contains(query)).take(20);
          },
          optionsViewBuilder: (context, onSelected, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final o in options)
                      ListTile(dense: true, title: Text(o.label), onTap: () => onSelected(o)),
                  ],
                ),
              ),
            ),
          ),
          fieldViewBuilder: (context, textController, focusNode, onSubmit) => TextField(
            key: const ValueKey('admin-edit-staff'),
            controller: textController,
            focusNode: focusNode,
            maxLength: field.maxLength,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Staff code (initials)'),
          ),
        );
      case AdminEditKind.number:
        return TextField(
          key: widget.textKey,
          controller: _text,
          autofocus: widget.autofocus,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: _label),
        );
      case AdminEditKind.choice:
        return DropdownButtonFormField<String?>(
          key: widget.textKey,
          initialValue: field.options.any((o) => o.value == _value) ? _value : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: _label),
          items: [
            for (final o in field.options)
              DropdownMenuItem<String?>(
                  value: o.value, child: Text(o.label, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _set,
        );
      case AdminEditKind.choices:
        final picked = (_value ?? '').split(',').where((v) => v.isNotEmpty).toList();
        return Wrap(
          spacing: BSizes.sm,
          runSpacing: BSizes.xs,
          children: [
            for (final o in field.options)
              FilterChip(
                label: Text(o.label),
                selected: picked.contains(o.value),
                onSelected: (on) {
                  final next = on ? [...picked, o.value] : picked.where((v) => v != o.value);
                  _set(next.isEmpty ? null : next.join(','));
                },
              ),
          ],
        );
      default:
        return TextField(
          key: widget.textKey,
          controller: _text,
          maxLength: field.maxLength,
          autofocus: widget.autofocus,
          minLines: 1,
          maxLines: (field.maxLength ?? 0) >= 500 ? 4 : 1,
          decoration: InputDecoration(labelText: _label),
        );
    }
  }
}
