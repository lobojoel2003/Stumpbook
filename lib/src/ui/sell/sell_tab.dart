import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/models.dart';
import '../../services/pdf/reports.dart';
import '../../state/app_state.dart';
import '../common/format.dart';
import '../common/widgets.dart';
import '../sale/sale_screen.dart';
import 'bid_screen.dart';
import 'checklist_screen.dart';
import 'contract_screen.dart';
import 'price_sheet_screen.dart';

/// Value, sealed-bid package and contract.
class SellTab extends StatelessWidget {
  const SellTab({super.key, required this.bundle});

  final SaleBundle bundle;

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bundle;
    final v = b.valuation;
    final bid = b.sale.bid;
    final c = b.contract;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        SectionCard(
          title: 'What it may be worth',
          icon: Icons.sell_outlined,
          trailing: TextButton(
            onPressed: () => _push(context, PriceSheetScreen(saleId: b.sale.id)),
            child: const Text('Prices'),
          ),
          child: v.isEmpty
              ? const EmptyHint(
                  icon: Icons.inventory_2_outlined,
                  title: 'Add a cruise first',
                  message: 'The value range is your volumes times the stumpage prices in your price sheet.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(Fmt.moneyRange(v.low, v.high), style: theme.textTheme.displaySmall),
                    Text(
                      'Midpoint ${Fmt.money0(v.mid)} · stumpage before any forester\'s fee',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (b.pricesAreExamples) ...[
                      const SizedBox(height: 12),
                      Callout(
                        tone: Tone.warning,
                        icon: Icons.price_change_outlined,
                        title: 'Example prices',
                        text: 'These ranges are placeholders. Enter the prices from your state\'s latest stumpage report before you rely on them.',
                        action: TextButton(
                          onPressed: () => _push(context, PriceSheetScreen(saleId: b.sale.id)),
                          child: const Text('Update prices'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    for (final line in v.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(line.product.label, style: theme.textTheme.bodyMedium),
                                  Text(
                                    line.price == null
                                        ? '${Fmt.volume(line.volume, line.unit)} · no price'
                                        : '${Fmt.volume(line.volume, line.unit)}${line.converted ? ' (converted)' : ''} × '
                                              '${Fmt.money0(line.price!.low)}–${Fmt.money0(line.price!.high)}/${line.unit.short}'
                                              '${line.priceIsFallback ? ' (group price)' : ''}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              line.price == null ? '—' : Fmt.moneyRange(line.low!, line.high!),
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    if (v.unpriced.isNotEmpty || v.anyConverted) ...[
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (v.unpriced.isNotEmpty)
                            'No price for ${v.unpriced.map((p) => p.label.toLowerCase()).join(', ')}.',
                          if (v.anyConverted) 'Converted volumes use rule-of-thumb weight factors.',
                        ].join(' '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Sealed-bid package',
          icon: Icons.gavel,
          subtitle: 'Notice of sale, map, volumes, terms and a bid form',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KeyValue('Sale type', bid.saleType.label),
              _KeyValue('Bids opened', bid.openingAt == null ? 'Not set' : Fmt.dateTime(bid.openingAt!)),
              _KeyValue('Deposit', '${Fmt.number(bid.depositPercent)}% of the bid'),
              _KeyValue('Performance bond', bid.bondAmount > 0 ? Fmt.money0(bid.bondAmount) : 'None'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _push(context, BidScreen(saleId: b.sale.id)),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Details'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => shareBidPackage(context, b),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Create PDF'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Contract',
          icon: Icons.description_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProgressRow(
                label: 'Contract checklist',
                fraction: b.checklist.isEmpty ? 0 : b.checklistDone / b.checklist.length,
                trailing: '${b.checklistDone} of ${b.checklist.length}',
                caption: 'Boundaries, BMPs, insurance, performance bond and more',
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _push(context, ChecklistScreen(saleId: b.sale.id)),
                  icon: const Icon(Icons.checklist),
                  label: const Text('Open checklist'),
                ),
              ),
              const Divider(height: 20),
              if (c == null)
                EmptyHint(
                  icon: Icons.handshake_outlined,
                  title: 'No contract yet',
                  message: 'Once it is signed, enter the buyer, prices and terms so Stumpbook can check every load.',
                  action: FilledButton.tonalIcon(
                    onPressed: () => _push(context, ContractScreen(saleId: b.sale.id)),
                    icon: const Icon(Icons.add),
                    label: const Text('Enter contract'),
                  ),
                )
              else ...[
                _KeyValue('Buyer', c.buyerName.isEmpty ? '—' : c.buyerName),
                _KeyValue('Type', c.saleType.label),
                if (c.saleType == SaleType.lumpSum) _KeyValue('Lump sum', Fmt.money0(c.lumpSumAmount)),
                for (final p in c.products) _KeyValue(p.product.label, Fmt.rate(p.price, p.unit)),
                _KeyValue('Term', '${Fmt.date(c.startsOn)} – ${Fmt.date(c.endsOn)}'),
                if (c.ticketBookFrom.isNotEmpty) _KeyValue('Load tickets', '#${c.ticketBookFrom} – #${c.ticketBookTo}'),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _push(context, ContractScreen(saleId: b.sale.id)),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit contract'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> shareBidPackage(BuildContext context, SaleBundle b) async {
  final services = context.read<AppServices>();
  try {
    final bytes = await Reports(await services.fonts()).bidPackage(b);
    await Printing.sharePdf(bytes: bytes, filename: '${fileSlug(b.sale.name)}-bid-package.pdf');
  } catch (e) {
    if (context.mounted) toast(context, 'Could not create the PDF ($e).');
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
          Expanded(
            flex: 6,
            child: Text(value, style: theme.textTheme.bodyMedium, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}
