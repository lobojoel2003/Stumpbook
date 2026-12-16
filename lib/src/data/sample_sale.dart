import 'dart:math' as math;

import '../domain/catalog.dart';
import '../domain/checklist.dart';
import '../domain/geo.dart';
import '../domain/models.dart';
import '../domain/stumpage.dart';
import 'repository.dart';

/// A worked example: a pay-as-cut pine sale in its sixth week of logging.
///
/// Owners can open it from the empty home screen to see every part of the
/// app with realistic numbers, including the problems the load checker
/// catches. It is also used for tests and README screenshots.
class SampleSale {
  SampleSale._();

  static const saleId = 'sample-miller-creek';

  static List<GeoPoint> _ring(GeoPoint center, List<(double, double)> meters) {
    final latPerM = 1 / 111320;
    final lonPerM = 1 / (111320 * math.cos(center.latitude * math.pi / 180));
    return [for (final (x, y) in meters) GeoPoint(center.latitude + y * latPerM, center.longitude + x * lonPerM)];
  }

  static SaleBundle build({DateTime? now}) {
    final today = now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final start = day.subtract(const Duration(days: 44));
    const center = GeoPoint(32.6812, -84.5236);
    const pineSaw = Product('pine', ProductClass.sawtimber);
    const pineCns = Product('pine', ProductClass.chipNSaw);
    const pinePulp = Product('pine', ProductClass.pulpwood);
    const hwPulp = Product('mixed_hardwood', ProductClass.pulpwood);

    final sale = Sale(
      id: saleId,
      name: 'Miller Creek tract',
      ownerName: 'Ruth & Dale Miller',
      stateCode: 'GA',
      county: 'Talbot',
      location: 'North side of Pleasant Hill Rd, 2.1 mi east of GA-90. Gate code from owner.',
      status: SaleStatus.harvesting,
      logRule: LogRule.doyle,
      bid: BidSettings(
        saleType: SaleType.perUnit,
        openingAt: start.subtract(const Duration(days: 40)).add(const Duration(hours: 10)),
        openingPlace: 'Talbot County Extension Office, Talbotton',
        contactName: 'Ruth Miller',
        contactPhone: '(706) 555-0142',
        contactEmail: 'millercreek@example.com',
        depositPercent: 10,
        bondAmount: 5000,
        contractMonths: 6,
        inspectionNotes:
            'Sale boundary marked with orange paint. Streamside zone along Miller Creek flagged in blue and excluded.',
        harvestNotes: 'Clearcut of planted loblolly pine in the Upper pines stand; hardwood pulpwood only in Creek bottom, retaining all oaks over 16″.',
        accessNotes: 'Use the existing farm road from Pleasant Hill Rd. Landing site marked on the map.',
      ),
      createdAt: start.subtract(const Duration(days: 75)),
      updatedAt: day,
    );

    final stands = [
      Stand(
        id: 'sample-stand-pines',
        saleId: saleId,
        name: 'Upper pines',
        boundary: _ring(center, const [
          (-260, -180),
          (40, -230),
          (250, -150),
          (300, 60),
          (180, 230),
          (-40, 260),
          (-230, 170),
          (-300, 0),
        ]),
        notes: 'Planted loblolly, 1998. Thinned 2012.',
      ),
      Stand(
        id: 'sample-stand-bottom',
        saleId: saleId,
        name: 'Creek bottom',
        boundary: _ring(center, const [(-260, -180), (40, -230), (60, -380), (-200, -420), (-330, -300)]),
        notes: 'Mixed hardwood; SMZ excluded.',
        sortOrder: 1,
      ),
    ];

    final cruiseLines = [
      CruiseLine(
        id: 'sample-c1',
        saleId: saleId,
        product: pineSaw,
        volume: 1180,
        unit: VolumeUnit.ton,
        trees: 2140,
        source: 'import',
      ),
      CruiseLine(
        id: 'sample-c2',
        saleId: saleId,
        product: pineCns,
        volume: 640,
        unit: VolumeUnit.ton,
        trees: 2310,
        source: 'import',
      ),
      CruiseLine(
        id: 'sample-c3',
        saleId: saleId,
        product: pinePulp,
        volume: 910,
        unit: VolumeUnit.ton,
        trees: 5200,
        source: 'import',
      ),
      CruiseLine(
        id: 'sample-c4',
        saleId: saleId,
        product: hwPulp,
        volume: 300,
        unit: VolumeUnit.ton,
        trees: 820,
        source: 'import',
      ),
    ];

    final rnd = math.Random(7);
    final plots = <Plot>[];
    for (var n = 1; n <= 8; n++) {
      final trees = <PlotTree>[];
      for (var i = 0; i < 7 + rnd.nextInt(5); i++) {
        final big = rnd.nextDouble() < 0.45;
        final dbh = big ? 12 + rnd.nextInt(5) * 2.0 : 6 + rnd.nextInt(3) * 2.0;
        trees.add(
          PlotTree(
            id: 'sample-t$n-$i',
            plotId: 'sample-p$n',
            product: dbh >= 12 ? pineSaw : (dbh >= 8 ? pineCns : pinePulp),
            dbh: dbh,
            logs: dbh >= 12 ? 2 + rnd.nextInt(4) * 0.5 : 2 + rnd.nextInt(2) * 0.5,
          ),
        );
      }
      plots.add(
        Plot(
          id: 'sample-p$n',
          saleId: saleId,
          standId: 'sample-stand-pines',
          number: n,
          factor: 0.2,
          location: GeoPoint(center.latitude + (n - 4) * 0.0004, center.longitude + (n.isEven ? 0.0006 : -0.0006)),
          recordedAt: start.subtract(const Duration(days: 90)),
          trees: trees,
        ),
      );
    }

    final region = StumpageReference.regionFor('GA');
    final prices = [
      for (final p in StumpageReference.examplePrices(region))
        PriceEntry(
          id: 'sample-price-${p.product.key}',
          saleId: saleId,
          product: p.product,
          unit: p.unit,
          low: p.low,
          high: p.high,
          source: 'Timber Mart-South, GA region 2',
          asOf: start.subtract(const Duration(days: 100)),
        ),
    ];

    final contract = Contract(
      saleId: saleId,
      buyerName: 'Flint River Timber Co.',
      buyerContact: 'J. Harlan, (706) 555-0199',
      saleType: SaleType.perUnit,
      signedOn: start.subtract(const Duration(days: 21)),
      startsOn: start,
      endsOn: start.add(const Duration(days: 182)),
      paymentTermsDays: 14,
      bondAmount: 5000,
      depositAmount: 5000,
      ticketBookFrom: '4101',
      ticketBookTo: '4200',
      products: const [
        ContractProduct(id: 'sample-cp1', saleId: saleId, product: pineSaw, unit: VolumeUnit.ton, price: 27.5),
        ContractProduct(id: 'sample-cp2', saleId: saleId, product: pineCns, unit: VolumeUnit.ton, price: 17.25),
        ContractProduct(id: 'sample-cp3', saleId: saleId, product: pinePulp, unit: VolumeUnit.ton, price: 9.5),
        ContractProduct(id: 'sample-cp4', saleId: saleId, product: hwPulp, unit: VolumeUnit.ton, price: 7),
      ],
    );

    var order = 0;
    final doneKeys = {
      'forester',
      'goals',
      'legal_description',
      'boundaries_marked',
      'neighbors',
      'trees_identified',
      'title',
      'price',
      'payment_schedule',
      'scale_tickets',
      'deposit',
      'bmps',
      'roads_landings',
      'utilization',
      'liability_insurance',
      'workers_comp',
      'indemnity',
      'performance_bond',
      'term',
      'assignment',
      'attorney',
    };
    final checklist = [
      for (final t in ContractChecklist.template)
        ChecklistItem(
          id: 'sample-check-${t.key}',
          saleId: saleId,
          key: t.key,
          section: t.section,
          title: t.title,
          detail: t.detail,
          done: doneKeys.contains(t.key),
          sortOrder: order++,
        ),
    ];

    // Loads: 4101 … 4124, with 4113 never turned in, pulpwood load 4115 paid
    // at the wrong rate and ticket 4120 whose net weight does not add up.
    // Payments run about two thousand dollars behind.
    final tickets = <ScaleTicket>[];
    final mills = ['Pineland Wood Yard', 'Columbus Lumber Co.'];
    final products = [pineSaw, pineSaw, pineCns, pinePulp, pineSaw, hwPulp, pinePulp, pineCns];
    var number = 4101;
    for (var i = 0; i < 24; i++, number++) {
      if (number == 4113) continue;
      final product = products[i % products.length];
      final date = start.add(Duration(days: (i * 1.75).floor()));
      final tare = 27800 + rnd.nextInt(900).toDouble();
      final net = 48000 + rnd.nextInt(6000).toDouble();
      final gross = tare + net;
      final cp = contract.productFor(product)!;
      var rate = cp.price;
      if (number == 4115) rate = 8.5;
      final tons = net / 2000;
      final isSaw = product.productClass == ProductClass.sawtimber;
      tickets.add(
        ScaleTicket(
          id: 'sample-ticket-$number',
          saleId: saleId,
          loadTicketNo: '$number',
          millTicketNo: '${isSaw ? 88200 : 458100}${i + 10}',
          date: date,
          mill: isSaw ? mills[1] : mills[0],
          truck: '${[17, 22, 9][i % 3]}',
          product: product,
          grossLbs: gross,
          tareLbs: tare,
          netLbs: number == 4120 ? net + 400 : net,
          volume: double.parse(tons.toStringAsFixed(2)),
          unit: VolumeUnit.ton,
          rate: rate,
          amount: double.parse((tons * rate).toStringAsFixed(2)),
          entryMode: i.isEven ? EntryMode.scan : EntryMode.manual,
          createdAt: date.add(const Duration(days: 3)),
        ),
      );
    }
    tickets.sort((a, b) => b.date.compareTo(a.date));

    final payments = [
      Payment(
        id: 'sample-pay2',
        saleId: saleId,
        date: start.add(const Duration(days: 17)),
        amount: 3180.40,
        reference: 'Check 1187',
      ),
      Payment(
        id: 'sample-pay3',
        saleId: saleId,
        date: start.add(const Duration(days: 31)),
        amount: 2650.15,
        reference: 'ACH 55120',
      ),
    ];

    return SaleBundle(
      sale: sale,
      stands: stands,
      cruiseLines: cruiseLines,
      plots: plots,
      prices: prices,
      contract: contract,
      checklist: checklist,
      tickets: tickets,
      payments: payments,
      acks: const [],
      asOf: now,
    );
  }
}
