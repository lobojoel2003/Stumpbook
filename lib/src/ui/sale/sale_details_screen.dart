import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/catalog.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';

class SaleDetailsScreen extends StatefulWidget {
  const SaleDetailsScreen({super.key, required this.sale});
  final Sale sale;

  @override
  State<SaleDetailsScreen> createState() => _SaleDetailsScreenState();
}

class _SaleDetailsScreenState extends State<SaleDetailsScreen> {
  late Sale _sale = widget.sale;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sale details'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _sale.name.trim().isEmpty
                  ? null
                  : () async {
                      await context.read<AppState>().saveSale(_sale);
                      if (context.mounted) Navigator.pop(context);
                    },
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextValueField(
            label: 'Sale name',
            value: _sale.name,
            capitalization: TextCapitalization.words,
            onChanged: (v) => setState(() => _sale = _sale.copyWith(name: v)),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Owner (as on the deed)',
            value: _sale.ownerName,
            capitalization: TextCapitalization.words,
            onChanged: (v) => setState(() => _sale = _sale.copyWith(ownerName: v)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StateDropdown(
                  value: _sale.stateCode,
                  onChanged: (v) => setState(() => _sale = _sale.copyWith(stateCode: v)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextValueField(
                  label: 'County',
                  value: _sale.county,
                  capitalization: TextCapitalization.words,
                  onChanged: (v) => setState(() => _sale = _sale.copyWith(county: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Location or legal description',
            helper: 'Road, directions, tax parcel or deed reference. Printed in the bid package.',
            value: _sale.location,
            maxLines: 4,
            onChanged: (v) => setState(() => _sale = _sale.copyWith(location: v)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<SaleStatus>(
            initialValue: _sale.status,
            decoration: const InputDecoration(labelText: 'Stage'),
            items: [for (final s in SaleStatus.values) DropdownMenuItem(value: s, child: Text(s.label))],
            onChanged: (s) => setState(() => _sale = _sale.copyWith(status: s)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<LogRule>(
            initialValue: _sale.logRule,
            decoration: const InputDecoration(
              labelText: 'Log rule for your own plots',
              helperText: 'Use the rule your state\'s price report and local mills use.',
            ),
            items: [for (final r in LogRule.values) DropdownMenuItem(value: r, child: Text(r.label))],
            onChanged: (r) => setState(() => _sale = _sale.copyWith(logRule: r)),
          ),
          const SizedBox(height: 12),
          TextValueField(
            label: 'Notes',
            value: _sale.notes,
            maxLines: 6,
            onChanged: (v) => setState(() => _sale = _sale.copyWith(notes: v)),
          ),
        ],
      ),
    );
  }
}
