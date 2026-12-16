import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import 'sell_tab.dart';

/// Settings for the notice of sale and bid form.
class BidScreen extends StatefulWidget {
  const BidScreen({super.key, required this.saleId});
  final String saleId;

  @override
  State<BidScreen> createState() => _BidScreenState();
}

class _BidScreenState extends State<BidScreen> {
  late BidSettings _bid = context.read<AppState>().bundle(widget.saleId)!.sale.bid;

  Future<void> _save({bool andShare = false}) async {
    final state = context.read<AppState>();
    final sale = state.bundle(widget.saleId)!.sale;
    await state.saveSale(sale.copyWith(bid: _bid));
    if (!mounted) return;
    if (andShare) {
      await shareBidPackage(context, state.bundle(widget.saleId)!);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _pickOpening() async {
    final now = DateTime.now();
    final current = _bid.openingAt ?? DateTime(now.year, now.month, now.day + 30, 10);
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      helpText: 'Bid opening date',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      helpText: 'Bid opening time',
    );
    if (time == null) return;
    setState(() => _bid = _bid.copyWith(openingAt: DateTime(date.year, date.month, date.day, time.hour, time.minute)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bid package'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _save, child: const Text('Save')),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: OutlinedButton.icon(
            onPressed: () => _save(andShare: true),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Save and create PDF'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('How will you sell?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          RadioGroup<SaleType>(
            groupValue: _bid.saleType,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(saleType: v)),
            child: Column(
              children: [
                for (final t in SaleType.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: RadioListTile<SaleType>(value: t, title: Text(t.label), subtitle: Text(t.description)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Bid opening', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickOpening,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Date and time', suffixIcon: Icon(Icons.event_outlined)),
              child: Text(_bid.openingAt == null ? 'Not set' : Fmt.dateTime(_bid.openingAt!)),
            ),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Place',
            helper: 'Where sealed bids are delivered and opened',
            value: _bid.openingPlace,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(openingPlace: v)),
          ),
          const SizedBox(height: 20),
          Text('Contact for bidders', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextValueField(
            label: 'Name',
            value: _bid.contactName,
            capitalization: TextCapitalization.words,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(contactName: v)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextValueField(
                  label: 'Phone',
                  value: _bid.contactPhone,
                  keyboardType: TextInputType.phone,
                  onChanged: (v) => setState(() => _bid = _bid.copyWith(contactPhone: v)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextValueField(
                  label: 'Email',
                  value: _bid.contactEmail,
                  keyboardType: TextInputType.emailAddress,
                  capitalization: TextCapitalization.none,
                  onChanged: (v) => setState(() => _bid = _bid.copyWith(contactEmail: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Terms', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: NumberField(
                  label: 'Deposit',
                  suffix: '% of bid',
                  value: _bid.depositPercent,
                  onChanged: (v) => setState(() => _bid = _bid.copyWith(depositPercent: v ?? 0)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: NumberField(
                  label: 'Performance bond',
                  prefix: '\$',
                  value: _bid.bondAmount,
                  onChanged: (v) => setState(() => _bid = _bid.copyWith(bondAmount: v ?? 0)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          NumberField(
            label: 'Months to complete the harvest',
            decimal: false,
            value: _bid.contractMonths.toDouble(),
            onChanged: (v) => setState(() => _bid = _bid.copyWith(contractMonths: (v ?? 12).round())),
          ),
          const SizedBox(height: 20),
          Text('Describe the timber', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextValueField(
            label: 'What is for sale',
            helper: 'Marked trees, a diameter limit, or all merchantable timber in the boundary',
            value: _bid.harvestNotes,
            maxLines: 4,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(harvestNotes: v)),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Marking and inspection',
            helper: 'Paint colors, excluded areas, and when bidders may walk the sale',
            value: _bid.inspectionNotes,
            maxLines: 4,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(inspectionNotes: v)),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Access',
            value: _bid.accessNotes,
            maxLines: 3,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(accessNotes: v)),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _bid.showVolumes,
            onChanged: (v) => setState(() => _bid = _bid.copyWith(showVolumes: v)),
            title: const Text('Print estimated volumes'),
            subtitle: const Text('Most foresters share the cruise so every bidder starts from the same numbers.'),
          ),
        ],
      ),
    );
  }
}
