import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/cruise.dart';
import 'package:stumpbook/src/domain/harvest_check.dart';
import 'package:stumpbook/src/domain/models.dart';

const pineSaw = Product('pine', ProductClass.sawtimber);
const pinePulp = Product('pine', ProductClass.pulpwood);
const oakSaw = Product('red_oak', ProductClass.sawtimber);

ScaleTicket ticket(
  String load, {
  String id = '',
  String mill = 'Pineland',
  String millNo = '',
  DateTime? date,
  Product product = pinePulp,
  double? gross,
  double? tare,
  double? net,
  double? volume,
  VolumeUnit unit = VolumeUnit.ton,
  double? rate,
  double? amount,
  String truck = '',
}) => ScaleTicket(
  id: id.isEmpty ? 'id-$load-$millNo' : id,
  saleId: 's',
  loadTicketNo: load,
  millTicketNo: millNo,
  date: date ?? DateTime(2026, 3, 10),
  mill: mill,
  truck: truck,
  product: product,
  grossLbs: gross,
  tareLbs: tare,
  netLbs: net,
  volume: volume,
  unit: unit,
  rate: rate,
  amount: amount,
  createdAt: DateTime(2026, 3, 10),
);

Contract contract({
  SaleType type = SaleType.perUnit,
  List<ContractProduct>? products,
  DateTime? startsOn,
  DateTime? endsOn,
  String bookFrom = '',
  String bookTo = '',
  double lumpSum = 0,
  int terms = 14,
}) => Contract(
  saleId: 's',
  buyerName: 'Oak Ridge Timber',
  saleType: type,
  lumpSumAmount: lumpSum,
  startsOn: startsOn,
  endsOn: endsOn,
  ticketBookFrom: bookFrom,
  ticketBookTo: bookTo,
  paymentTermsDays: terms,
  products:
      products ??
      const [
        ContractProduct(id: 'a', saleId: 's', product: pinePulp, unit: VolumeUnit.ton, price: 9),
        ContractProduct(id: 'b', saleId: 's', product: pineSaw, unit: VolumeUnit.ton, price: 28.5),
      ],
);

const noCruise = CruiseSummary(basis: CruiseBasis.none, products: [], plotEstimate: PlotEstimate.empty);

HarvestReport run(
  List<ScaleTicket> tickets, {
  Contract? c,
  CruiseSummary cruise = noCruise,
  List<Payment> payments = const [],
  List<FlagAck> acks = const [],
  DateTime? today,
}) => HarvestChecker.check(
  tickets: tickets,
  contract: c,
  cruise: cruise,
  payments: payments,
  acks: acks,
  today: today ?? DateTime(2026, 3, 12),
);

Iterable<String> keys(HarvestReport r) => r.flags.map((f) => f.key);

void main() {
  group('ticket numbers', () {
    test('finds a missing load ticket between two recorded ones', () {
      final r = run([ticket('1042', volume: 25), ticket('1044', volume: 25)]);
      final f = r.flags.singleWhere((f) => f.kind == FlagKind.missingTicket);
      expect(f.key, 'gap:1043-1043');
      expect(f.severity, FlagSeverity.problem);
      expect(f.title, contains('#1043'));
    });

    test('reports a run of missing tickets as one flag', () {
      final r = run([ticket('A-10', volume: 1), ticket('A-14', volume: 1)]);
      final f = r.flags.singleWhere((f) => f.kind == FlagKind.missingTicket);
      expect(f.title, contains('3 load tickets missing'));
      expect(f.title, contains('#A-11–A-13'));
    });

    test('a big jump is a note, not a problem', () {
      final r = run([ticket('100', volume: 1), ticket('900', volume: 1)]);
      final f = r.flags.singleWhere((f) => f.kind == FlagKind.missingTicket);
      expect(f.severity, FlagSeverity.info);
    });

    test('prefixes are separate sequences', () {
      final r = run([ticket('A-1', volume: 1), ticket('B-3', volume: 1)]);
      expect(r.flags.where((f) => f.kind == FlagKind.missingTicket), isEmpty);
    });

    test('tickets missing from the start of the book', () {
      final r = run([ticket('1003', volume: 1)], c: contract(bookFrom: '1001', bookTo: '1050'));
      expect(keys(r), contains('gap:1001-1002'));
    });

    test('tickets past the end of the book', () {
      final r = run([
        ticket('1050', volume: 1),
        ticket('1051', volume: 1),
      ], c: contract(bookFrom: '1001', bookTo: '1050'));
      expect(r.flags.any((f) => f.key.startsWith('outside-book')), isTrue);
    });

    test('duplicate load ticket numbers', () {
      final r = run([ticket('77', id: 'x', millNo: '1', volume: 1), ticket('77', id: 'y', millNo: '2', volume: 1)]);
      final f = r.flags.singleWhere((f) => f.kind == FlagKind.duplicateTicket);
      expect(f.ticketIds, ['x', 'y']);
    });

    test('duplicate mill ticket from the same mill', () {
      final r = run([ticket('1', millNo: '555', volume: 1), ticket('2', millNo: '555', volume: 1)]);
      expect(keys(r), contains('dup-mill:pineland|555'));
    });

    test('missing load ticket number', () {
      final r = run([ticket('', millNo: '9', volume: 1)]);
      expect(r.flags.single.kind, FlagKind.noTicketNumber);
    });

    test('identical loads with different numbers', () {
      final r = run([
        ticket('1', millNo: 'a', net: 50000, truck: '17'),
        ticket('2', millNo: 'b', net: 50000, truck: '17'),
      ]);
      expect(r.flags.any((f) => f.kind == FlagKind.possibleDuplicate), isTrue);
    });
  });

  group('against the contract', () {
    test('price on ticket differs from contract', () {
      final r = run([ticket('1', volume: 25, rate: 8.5)], c: contract());
      final f = r.flags.singleWhere((f) => f.kind == FlagKind.priceMismatch);
      expect(f.title, contains('\$8.50/ton'));
      expect(f.title, contains('\$9.00/ton'));
      expect(f.detail, contains('\$225.00'));
    });

    test('amount paid differs from volume × contract price', () {
      final r = run([ticket('1', volume: 25, amount: 200)], c: contract());
      final f = r.flags.singleWhere((f) => f.kind == FlagKind.amountMismatch);
      expect(f.title, contains('paid \$200.00'));
      expect(f.title, contains('\$225.00'));
    });

    test('correct ticket raises nothing', () {
      final r = run([ticket('1', volume: 25, rate: 9, amount: 225)], c: contract());
      expect(r.flags, isEmpty);
    });

    test('product not in the contract', () {
      final r = run([ticket('1', volume: 2, product: oakSaw)], c: contract());
      expect(r.flags.single.kind, FlagKind.unknownProduct);
    });

    test('unit differs from the contract', () {
      final r = run([ticket('1', volume: 2, unit: VolumeUnit.cord)], c: contract());
      expect(r.flags.single.kind, FlagKind.unitDiffers);
      expect(r.flags.single.severity, FlagSeverity.info);
    });

    test('dates outside the contract', () {
      final c = contract(startsOn: DateTime(2026, 3, 1), endsOn: DateTime(2026, 3, 5));
      final r = run([
        ticket('1', volume: 1, date: DateTime(2026, 2, 27)),
        ticket('2', volume: 1, date: DateTime(2026, 3, 9)),
      ], c: c);
      expect(r.flags.where((f) => f.kind == FlagKind.outsideContract), hasLength(2));
    });

    test('future-dated ticket', () {
      final r = run([ticket('1', volume: 1, date: DateTime(2026, 4, 1))]);
      expect(r.flags.single.kind, FlagKind.futureDate);
    });
  });

  group('weights', () {
    test('gross − tare must equal net', () {
      final r = run([ticket('1', gross: 78420, tare: 28160, net: 50000)]);
      expect(r.flags.single.kind, FlagKind.weightMath);
    });

    test('tons must match net pounds', () {
      final r = run([ticket('1', net: 50260, volume: 26)]);
      expect(r.flags.single.key, startsWith('tons:'));
    });

    test('tons are derived from net weight', () {
      final r = run([ticket('1', gross: 78420, tare: 28160)], c: contract());
      final pulp = r.tally.singleWhere((t) => t.product == pinePulp);
      expect(pulp.harvested, closeTo(25.13, 1e-9));
      expect(pulp.value, closeTo(25.13 * 9, 1e-9));
    });
  });

  group('tally and payments', () {
    final cruise = CruiseSummary(
      basis: CruiseBasis.forester,
      products: const [
        ProductVolume(product: pinePulp, volume: 100, unit: VolumeUnit.ton),
        ProductVolume(product: pineSaw, volume: 300, unit: VolumeUnit.ton),
      ],
      plotEstimate: PlotEstimate.empty,
    );

    test('tallies loads against the cruise', () {
      final r = run([ticket('1', volume: 25), ticket('2', volume: 30)], c: contract(), cruise: cruise);
      final pulp = r.tally.firstWhere((t) => t.product == pinePulp);
      expect(pulp.loads, 2);
      expect(pulp.harvested, 55);
      expect(pulp.fractionOfCruise, closeTo(0.55, 1e-9));
      expect(pulp.value, 55 * 9);
      final saw = r.tally.firstWhere((t) => t.product == pineSaw);
      expect(saw.loads, 0);
      expect(saw.cruise, 300);
    });

    test('flags harvest well over the cruise', () {
      final r = run([for (var i = 1; i <= 5; i++) ticket('$i', volume: 25)], c: contract(), cruise: cruise);
      expect(r.flags.single.kind, FlagKind.overCruise);
      expect(r.flags.single.title, contains('25% over'));
    });

    test('flags products not in the cruise', () {
      final r = run([ticket('1', volume: 1, product: oakSaw)], cruise: cruise);
      expect(r.flags.single.kind, FlagKind.notCruised);
    });

    test('payments behind after the payment terms', () {
      final r = run(
        [ticket('1', volume: 20, date: DateTime(2026, 2, 1)), ticket('2', volume: 20, date: DateTime(2026, 3, 10))],
        c: contract(terms: 14),
        payments: [Payment(id: 'p', saleId: 's', date: DateTime(2026, 2, 20), amount: 100)],
      );
      expect(r.payments.earned, 360);
      expect(r.payments.dueNow, 180);
      expect(r.payments.received, 100);
      expect(r.payments.balance, 260);
      expect(r.payments.overdue, 80);
      expect(r.flags.single.kind, FlagKind.paymentBehind);
    });

    test('lump sum is due once cutting starts', () {
      final r = run(
        [ticket('1', volume: 20)],
        c: contract(type: SaleType.lumpSum, lumpSum: 50000),
        payments: [Payment(id: 'p', saleId: 's', date: DateTime(2026, 2, 20), amount: 50000)],
      );
      expect(r.payments.earned, 50000);
      expect(r.payments.balance, 0);
      expect(r.flags, isEmpty);
    });

    test('acknowledged flags move out of the open list', () {
      final tickets = [ticket('1', volume: 1), ticket('3', volume: 1)];
      final open = run(tickets);
      expect(open.flags, hasLength(1));
      final acked = run(
        tickets,
        acks: [FlagAck(saleId: 's', flagKey: open.flags.single.key, note: 'voided', at: DateTime(2026))],
      );
      expect(acked.flags, isEmpty);
      expect(acked.acknowledged, hasLength(1));
    });

    test('flags are indexed by ticket and sorted by severity', () {
      final r = run([ticket('1', id: 'a', volume: 25, rate: 7), ticket('', id: 'b', volume: 1)], c: contract());
      expect(r.flags.first.severity, FlagSeverity.problem);
      expect(r.flagsByTicket['a'], isNotEmpty);
      expect(r.flagsByTicket['b'], isNotEmpty);
      expect(r.problemCount, 1);
      expect(r.firstLoad, DateTime(2026, 3, 10));
    });
  });

  test('money formatting', () {
    expect(HarvestChecker.money(1234567.891), '\$1,234,567.89');
    expect(HarvestChecker.money(-5), '-\$5.00');
    expect(HarvestChecker.money(0.5), '\$0.50');
  });

  test('ticket number splitting', () {
    expect(HarvestChecker.splitTicketNumber('A-1043'), ('A-', 1043));
    expect(HarvestChecker.splitTicketNumber(' 0517 '), ('', 517));
    expect(HarvestChecker.splitTicketNumber('VOID'), isNull);
  });
}
