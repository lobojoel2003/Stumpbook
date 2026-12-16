// Renders the README screenshots from the sample sale.
//
//   flutter test tool/screenshots --update-goldens
//
// Kept out of test/ because pixel output differs between machines; the files
// it writes live in docs/screenshots/.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stumpbook/src/domain/ticket_parser.dart';
import 'package:stumpbook/src/ui/guide/guide_screen.dart';
import 'package:stumpbook/src/ui/harvest/ticket_screen.dart';
import 'package:stumpbook/src/ui/home/home_screen.dart';
import 'package:stumpbook/src/ui/sale/sale_screen.dart';
import 'package:stumpbook/src/ui/sell/checklist_screen.dart';
import 'package:stumpbook/src/ui/stand/plot_screen.dart';

import '../../test/support/harness.dart';

const _ticketText = '''
PINELAND WOOD YARD
Scale Ticket
Ticket No: 45810034
Date: 12/15/2026  Time In 07:42
Truck: 22  Trailer: 4
Product: PINE PULPWOOD
Gross   79,140 lb
Tare    28,060 lb
Net     51,080 lb
Net Tons 25.54
Load Ticket # 4125
Rate \$9.50/ton
Amount \$242.63
''';

void main() {
  setUpAll(loadRealFonts);

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget Function(Harness h) screen, {
    bool sample = true,
    ThemeMode mode = ThemeMode.light,
    Future<void> Function(WidgetTester tester)? before,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Real shadows instead of the test framework's debug outlines.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    final h = await Harness.create(withSample: sample);
    await tester.pumpWidget(h.app(home: screen(h), themeMode: mode));
    await tester.pumpAndSettle();
    if (before != null) {
      await before(tester);
      await tester.pumpAndSettle();
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/screenshots/$name.png'));
  }

  testWidgets('welcome', (t) => shoot(t, 'welcome', (_) => const HomeScreen(), sample: false));
  testWidgets('home', (t) => shoot(t, 'home', (_) => const HomeScreen()));
  testWidgets('overview', (t) => shoot(t, 'overview', (h) => SaleScreen(saleId: h.sample.sale.id)));
  testWidgets('woods', (t) => shoot(t, 'woods', (h) => SaleScreen(saleId: h.sample.sale.id, initialTab: 1)));
  testWidgets('sell', (t) => shoot(t, 'sell', (h) => SaleScreen(saleId: h.sample.sale.id, initialTab: 2)));
  testWidgets('harvest', (t) => shoot(t, 'harvest', (h) => SaleScreen(saleId: h.sample.sale.id, initialTab: 3)));
  testWidgets(
    'harvest_dark',
    (t) => shoot(t, 'harvest_dark', (h) => SaleScreen(saleId: h.sample.sale.id, initialTab: 3), mode: ThemeMode.dark),
  );
  testWidgets(
    'ticket_scan',
    (t) => shoot(
      t,
      'ticket_scan',
      (h) => TicketScreen(bundle: h.sample, ocrText: _ticketText, draft: const TicketParser().parse(_ticketText)),
    ),
  );
  testWidgets(
    'ticket_problem',
    (t) => shoot(
      t,
      'ticket_problem',
      (h) => TicketScreen(bundle: h.sample, ticket: h.sample.tickets.firstWhere((x) => x.loadTicketNo == '4115')),
      before: (tester) async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -760));
      },
    ),
  );
  testWidgets('plot', (t) => shoot(t, 'plot', (h) => PlotScreen(bundle: h.sample, plot: h.sample.plots[2])));
  testWidgets('checklist', (t) => shoot(t, 'checklist', (h) => ChecklistScreen(saleId: h.sample.sale.id)));
  testWidgets('guide', (t) => shoot(t, 'guide', (_) => const GuideScreen()));
}
