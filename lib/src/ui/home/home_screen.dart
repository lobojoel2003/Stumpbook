import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../domain/cruise.dart';
import '../../domain/harvest_check.dart';
import '../../domain/stumpage.dart';
import '../../state/app_state.dart';
import '../common/fields.dart';
import '../common/format.dart';
import '../common/widgets.dart';
import '../guide/guide_screen.dart';
import '../sale/sale_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const StumpLogo(size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Text('Stumpbook', style: theme.textTheme.titleLarge, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Timber sale guide',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => openGuide(context),
          ),
          const _HomeMenu(),
        ],
      ),
      floatingActionButton: state.bundles.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => startNewSale(context),
              icon: const Icon(Icons.add),
              label: const Text('New sale'),
            ),
      body: !state.loaded
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Could not open your data: ${state.error}'),
              ),
            )
          : state.bundles.isEmpty
          ? const _Welcome()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text('Your sales', style: theme.textTheme.headlineSmall),
                ),
                for (final b in state.bundles) ...[SaleCard(bundle: b), const SizedBox(height: 12)],
                const SizedBox(height: 8),
                const _GuideCard(),
              ],
            ),
    );
  }
}

void openGuide(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const GuideScreen()));

void openSale(BuildContext context, String saleId) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SaleScreen(saleId: saleId)));

Future<void> startNewSale(BuildContext context) async {
  final id = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const NewSaleSheet(),
  );
  if (id != null && context.mounted) openSale(context, id);
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: StumpLogo(size: 92)),
              const SizedBox(height: 24),
              Text(
                'Sell your timber\nwith your eyes open',
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall,
              ),
              const SizedBox(height: 12),
              Text(
                'Most families sell timber once or twice in a lifetime. The buyer does it every week. '
                'Stumpbook helps you map the stand, estimate its value, run a sealed-bid sale, and check every load against the contract.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () => startNewSale(context),
                icon: const Icon(Icons.add),
                label: const Text('Start a sale'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final id = await context.read<AppState>().addSampleSale();
                  if (context.mounted) openSale(context, id);
                },
                icon: const Icon(Icons.forest_outlined),
                label: const Text('Explore a sample sale'),
              ),
              const SizedBox(height: 6),
              TextButton(onPressed: () => openGuide(context), child: const Text('How a timber sale works')),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 14, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Everything stays on this phone. No account, no cloud.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sale in the home list.
class SaleCard extends StatelessWidget {
  const SaleCard({super.key, required this.bundle});

  final SaleBundle bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = bundle;
    final sale = b.sale;
    final report = b.report;
    final harvesting = b.tickets.isNotEmpty;
    final cruiseText = switch (b.cruise.basis) {
      CruiseBasis.none => 'No cruise yet',
      _ when b.cruise.products.length == 1 => Fmt.volume(
        b.cruise.products.single.volume,
        b.cruise.products.single.unit,
      ),
      _ => Fmt.plural(b.cruise.products.length, 'product'),
    };
    return SectionCard(
      padding: const EdgeInsets.all(16),
      onTap: () => openSale(context, sale.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pill(sale.status.label, tone: statusTone(sale.status)),
                    const SizedBox(height: 8),
                    Text(sale.name, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (sale.place.isNotEmpty) sale.place,
                        if (b.acres > 0) Fmt.acres(b.acres),
                      ].join(' · ').ifEmpty('Location not set'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (b.stands.any((s) => s.hasBoundary))
                SizedBox(width: 84, child: StandSketch(stands: b.stands, height: 72, showLabels: false)),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: StatTile(
                  label: 'Value',
                  value: b.valuation.isEmpty ? '—' : Fmt.moneyRange(b.valuation.low, b.valuation.high),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: StatTile(label: 'Cruise', value: cruiseText),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: harvesting
                    ? StatTile(
                        label: 'Loads',
                        value: '${report.loads}',
                        caption: report.problemCount == 0 ? 'No problems' : Fmt.plural(report.problemCount, 'problem'),
                        color: report.problemCount > 0 ? toneColor(context, Tone.problem) : null,
                      )
                    : StatTile(label: 'Checklist', value: '${b.checklistDone}/${b.checklist.length}'),
              ),
            ],
          ),
          if (harvesting && report.flags.any((f) => f.severity == FlagSeverity.problem)) ...[
            const SizedBox(height: 12),
            Callout(
              tone: Tone.problem,
              icon: Icons.error_outline,
              text: report.flags.firstWhere((f) => f.severity == FlagSeverity.problem).title,
            ),
          ],
        ],
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      onTap: () => openGuide(context),
      child: Row(
        children: [
          Icon(Icons.menu_book_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How a timber sale works', style: theme.textTheme.titleMedium),
                Text('Eight steps from first walk to final inspection.', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _HomeMenu extends StatelessWidget {
  const _HomeMenu();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'More',
      onSelected: (v) async {
        final state = context.read<AppState>();
        final services = context.read<AppServices>();
        switch (v) {
          case 'sample':
            final id = await state.addSampleSale();
            if (context.mounted) openSale(context, id);
          case 'backup':
            if (state.bundles.isEmpty) {
              toast(context, 'There is nothing to back up yet.');
              return;
            }
            final json = state.exportBackup(appVersion: services.appVersion);
            final day = DateTime.now().toIso8601String().substring(0, 10);
            await services.device.shareFile(
              utf8.encode(json),
              'stumpbook-backup-$day.json',
              mimeType: 'application/json',
              subject: 'Stumpbook backup',
            );
          case 'restore':
            final file = await services.device.pickTextFile(extensions: const ['json']);
            if (file == null || !context.mounted) return;
            final ok = await confirm(
              context,
              title: 'Restore ${file.$1}?',
              message: 'Sales in the backup replace sales with the same name and history on this phone. Other sales are kept.',
              action: 'Restore',
              destructive: false,
            );
            if (!ok) return;
            try {
              final n = await state.restoreBackup(file.$2);
              if (context.mounted) toast(context, 'Restored ${Fmt.plural(n, 'sale')}.');
            } catch (e) {
              if (context.mounted) toast(context, '$e');
            }
          case 'about':
            showStumpbookAbout(context);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'sample',
          child: ListTile(leading: Icon(Icons.forest_outlined), title: Text('Add sample sale')),
        ),
        PopupMenuItem(
          value: 'backup',
          child: ListTile(leading: Icon(Icons.save_alt), title: Text('Back up all sales')),
        ),
        PopupMenuItem(
          value: 'restore',
          child: ListTile(leading: Icon(Icons.restore), title: Text('Restore a backup')),
        ),
        PopupMenuItem(
          value: 'about',
          child: ListTile(leading: Icon(Icons.info_outline), title: Text('About Stumpbook')),
        ),
      ],
    );
  }
}

void showStumpbookAbout(BuildContext context) {
  final services = context.read<AppServices>();
  showAboutDialog(
    context: context,
    applicationName: 'Stumpbook',
    applicationVersion: services.appVersion,
    applicationIcon: const StumpLogo(size: 48),
    applicationLegalese: '© 2026 Joel Stain Lobo · GPL-3.0-or-later',
    children: const [
      SizedBox(height: 12),
      Text(
        'A timber sale guide and load-ticket checker for woodland owners.\n\n'
        'Your data stays on this phone. Ticket photos are read on the device. '
        'Map imagery is from the USGS National Map.\n\n'
        'Volumes, prices and conversion factors are estimates. Stumpbook is not '
        'legal, tax or forestry advice; work with a consulting forester and an attorney.',
      ),
    ],
  );
}

/// The new-sale form.
class NewSaleSheet extends StatefulWidget {
  const NewSaleSheet({super.key});

  @override
  State<NewSaleSheet> createState() => _NewSaleSheetState();
}

class _NewSaleSheetState extends State<NewSaleSheet> {
  String _name = '';
  String _owner = '';
  String _state = '';
  String _county = '';
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final region = _state.isEmpty ? null : StumpageReference.regionFor(_state);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New timber sale', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text('You can change any of this later.', style: theme.textTheme.bodySmall),
            const SizedBox(height: 18),
            TextValueField(
              fieldKey: const Key('new-sale-name'),
              label: 'Sale name',
              helper: 'Whatever you call the property, e.g. "Back forty" or "Miller tract"',
              value: _name,
              capitalization: TextCapitalization.words,
              onChanged: (v) => setState(() => _name = v),
            ),
            const SizedBox(height: 12),
            TextValueField(
              label: 'Owner (as on the deed)',
              value: _owner,
              capitalization: TextCapitalization.words,
              onChanged: (v) => setState(() => _owner = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StateDropdown(value: _state, onChanged: (v) => setState(() => _state = v)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextValueField(
                    label: 'County',
                    value: _county,
                    capitalization: TextCapitalization.words,
                    onChanged: (v) => setState(() => _county = v),
                  ),
                ),
              ],
            ),
            if (region != null) ...[
              const SizedBox(height: 12),
              Callout(
                icon: Icons.sell_outlined,
                text:
                    '${region.label} market: ${region.description} Stumpbook starts you with example prices; replace them with your state\'s latest report.',
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('create-sale'),
              onPressed: _name.trim().isEmpty || _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      final id = await context.read<AppState>().createSale(
                        name: _name.trim(),
                        ownerName: _owner.trim(),
                        stateCode: _state,
                        county: _county.trim(),
                      );
                      if (context.mounted) Navigator.pop(context, id);
                    },
              child: const Text('Create sale'),
            ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
