import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/ticket_parser.dart';

void main() {
  const parser = TicketParser();

  test('southern pine weight ticket', () {
    const text = '''
PINELAND WOOD YARD
Scale Ticket
Ticket No: 458213
Date: 03/14/2026  Time In 07:42
Truck: 17  Trailer: 4
Supplier: Oak Ridge Logging
Product: PINE PULPWOOD
Gross   78,420 lb
Tare    28,160 lb
Net     50,260 lb
Net Tons 25.13
Load Ticket # 1043
''';
    final d = parser.parse(text);
    expect(d.millTicketNo, '458213');
    expect(d.loadTicketNo, '1043');
    expect(d.date, DateTime(2026, 3, 14));
    expect(d.truck, '17');
    expect(d.species?.code, 'pine');
    expect(d.productClass, ProductClass.pulpwood);
    expect(d.grossLbs, 78420);
    expect(d.tareLbs, 28160);
    expect(d.netLbs, 50260);
    expect(d.volume, 25.13);
    expect(d.unit, VolumeUnit.ton);
    expect(d.mill, 'Pineland Wood Yard');
  });

  test('hardwood log scale ticket in board feet', () {
    const text = '''
Allegheny Hardwoods Inc.
LOG SCALE TICKET   No. 20931
Date 4-2-26
Trip Ticket 0517
Species: Red Oak
Logs 38  Scale (Doyle) 2,145 BF
Stumpage Rate \$450.00/MBF
Amount \$965.25
''';
    final d = parser.parse(text);
    expect(d.millTicketNo, '20931');
    expect(d.loadTicketNo, '0517');
    expect(d.date, DateTime(2026, 4, 2));
    expect(d.species?.code, 'red_oak');
    expect(d.volume, closeTo(2.145, 1e-9));
    expect(d.unit, VolumeUnit.mbfDoyle);
    expect(d.rate, 450);
    expect(d.amount, 965.25);
    expect(d.mill, 'Allegheny Hardwoods Inc.');
  });

  test('settlement statement with prefixed haul ticket', () {
    const text = '''
SETTLEMENT STATEMENT
Mill Tkt 88812   Haul Tkt A-1044
Date: Mar 15, 2026
Product Pine Sawtimber
Net Wt 52,880
Tons 26.44
Rate 28.50
Stumpage \$753.54
''';
    final d = parser.parse(text);
    expect(d.millTicketNo, '88812');
    expect(d.loadTicketNo, 'A-1044');
    expect(d.date, DateTime(2026, 3, 15));
    expect(d.species?.code, 'pine');
    expect(d.productClass, ProductClass.sawtimber);
    expect(d.netLbs, 52880);
    expect(d.volume, 26.44);
    expect(d.rate, 28.5);
    expect(d.amount, 753.54);
  });

  test('labels and values on separate lines, OCR letter-for-digit errors', () {
    const text = '''
Ridge Lumber Co.
Ticket
55O19
Gross
7l,24O
Tare
27,900
2026-05-09
Chip-n-saw pine
''';
    final d = parser.parse(text);
    expect(d.millTicketNo, '55019');
    expect(d.grossLbs, 71240);
    expect(d.tareLbs, 27900);
    expect(d.netLbs, 43340, reason: 'net is computed from gross − tare');
    expect(d.date, DateTime(2026, 5, 9));
    expect(d.productClass, ProductClass.chipNSaw);
    expect(d.species?.code, 'pine');
    expect(d.unit, VolumeUnit.ton);
  });

  test('cords', () {
    final d = parser.parse('North Paper Mill\nAspen pulpwood 4.25 cords\nDate 10/01/2026');
    expect(d.volume, 4.25);
    expect(d.unit, VolumeUnit.cord);
    expect(d.species?.code, 'aspen');
  });

  test('empty text finds nothing', () {
    final d = parser.parse('   \n  ');
    expect(d.isEmpty, isTrue);
    expect(d.product, isNull);
  });

  test('records which fields were found', () {
    final d = parser.parse('Ticket No 123\nGross 70,000\n');
    expect(d.found, containsAll(['millTicketNo', 'grossLbs']));
    expect(d.found, isNot(contains('amount')));
  });
}
