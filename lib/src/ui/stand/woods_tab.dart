import 'package:material_ui/material_ui.dart';

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/cruise.dart';
import '../../domain/models.dart';
import '../common/format.dart';
import '../common/widgets.dart';
import 'cruise_import_screen.dart';
import 'plot_screen.dart';
import 'stand_map_screen.dart';

/// Stands, the cruise, and the owner's own plots.
class WoodsTab extends StatelessWidget {
  const WoodsTab({super.key, required this.bundle});

  final SaleBundle bundle;

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bundle;
    final cruise = b.cruise;
    final plots = cruise.plotEstimate;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        SectionCard(
          title: 'Stands',
          icon: Icons.map_outlined,
          subtitle: b.stands.isEmpty ? null : '${Fmt.acres(b.acres)} in ${Fmt.plural(b.stands.length, 'stand')}',
          trailing: TextButton.icon(
            onPressed: () => _push(context, StandMapScreen(bundle: b)),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Draw'),
          ),
          child: b.stands.isEmpty
              ? EmptyHint(
                  icon: Icons.draw_outlined,
                  title: 'Draw the sale area',
                  message: 'Trace each harvest unit on aerial imagery or walk its line with GPS. Stumpbook measures the acres.',
                  action: FilledButton.tonalIcon(
                    onPressed: () => _push(context, StandMapScreen(bundle: b)),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Open the map'),
                  ),
                )
              : Column(
                  children: [
                    if (b.stands.any((s) => s.hasBoundary))
                      StandSketch(
                        stands: b.stands,
                        plots: [
                          for (final p in b.plots)
                            if (p.location != null) p.location!,
                        ],
                        height: 190,
                      ),
                    const SizedBox(height: 6),
                    for (final (i, s)
                        in b.stands
                            .where((s) => s.hasBoundary)
                            .followedBy(b.stands.where((s) => !s.hasBoundary))
                            .indexed)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: s.hasBoundary ? StandSketch.colorFor(i).withValues(alpha: 0.3) : null,
                            border: Border.all(
                              color: s.hasBoundary ? StandSketch.colorFor(i) : theme.colorScheme.outline,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        minLeadingWidth: 18,
                        title: Text(s.name),
                        subtitle: Text(
                          [
                            if (s.acresOverride != null)
                              'Survey acres'
                            else if (s.hasBoundary)
                              'Mapped'
                            else
                              'No boundary',
                            if (s.notes.isNotEmpty) s.notes,
                          ].join(' · '),
                        ),
                        trailing: Text(Fmt.acres(s.acres), style: theme.textTheme.labelLarge),
                        onTap: () => _push(context, StandMapScreen(bundle: b, stand: s)),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Volume estimate',
          icon: Icons.inventory_2_outlined,
          subtitle: switch (cruise.basis) {
            CruiseBasis.forester => 'From your forester\'s cruise',
            CruiseBasis.plots => 'From your ${Fmt.plural(b.plots.length, 'plot')}',
            CruiseBasis.none => 'No cruise yet',
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (cruise.isEmpty)
                const EmptyHint(
                  icon: Icons.inventory_2_outlined,
                  title: 'How much timber is there?',
                  message:
                      'Import the cruise your forester gave you, or record a few plots yourself for a rough estimate.',
                )
              else
                for (final p in cruise.products)
                  _VolumeRow(
                    product: p,
                    onTap: cruise.basis == CruiseBasis.forester
                        ? () {
                            final line = b.cruiseLines.firstWhere((l) => l.product == p.product);
                            _openLine(context, line);
                          }
                        : null,
                  ),
              if (cruise.basis == CruiseBasis.forester && b.cruiseLines.length > cruise.products.length)
                Text('Lines for the same product are added together.', style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _push(context, CruiseImportScreen(bundle: b)),
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Import CSV'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openLine(context, null),
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Type it in'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Your plots',
          icon: Icons.adjust,
          subtitle: plots.isEmpty
              ? 'Measure a few sample plots on your phone'
              : '${Fmt.plural(plots.plotCount, 'plot')} · ${Fmt.plural(plots.treeCount, 'tree')} · ${Fmt.acres(plots.acres)} expanded',
          trailing: TextButton.icon(
            onPressed: () => _push(context, PlotScreen(bundle: b)),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Plot'),
          ),
          child: plots.isEmpty
              ? const Callout(
                  icon: Icons.lightbulb_outline,
                  text: 'Walk a grid across the stand and stop every few hundred feet. At each stop, tally the trees on a 1/5-acre circle (52.7 ft radius) or with a prism. Ten or more plots give a usable estimate.',
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StatGrid(
                      children: [
                        StatTile(label: 'Basal area', value: '${Fmt.number(plots.basalAreaPerAcre, digits: 0)} ft²/ac'),
                        StatTile(label: 'Trees per acre', value: Fmt.number(plots.treesPerAcre, digits: 0)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final p in plots.products) _VolumeRow(product: p),
                    if (cruise.basis == CruiseBasis.forester)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Your plots are shown for comparison; the forester\'s cruise is used for value and harvest checks.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    const Divider(height: 24),
                    for (final p in b.plots)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: theme.colorScheme.secondaryContainer,
                          child: Text('${p.number}', style: theme.textTheme.labelMedium),
                        ),
                        title: Text('${p.factorLabel} · ${Fmt.plural(p.trees.fold(0, (a, t) => a + t.count), 'tree')}'),
                        subtitle: Text(p.location == null ? 'No GPS' : p.location.toString()),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _push(context, PlotScreen(bundle: b, plot: p)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  void _openLine(BuildContext context, CruiseLine? line) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CruiseLineSheet(saleId: bundle.sale.id, line: line, defaultUnit: bundle.sale.logRule.unit),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  const _VolumeRow({required this.product, this.onTap});

  final ProductVolume product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = product;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 28,
              decoration: BoxDecoration(
                color: p.product.species.woodType == WoodType.softwood
                    ? theme.colorScheme.primary
                    : theme.colorScheme.secondary,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.product.label, style: theme.textTheme.bodyMedium),
                  if (p.trees != null || p.samplingErrorPercent != null)
                    Text(
                      [
                        if (p.trees != null) Fmt.plural(p.trees!, 'tree'),
                        if (p.samplingErrorPercent != null) '±${p.samplingErrorPercent!.round()}% (95%)',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            Text(Fmt.volume(p.volume, p.unit), style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}
