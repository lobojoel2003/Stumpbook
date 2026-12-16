import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/catalog.dart';
import '../../domain/stumpage.dart';
import 'format.dart';

/// A text field for numbers that reports a parsed value.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.prefix,
    this.suffix,
    this.helper,
    this.decimal = true,
    this.highlight = false,
    this.errorText,
    this.fieldKey,
  });

  final String label;
  final double? value;
  final ValueChanged<double?> onChanged;
  final String? prefix;
  final String? suffix;
  final String? helper;
  final bool decimal;

  /// Marks a value that was read from a ticket photo.
  final bool highlight;
  final String? errorText;
  final Key? fieldKey;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final TextEditingController _controller = TextEditingController(text: Fmt.input(widget.value));

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    final current = Fmt.parse(_controller.text);
    if (widget.value != current) {
      _controller.text = Fmt.input(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: widget.fieldKey,
      controller: _controller,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\$]'))],
      decoration: InputDecoration(
        labelText: widget.label,
        prefixText: widget.prefix,
        suffixText: widget.suffix,
        helperText: widget.helper,
        errorText: widget.errorText,
        suffixIcon: widget.highlight
            ? Tooltip(
                message: 'Read from the photo — check it',
                child: Icon(Icons.auto_awesome, size: 18, color: Theme.of(context).colorScheme.tertiary),
              )
            : null,
      ),
      onChanged: (t) => widget.onChanged(Fmt.parse(t)),
    );
  }
}

/// A plain text field bound to a value.
class TextValueField extends StatefulWidget {
  const TextValueField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.helper,
    this.maxLines = 1,
    this.highlight = false,
    this.capitalization = TextCapitalization.sentences,
    this.keyboardType,
    this.fieldKey,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? helper;
  final int maxLines;
  final bool highlight;
  final TextCapitalization capitalization;
  final TextInputType? keyboardType;
  final Key? fieldKey;

  @override
  State<TextValueField> createState() => _TextValueFieldState();
}

class _TextValueFieldState extends State<TextValueField> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(TextValueField old) {
    super.didUpdateWidget(old);
    if (widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: widget.fieldKey,
    controller: _controller,
    maxLines: widget.maxLines,
    minLines: 1,
    textCapitalization: widget.capitalization,
    keyboardType: widget.keyboardType,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.helper,
      helperMaxLines: 3,
      suffixIcon: widget.highlight
          ? Tooltip(
              message: 'Read from the photo — check it',
              child: Icon(Icons.auto_awesome, size: 18, color: Theme.of(context).colorScheme.tertiary),
            )
          : null,
    ),
    onChanged: widget.onChanged,
  );
}

/// A date shown as text that opens a calendar.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.allowClear = true,
    this.highlight = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool allowClear;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(1990),
          lastDate: DateTime(now.year + 10),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (highlight) Icon(Icons.auto_awesome, size: 18, color: Theme.of(context).colorScheme.tertiary),
              if (allowClear && value != null)
                IconButton(tooltip: 'Clear', icon: const Icon(Icons.clear, size: 18), onPressed: () => onChanged(null))
              else
                const Padding(
                  padding: EdgeInsets.only(right: 12, left: 8),
                  child: Icon(Icons.calendar_today_outlined, size: 18),
                ),
            ],
          ),
        ),
        child: Text(value == null ? 'Not set' : Fmt.date(value)),
      ),
    );
  }
}

/// Species and product class.
class ProductPicker extends StatelessWidget {
  const ProductPicker({super.key, required this.value, required this.onChanged, this.highlight = false});

  final Product value;
  final ValueChanged<Product> onChanged;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final icon = highlight ? Icon(Icons.auto_awesome, size: 18, color: Theme.of(context).colorScheme.tertiary) : null;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<String>(
            key: ValueKey('species-${value.speciesCode}'),
            initialValue: value.speciesCode,
            isExpanded: true,
            decoration: InputDecoration(labelText: 'Species', suffixIcon: icon),
            items: [
              for (final s in SpeciesCatalog.all)
                DropdownMenuItem(
                  value: s.code,
                  child: Text(s.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (code) => onChanged(Product(code!, value.productClass)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<ProductClass>(
            key: ValueKey('class-${value.productClass.key}'),
            initialValue: value.productClass,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Product'),
            items: [
              for (final c in ProductClass.values)
                DropdownMenuItem(
                  value: c,
                  child: Text(c.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (c) => onChanged(Product(value.speciesCode, c!)),
          ),
        ),
      ],
    );
  }
}

class UnitDropdown extends StatelessWidget {
  const UnitDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Unit',
    this.highlight = false,
  });

  final VolumeUnit value;
  final ValueChanged<VolumeUnit> onChanged;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<VolumeUnit>(
    key: ValueKey('unit-${value.key}'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      suffixIcon: highlight ? Icon(Icons.auto_awesome, size: 18, color: Theme.of(context).colorScheme.tertiary) : null,
    ),
    items: [for (final u in VolumeUnit.values) DropdownMenuItem(value: u, child: Text(u.label))],
    onChanged: (u) => onChanged(u!),
  );
}

class StateDropdown extends StatelessWidget {
  const StateDropdown({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final entries = usStates.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return DropdownButtonFormField<String>(
      key: ValueKey('state-$value'),
      initialValue: value.isEmpty ? null : value,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'State'),
      items: [for (final e in entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
      onChanged: (v) => onChanged(v ?? ''),
    );
  }
}

/// A − value + control for values counted in the woods (DBH, logs).
class CountStepper extends StatelessWidget {
  const CountStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.step,
    required this.min,
    required this.max,
    required this.format,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final double step;
  final double min;
  final double max;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
        color: theme.cardTheme.color,
      ),
      child: Row(
        children: [
          IconButton.filledTonal(
            tooltip: 'Less',
            onPressed: value - step >= min - 1e-9 ? () => onChanged(value - step) : null,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Column(
              children: [
                Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                Text(format(value), style: theme.textTheme.titleLarge),
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'More',
            onPressed: value + step <= max + 1e-9 ? () => onChanged(value + step) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
