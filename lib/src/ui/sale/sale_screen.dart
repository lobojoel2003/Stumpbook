import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../services/exports.dart';
import '../../services/pdf/reports.dart';
import '../../state/app_state.dart';
import '../common/widgets.dart';
import '../harvest/harvest_tab.dart';
import '../sell/sell_tab.dart';
import '../stand/woods_tab.dart';
import 'overview_tab.dart';
import 'sale_details_screen.dart';

/// One sale, in four tabs that follow the life of the sale.
class SaleScreen extends StatefulWidget {
  const SaleScreen({super.key, required this.saleId, this.initialTab = 0});

  final String saleId;
  final int initialTab;

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final bundle = context.watch<AppState>().bundle(widget.saleId);
    if (bundle == null) {
      return const Scaffold(body: Center(child: Text('This sale was deleted.')));
    }
    final problems = bundle.report.problemCount;
    final tabs = [
      OverviewTab(bundle: bundle, onOpenTab: (i) => setState(() => _tab = i)),
      WoodsTab(bundle: bundle),
      SellTab(bundle: bundle),
      HarvestTab(bundle: bundle),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(bundle.sale.name, overflow: TextOverflow.ellipsis),
        actions: [_SaleMenu(bundle: bundle)],
      ),
      body: IndexedStack(index: _tab, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Overview',
          ),
          const NavigationDestination(
            icon: Icon(Icons.forest_outlined),
            selectedIcon: Icon(Icons.forest),
            label: 'Woods',
          ),
          const NavigationDestination(icon: Icon(Icons.sell_outlined), selectedIcon: Icon(Icons.sell), label: 'Sell'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: problems > 0,
              label: Text('$problems'),
              child: const Icon(Icons.local_shipping_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: problems > 0,
              label: Text('$problems'),
              child: const Icon(Icons.local_shipping),
            ),
            label: 'Harvest',
          ),
        ],
      ),
    );
  }
}

class _SaleMenu extends StatelessWidget {
  const _SaleMenu({required this.bundle});
  final SaleBundle bundle;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Sale options',
      onSelected: (v) async {
        final services = context.read<AppServices>();
        final state = context.read<AppState>();
        switch (v) {
          case 'edit':
            await Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => SaleDetailsScreen(sale: bundle.sale)),
            );
          case 'report':
            final bytes = await Reports(await services.fonts()).harvestReport(bundle);
            await Printing.sharePdf(bytes: bytes, filename: '${_slug(bundle.sale.name)}-harvest-report.pdf');
          case 'csv':
            await services.device.shareFile(
              utf8.encode(CsvExports.tickets(bundle)),
              '${_slug(bundle.sale.name)}-tickets.csv',
              mimeType: 'text/csv',
            );
          case 'delete':
            final ok = await confirm(
              context,
              title: 'Delete ${bundle.sale.name}?',
              message: 'This removes the sale, its cruise, contract, tickets and ticket photos from this phone. Back up first if you may need them.',
            );
            if (!ok || !context.mounted) return;
            Navigator.pop(context);
            await state.deleteSale(bundle.sale.id, device: services.device);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'edit',
          child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Sale details')),
        ),
        PopupMenuItem(
          value: 'report',
          child: ListTile(leading: Icon(Icons.picture_as_pdf_outlined), title: Text('Harvest report (PDF)')),
        ),
        PopupMenuItem(
          value: 'csv',
          child: ListTile(leading: Icon(Icons.table_chart_outlined), title: Text('Export tickets (CSV)')),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: 'delete',
          child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete sale')),
        ),
      ],
    );
  }
}

String _slug(String s) {
  final slug = s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return slug.isEmpty ? 'sale' : slug;
}

/// A file-name-safe version of a sale name.
String fileSlug(String s) => _slug(s);
