import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/widgets.dart';

/// The signed contract's terms, which every load is checked against.
class ContractScreen extends StatefulWidget {
  const ContractScreen({super.key, required this.saleId});
  final String saleId;

  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  late final SaleBundle _bundle = context.read<AppState>().bundle(widget.saleId)!;
  late Contract _c =
      _bundle.contract ??
      Contract(
        saleId: widget.saleId,
        saleType: _bundle.sale.bid.saleType,
        bondAmount: _bundle.sale.bid.bondAmount,
        products: Repository.suggestedProducts(_bundle),
      );

  Future<void> _save() async {
    final state = context.read<AppState>();
    final sale = _bundle.sale;
    await state.update(widget.saleId, (r) async {
      await r.saveContract(_c);
      if (sale.status.index < SaleStatus.underContract.index) {
        await r.saveSale(sale.copyWith(status: SaleStatus.underContract));
      }
    });
    if (mounted) Navigator.pop(context);
  }

  void _setProduct(int i, ContractProduct p) {
    final list = [..._c.products];
    list[i] = p;
    setState(() => _c = _c.copyWith(products: list));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final perUnit = _c.saleType == SaleType.perUnit;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contract'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _save, child: const Text('Save')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextValueField(
            label: 'Buyer',
            value: _c.buyerName,
            capitalization: TextCapitalization.words,
            onChanged: (v) => setState(() => _c = _c.copyWith(buyerName: v)),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Buyer contact',
            value: _c.buyerContact,
            onChanged: (v) => setState(() => _c = _c.copyWith(buyerContact: v)),
          ),
          const SizedBox(height: 16),
          SegmentedButton<SaleType>(
            segments: [for (final t in SaleType.values) ButtonSegment(value: t, label: Text(t.label))],
            selected: {_c.saleType},
            onSelectionChanged: (s) => setState(() => _c = _c.copyWith(saleType: s.first)),
          ),
          const SizedBox(height: 6),
          Text(_c.saleType.description, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          if (!perUnit) ...[
            NumberField(
              label: 'Lump-sum price',
              prefix: '\$',
              value: _c.lumpSumAmount,
              onChanged: (v) => setState(() => _c = _c.copyWith(lumpSumAmount: v ?? 0)),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  perUnit ? 'Prices by product' : 'Products (for the volume tally)',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (_c.products.isEmpty && Repository.suggestedProducts(_bundle).isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _c = _c.copyWith(products: Repository.suggestedProducts(_bundle))),
                  child: const Text('From cruise'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _c.products.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            ProductPicker(
                              value: _c.products[i].product,
                              onChanged: (p) => _setProduct(
                                i,
                                ContractProduct(
                                  id: _c.products[i].id,
                                  saleId: widget.saleId,
                                  product: p,
                                  unit: _c.products[i].unit,
                                  price: _c.products[i].price,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: UnitDropdown(
                                    label: 'Paid per',
                                    value: _c.products[i].unit,
                                    onChanged: (u) => _setProduct(
                                      i,
                                      ContractProduct(
                                        id: _c.products[i].id,
                                        saleId: widget.saleId,
                                        product: _c.products[i].product,
                                        unit: u,
                                        price: _c.products[i].price,
                                      ),
                                    ),
                                  ),
                                ),
                                if (perUnit) ...[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: NumberField(
                                      label: 'Price',
                                      prefix: '\$',
                                      value: _c.products[i].price,
                                      onChanged: (v) => _setProduct(
                                        i,
                                        ContractProduct(
                                          id: _c.products[i].id,
                                          saleId: widget.saleId,
                                          product: _c.products[i].product,
                                          unit: _c.products[i].unit,
                                          price: v ?? 0,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _c = _c.copyWith(products: [..._c.products]..removeAt(i))),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(
                () => _c = _c.copyWith(
                  products: [
                    ..._c.products,
                    ContractProduct(
                      id: newId(),
                      saleId: widget.saleId,
                      product: const Product('pine', ProductClass.pulpwood),
                      unit: VolumeUnit.ton,
                      price: 0,
                    ),
                  ],
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add product'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Dates', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          DateField(
            label: 'Signed',
            value: _c.signedOn,
            onChanged: (d) => setState(() => _c = _contractWith(signedOn: d, clearSigned: d == null)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DateField(
                  label: 'Starts',
                  value: _c.startsOn,
                  onChanged: (d) => setState(() => _c = _contractWith(startsOn: d, clearStarts: d == null)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DateField(
                  label: 'Ends',
                  value: _c.endsOn,
                  onChanged: (d) => setState(() => _c = _contractWith(endsOn: d, clearEnds: d == null)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Money held', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: NumberField(
                  label: 'Deposit',
                  prefix: '\$',
                  value: _c.depositAmount,
                  onChanged: (v) => setState(() => _c = _c.copyWith(depositAmount: v ?? 0)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NumberField(
                  label: 'Performance bond',
                  prefix: '\$',
                  value: _c.bondAmount,
                  onChanged: (v) => setState(() => _c = _c.copyWith(bondAmount: v ?? 0)),
                ),
              ),
            ],
          ),
          if (perUnit) ...[
            const SizedBox(height: 12),
            NumberField(
              label: 'Payment due after scaling',
              suffix: 'days',
              decimal: false,
              value: _c.paymentTermsDays.toDouble(),
              onChanged: (v) => setState(() => _c = _c.copyWith(paymentTermsDays: (v ?? 14).round())),
            ),
          ],
          const SizedBox(height: 16),
          Text('Load-ticket book', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'The numbered tickets you give the logger. Each truck carries one, so a missing number means a missing load.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextValueField(
                  label: 'First number',
                  value: _c.ticketBookFrom,
                  capitalization: TextCapitalization.characters,
                  onChanged: (v) => setState(() => _c = _c.copyWith(ticketBookFrom: v.trim())),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextValueField(
                  label: 'Last number',
                  value: _c.ticketBookTo,
                  capitalization: TextCapitalization.characters,
                  onChanged: (v) => setState(() => _c = _c.copyWith(ticketBookTo: v.trim())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextValueField(
            label: 'Notes',
            value: _c.notes,
            maxLines: 4,
            onChanged: (v) => setState(() => _c = _c.copyWith(notes: v)),
          ),
          if (perUnit && _c.products.isEmpty) ...[
            const SizedBox(height: 16),
            const Callout(
              tone: Tone.warning,
              icon: Icons.warning_amber_rounded,
              text: 'Add each product and its price so Stumpbook can check what you are paid for every load.',
            ),
          ],
        ],
      ),
    );
  }

  // copyWith cannot clear dates, so rebuild when one is removed.
  Contract _contractWith({
    DateTime? signedOn,
    DateTime? startsOn,
    DateTime? endsOn,
    bool clearSigned = false,
    bool clearStarts = false,
    bool clearEnds = false,
  }) => Contract(
    saleId: _c.saleId,
    buyerName: _c.buyerName,
    buyerContact: _c.buyerContact,
    saleType: _c.saleType,
    lumpSumAmount: _c.lumpSumAmount,
    signedOn: clearSigned ? null : (signedOn ?? _c.signedOn),
    startsOn: clearStarts ? null : (startsOn ?? _c.startsOn),
    endsOn: clearEnds ? null : (endsOn ?? _c.endsOn),
    paymentTermsDays: _c.paymentTermsDays,
    bondAmount: _c.bondAmount,
    depositAmount: _c.depositAmount,
    ticketBookFrom: _c.ticketBookFrom,
    ticketBookTo: _c.ticketBookTo,
    notes: _c.notes,
    products: _c.products,
  );
}
