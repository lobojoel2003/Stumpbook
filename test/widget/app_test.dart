import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stumpbook/src/data/sample_sale.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/geo.dart';
import 'package:stumpbook/src/domain/harvest_check.dart';
import 'package:stumpbook/src/domain/models.dart';
import 'package:stumpbook/src/ui/guide/guide_screen.dart';
import 'package:stumpbook/src/ui/home/home_screen.dart';
import 'package:stumpbook/src/ui/sale/sale_screen.dart';
import 'package:stumpbook/src/ui/sell/contract_screen.dart';
import 'package:stumpbook/src/ui/stand/cruise_import_screen.dart';
import 'package:stumpbook/src/ui/stand/stand_map_screen.dart';

import '../support/harness.dart';

void main() {
  Future<Harness> start(WidgetTester tester, {bool sample = false, Widget Function(Harness)? home}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final h = await Harness.create(withSample: sample);
    await tester.pumpWidget(h.app(home: home?.call(h)));
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('the welcome screen opens the sample sale', (tester) async {
    final h = await start(tester);
    expect(find.text('Sell your timber\nwith your eyes open'), findsOneWidget);
    await tester.tap(find.text('Explore a sample sale'));
    await tester.pumpAndSettle();
    expect(find.text('Miller Creek tract'), findsOneWidget);
    expect(find.text('Harvesting'), findsOneWidget);
    expect(h.state.bundles, hasLength(1));
  });

  testWidgets('creating a sale opens it with next steps', (tester) async {
    final h = await start(tester);
    await tester.tap(find.text('Start a sale'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('new-sale-name')), 'Back forty');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-sale')));
    await tester.pumpAndSettle();
    expect(find.text('Back forty'), findsOneWidget);
    expect(find.text('Draw your stand'), findsOneWidget);
    expect(find.text('Add a cruise'), findsOneWidget);
    final b = h.state.bundles.single;
    expect(b.checklist, isNotEmpty);
    expect(b.pricesAreExamples, isTrue);
  });

  testWidgets('the home list shows the first problem', (tester) async {
    await start(tester, sample: true, home: (_) => const HomeScreen());
    expect(find.text('Your sales'), findsOneWidget);
    expect(find.text('Load ticket #4113 is missing'), findsOneWidget);
  });

  testWidgets('harvest tab lists problems, and fixing a ticket clears its flag', (tester) async {
    final h = await start(tester, sample: true, home: (h) => SaleScreen(saleId: SampleSale.saleId, initialTab: 3));
    expect(find.text('Load ticket #4113 is missing'), findsOneWidget);
    expect(find.textContaining('Ticket #4115: price \$8.50/ton'), findsOneWidget);

    await tester.tap(find.textContaining('Ticket #4115: price'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as explained'), findsOneWidget);
    await tester.tap(find.textContaining('#4115 · Southern yellow pine pulpwood').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('rate')), '9.50');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final report = h.state.bundle(SampleSale.saleId)!.report;
    expect(report.flags.any((f) => f.kind == FlagKind.priceMismatch), isFalse);
  });

  testWidgets('a flag can be marked as explained', (tester) async {
    final h = await start(tester, sample: true, home: (h) => SaleScreen(saleId: SampleSale.saleId, initialTab: 3));
    await tester.tap(find.text('Load ticket #4113 is missing'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Voided, truck broke down');
    await tester.tap(find.text('Mark as explained'));
    await tester.pumpAndSettle();
    final b = h.state.bundle(SampleSale.saleId)!;
    expect(b.acks.single.note, 'Voided, truck broke down');
    expect(b.report.flags.any((f) => f.kind == FlagKind.missingTicket), isFalse);
    expect(find.text('1 explained item'), findsOneWidget);
  });

  testWidgets('a photographed ticket is read and checked', (tester) async {
    final h = await start(tester, sample: true, home: (h) => SaleScreen(saleId: SampleSale.saleId, initialTab: 3));
    h.device.nextPhoto = '/nonexistent/ticket.jpg';
    h.ocr.text =
        'Pineland Wood Yard\nTicket No 45810099\nDate 12/15/2026\nLoad Ticket 4125\n'
        'Product: Pine pulpwood\nGross 79,140\nTare 28,060\nNet 51,080\nNet Tons 25.54\nRate \$9.50/ton';
    final before = h.state.bundle(SampleSale.saleId)!.tickets.length;

    await tester.tap(find.text('Add ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Photograph a ticket'));
    await tester.pumpAndSettle();

    expect(find.textContaining('fields from the photo'), findsOneWidget);
    expect(find.widgetWithText(TextField, '4125'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final b = h.state.bundle(SampleSale.saleId)!;
    expect(b.tickets, hasLength(before + 1));
    final t = b.tickets.firstWhere((t) => t.loadTicketNo == '4125');
    expect(t.entryMode, EntryMode.scan);
    expect(t.volume, 25.54);
    expect(t.product, const Product('pine', ProductClass.pulpwood));
    expect(b.report.flagsByTicket[t.id], isNull);
  });

  testWidgets('a typed-in ticket gets the next load number', (tester) async {
    final h = await start(tester, sample: true, home: (h) => SaleScreen(saleId: SampleSale.saleId, initialTab: 3));
    await tester.tap(find.text('Add ticket'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type it in'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '4125'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('volume')), '24');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(h.state.bundle(SampleSale.saleId)!.tickets.any((t) => t.loadTicketNo == '4125' && t.volume == 24), isTrue);
  });

  testWidgets('recording a plot', (tester) async {
    final h = await start(tester);
    final id = await h.state.createSale(name: 'Plots', stateCode: 'PA');
    await tester.pumpWidget(h.app(home: SaleScreen(saleId: id, initialTab: 1)));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record GPS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add tree'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Red oak'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final b = h.state.bundle(id)!;
    expect(b.plots.single.trees.single.dbh, 14);
    expect(b.plots.single.location, h.device.location);
    expect(find.textContaining('1 plot'), findsWidgets);
  });

  testWidgets('importing a cruise from CSV', (tester) async {
    final h = await start(tester);
    final id = await h.state.createSale(name: 'Import', stateCode: 'OH');
    const csv = 'Species,Product,Volume,Unit\nRed oak,Sawtimber,42.6,MBF Doyle\nMixed hardwood,Pulpwood,380,tons\n';
    await tester.pumpWidget(
      h.app(
        home: CruiseImportScreen(bundle: h.state.bundle(id)!, initialFile: ('cruise.csv', csv)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Red oak sawtimber'), findsOneWidget);
    await tester.tap(find.text('Import 2 lines'));
    await tester.pumpAndSettle();
    final b = h.state.bundle(id)!;
    expect(b.cruiseLines, hasLength(2));
    expect(b.valuation.low, greaterThan(0));
  });

  testWidgets('drawing a stand from GPS points', (tester) async {
    final h = await start(tester);
    final id = await h.state.createSale(name: 'Walk', stateCode: 'GA');
    await tester.pumpWidget(h.app(home: StandMapScreen(bundle: h.state.bundle(id)!)));
    await tester.pumpAndSettle();
    for (final p in const [GeoPoint(32.680, -84.524), GeoPoint(32.680, -84.520), GeoPoint(32.684, -84.522)]) {
      h.device.location = p;
      await tester.tap(find.text('GPS point'));
      await tester.pumpAndSettle();
    }
    expect(find.text('3 corners'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final stand = h.state.bundle(id)!.stands.single;
    expect(stand.boundary, hasLength(3));
    expect(stand.acres, greaterThan(10));
  });

  testWidgets('saving a contract moves the sale under contract', (tester) async {
    final h = await start(tester);
    final id = await h.state.createSale(name: 'Contract', stateCode: 'GA');
    await tester.pumpWidget(h.app(home: ContractScreen(saleId: id)));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Buyer'), 'Flint River Timber');
    await tester.tap(find.text('Pay-as-cut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Price'), '9.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final b = h.state.bundle(id)!;
    expect(b.contract!.buyerName, 'Flint River Timber');
    expect(b.contract!.saleType, SaleType.perUnit);
    expect(b.contract!.products.single.price, 9.5);
    expect(b.sale.status, SaleStatus.underContract);
  });

  testWidgets('backing up shares a JSON file', (tester) async {
    final h = await start(tester, sample: true, home: (_) => const HomeScreen());
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back up all sales'));
    await tester.pumpAndSettle();
    expect(h.device.shared.single, startsWith('stumpbook-backup-'));
  });

  testWidgets('the guide shows every step', (tester) async {
    await start(tester, home: (_) => const GuideScreen());
    expect(find.text('Know what you have'), findsOneWidget);
    await tester.tap(find.text('Get a forester on your side'));
    await tester.pumpAndSettle();
    expect(find.textContaining('23% more'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Words you will hear'), 300);
    expect(find.text('Words you will hear'), findsOneWidget);
  });

  testWidgets('every tab of the sample sale builds in dark mode', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final h = await Harness.create(withSample: true);
    await tester.pumpWidget(
      h.app(
        home: SaleScreen(saleId: SampleSale.saleId),
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();
    for (final tab in ['Woods', 'Sell', 'Harvest', 'Overview']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('large text does not overflow the main screens', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final h = await Harness.create(withSample: true);
    await tester.pumpWidget(h.app(home: const HomeScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(h.app(home: SaleScreen(saleId: SampleSale.saleId)));
    await tester.pumpAndSettle();
    for (final tab in ['Woods', 'Sell', 'Harvest', 'Overview']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
