import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/models.dart';
import '../../domain/stumpage.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import '../common/widgets.dart';

/// The stumpage prices the value range is built from.
class PriceSheetScreen extends StatelessWidget {
  const PriceSheetScreen({super.key, required this.saleId});

  final String saleId;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<AppState>().bundle(saleId);
    if (b == null) return const Scaffold();
    final theme = Theme.of(context);
    final state = usStates[b.sale.stateCode];
    final reports = StumpageReference.reportsFor(b.sale.stateCode);
    final prices = [...b.prices]..sort((a, z) => a.product.label.compareTo(z.product.label));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Price sheet'),
        actions: [
          IconButton(
            tooltip: 'Reset to example prices',
            icon: const Icon(Icons.restart_alt),
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Reset to example prices?',
                message:
                    'Your prices are replaced with the example ranges for the ${StumpageReference.regionFor(b.sale.stateCode).label}.',
                action: 'Reset',
              );
              if (ok && context.mounted) {
                await context.read<AppState>().update(saleId, (r) => r.resetPrices(saleId, b.sale.stateCode));
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, b, null),
        icon: const Icon(Icons.add),
        label: const Text('Add price'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          if (b.pricesAreExamples) ...[
            const Callout(
              tone: Tone.warning,
              icon: Icons.price_change_outlined,
              title: 'These are example prices',
              text: 'They show how the value range works, not what your timber is worth. Tap a price to enter the range from your state\'s latest report, with its date.',
            ),
            const SizedBox(height: 12),
          ],
          SectionCard(
            title: state == null ? 'Where to find prices' : 'Price reports for $state',
            icon: Icons.find_in_page_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in reports)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.title, style: theme.textTheme.titleSmall),
                        Text('${r.publisher} · ${r.frequency}', style: theme.textTheme.bodySmall),
                        if (r.note.isNotEmpty) Text(r.note, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 2),
                        SelectableText(
                          'Search: "${r.searchHint}"',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
                        ),
                      ],
                    ),
                  ),
                Text(
                  'Report prices are averages. Distance to mills, log quality, volume per acre and access move a sale above or below them.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (prices.isEmpty)
            const EmptyHint(
              icon: Icons.sell_outlined,
              title: 'No prices',
              message: 'Add a price range for each product in your cruise.',
            )
          else
            Card(
              child: Column(
                children: [
                  for (final p in prices)
                    ListTile(
                      title: Text(p.product.label),
                      subtitle: Text(
                        [p.source.isEmpty ? 'No source' : p.source, if (p.asOf != null) Fmt.date(p.asOf)].join(' · '),
                      ),
                      trailing: Text(
                        '${Fmt.money0(p.low)}–${Fmt.money0(p.high)}\nper ${p.unit.short}',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelLarge,
                      ),
                      onTap: () => _edit(context, b, p),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _edit(BuildContext context, SaleBundle b, PriceEntry? entry) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PriceSheet(bundle: b, entry: entry),
    );
  }
}

class _PriceSheet extends StatefulWidget {
  const _PriceSheet({required this.bundle, this.entry});
  final SaleBundle bundle;
  final PriceEntry? entry;

  @override
  State<_PriceSheet> createState() => _PriceSheetState();
}

class _PriceSheetState extends State<_PriceSheet> {
  late Product _product =
      widget.entry?.product ??
      (widget.bundle.valuation.unpriced.isNotEmpty
          ? widget.bundle.valuation.unpriced.first
          : const Product('red_oak', ProductClass.sawtimber));
  late VolumeUnit _unit = widget.entry?.unit ?? widget.bundle.sale.logRule.unit;
  late double? _low = widget.entry?.low;
  late double? _high = widget.entry?.high;
  late String _source = widget.entry == null || widget.entry!.source == StumpageReference.exampleSource
      ? ''
      : widget.entry!.source;
  late DateTime? _asOf = widget.entry?.asOf ?? DateTime.now();

  bool get _valid => _low != null && _high != null && _low! >= 0 && _high! >= _low!;

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final saleId = widget.bundle.sale.id;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.entry == null ? 'Add a price' : 'Edit price', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14),
            ProductPicker(value: _product, onChanged: (p) => setState(() => _product = p)),
            const SizedBox(height: 12),
            UnitDropdown(label: 'Priced per', value: _unit, onChanged: (u) => setState(() => _unit = u)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: NumberField(
                    label: 'Low',
                    prefix: '\$',
                    value: _low,
                    onChanged: (v) => setState(() => _low = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: NumberField(
                    label: 'High',
                    prefix: '\$',
                    value: _high,
                    errorText: _low != null && _high != null && _high! < _low! ? 'Below low' : null,
                    onChanged: (v) => setState(() => _high = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextValueField(
              label: 'Source',
              helper: 'e.g. "Penn State Timber Market Report, Q3 2026, SW region"',
              value: _source,
              onChanged: (v) => setState(() => _source = v),
            ),
            const SizedBox(height: 12),
            DateField(label: 'Report date', value: _asOf, onChanged: (d) => setState(() => _asOf = d)),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.entry != null)
                  TextButton(
                    onPressed: () async {
                      await state.update(saleId, (r) => r.deletePrice(widget.entry!));
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Delete'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: !_valid
                      ? null
                      : () async {
                          final entry = PriceEntry(
                            id: widget.entry?.id ?? newId(),
                            saleId: saleId,
                            product: _product,
                            unit: _unit,
                            low: _low!,
                            high: _high!,
                            source: _source.trim().isEmpty ? 'Entered by owner' : _source.trim(),
                            asOf: _asOf,
                          );
                          await state.update(saleId, (r) => r.savePrice(entry));
                          if (context.mounted) Navigator.pop(context);
                        },
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
