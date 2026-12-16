import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/cruise.dart';
import '../../domain/harvest_check.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../common/format.dart';
import '../common/widgets.dart';

/// Where the sale stands and what to do next.
class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key, required this.bundle, required this.onOpenTab});

  final SaleBundle bundle;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bundle;
    final r = b.report;
    final steps = _nextSteps(b);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Text(
          [b.sale.place, if (b.acres > 0) Fmt.acres(b.acres)].where((s) => s.isNotEmpty).join(' · '),
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        _StageBar(sale: b.sale),
        const SizedBox(height: 16),
        SectionCard(
          child: StatGrid(
            children: [
              StatTile(
                icon: Icons.crop_square,
                label: 'Area',
                value: b.acres > 0 ? Fmt.acres(b.acres) : '—',
                caption: Fmt.plural(b.stands.length, 'stand'),
              ),
              StatTile(
                icon: Icons.forest_outlined,
                label: 'Cruise',
                value: switch (b.cruise.basis) {
                  CruiseBasis.none => '—',
                  _ => Fmt.plural(b.cruise.products.length, 'product'),
                },
                caption: switch (b.cruise.basis) {
                  CruiseBasis.forester => 'Forester\'s cruise',
                  CruiseBasis.plots => 'From ${Fmt.plural(b.plots.length, 'plot')}',
                  CruiseBasis.none => 'Not started',
                },
              ),
              StatTile(
                icon: Icons.sell_outlined,
                label: 'Value range',
                value: b.valuation.isEmpty ? '—' : Fmt.moneyRange(b.valuation.low, b.valuation.high),
                caption: b.pricesAreExamples ? 'Example prices' : null,
              ),
              StatTile(
                icon: Icons.checklist,
                label: 'Contract checklist',
                value: '${b.checklistDone} of ${b.checklist.length}',
              ),
              StatTile(
                icon: Icons.local_shipping_outlined,
                label: 'Loads',
                value: '${r.loads}',
                caption: r.lastLoad == null ? 'None yet' : 'Last ${Fmt.dateShort(r.lastLoad!)}',
              ),
              StatTile(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Owed to you',
                value: b.contract == null ? '—' : Fmt.money0(r.payments.balance),
                color: r.payments.overdue > 1 ? toneColor(context, Tone.problem) : null,
                caption: r.payments.overdue > 1 ? '${Fmt.money0(r.payments.overdue)} past due' : null,
              ),
            ],
          ),
        ),
        if (r.problemCount > 0) ...[
          const SizedBox(height: 12),
          Callout(
            tone: Tone.problem,
            icon: Icons.error_outline,
            title: '${Fmt.plural(r.problemCount, 'problem')} with the loads',
            text: r.flags.where((f) => f.severity == FlagSeverity.problem).take(3).map((f) => f.title).join('\n'),
            action: TextButton(onPressed: () => onOpenTab(3), child: const Text('Review in Harvest')),
          ),
        ],
        if (steps.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Next steps', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final s in steps) ...[
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                leading: CircleAvatar(
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  foregroundColor: theme.colorScheme.onSecondaryContainer,
                  child: Icon(s.icon, size: 20),
                ),
                title: Text(s.title, style: theme.textTheme.titleSmall),
                subtitle: Text(s.detail),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpenTab(s.tab),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (b.stands.any((s) => s.hasBoundary)) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: 'Stands',
            icon: Icons.map_outlined,
            onTap: () => onOpenTab(1),
            child: StandSketch(stands: b.stands, height: 180),
          ),
        ],
      ],
    );
  }

  static List<_Step> _nextSteps(SaleBundle b) {
    final out = <_Step>[];
    if (!b.stands.any((s) => s.hasBoundary)) {
      out.add(
        const _Step(Icons.draw_outlined, 'Draw your stand', 'Trace the sale area on the map to get its acreage.', 1),
      );
    }
    if (b.cruise.basis == CruiseBasis.none) {
      out.add(
        const _Step(
          Icons.upload_file_outlined,
          'Add a cruise',
          'Import your forester\'s cruise or record a few plots.',
          1,
        ),
      );
    }
    if (b.pricesAreExamples) {
      out.add(
        const _Step(
          Icons.price_change_outlined,
          'Update stumpage prices',
          'You are using example prices. Enter your state\'s latest report.',
          2,
        ),
      );
    }
    if (b.contract == null && b.sale.status.index <= SaleStatus.marketing.index) {
      out.add(
        const _Step(
          Icons.gavel_outlined,
          'Prepare the bid package',
          'Set the bid opening and print the notice and bid form.',
          2,
        ),
      );
    }
    if (b.contract == null && b.sale.status.index >= SaleStatus.marketing.index) {
      out.add(
        const _Step(
          Icons.description_outlined,
          'Enter the signed contract',
          'Prices and terms let Stumpbook check every load.',
          2,
        ),
      );
    }
    if (b.contract != null && b.tickets.isEmpty) {
      out.add(
        const _Step(
          Icons.document_scanner_outlined,
          'Scan the first ticket',
          'Photograph each scale ticket as it comes in.',
          3,
        ),
      );
    }
    return out.take(3).toList();
  }
}

class _Step {
  const _Step(this.icon, this.title, this.detail, this.tab);
  final IconData icon;
  final String title;
  final String detail;
  final int tab;
}

/// The sale's stage as a five-step progress bar; tap to change it.
class _StageBar extends StatelessWidget {
  const _StageBar({required this.sale});
  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = sale.status.index;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          final picked = await showModalBottomSheet<SaleStatus>(
            context: context,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final s in SaleStatus.values)
                    ListTile(
                      leading: Icon(
                        s.index < current
                            ? Icons.check_circle
                            : s == sale.status
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: s.index <= current ? theme.colorScheme.primary : null,
                      ),
                      title: Text(s.label),
                      onTap: () => Navigator.pop(context, s),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
          if (picked != null && context.mounted) {
            await context.read<AppState>().saveSale(sale.copyWith(status: picked));
          }
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Stage ${current + 1} of ${SaleStatus.values.length}',
                    style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(sale.status.label, style: theme.textTheme.titleSmall, overflow: TextOverflow.ellipsis),
                  ),
                  Icon(Icons.unfold_more, size: 18, color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < SaleStatus.values.length; i++) ...[
                    Expanded(
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: i <= current ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    if (i < SaleStatus.values.length - 1) const SizedBox(width: 4),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
