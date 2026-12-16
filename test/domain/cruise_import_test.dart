import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/cruise_import.dart';

void main() {
  const importer = CruiseImporter();

  test('summary cruise with a unit column', () {
    const csv = '''
Species,Product,Volume,Unit,Trees
Red Oak,Sawtimber,42.6,MBF Doyle,310
White Oak,Sawtimber,18.25,MBF Doyle,140
Yellow Poplar,Sawlogs,"12,400",BF Doyle,95
Mixed Hardwood,Pulpwood,380,tons,
Total,,,,
''';
    final r = importer.parse(csv);
    expect(r.kind, CruiseFileKind.summary);
    expect(r.lines, hasLength(4));
    expect(r.lines[0].product, const Product('red_oak', ProductClass.sawtimber));
    expect(r.lines[0].volume, 42.6);
    expect(r.lines[0].unit, VolumeUnit.mbfDoyle);
    expect(r.lines[0].trees, 310);
    expect(r.lines[2].volume, closeTo(12.4, 1e-9), reason: 'board feet → MBF');
    expect(r.lines[3].unit, VolumeUnit.ton);
    expect(r.lines[3].product.productClass, ProductClass.pulpwood);
    expect(r.warnings, isEmpty);
  });

  test('unit in the volume column name, title rows above the header', () {
    const csv = '''
Miller Farm timber cruise
Cruised by J. Forester
Species;Product;Tons
Loblolly pine;Sawtimber;1240.5
Loblolly pine;Chip-n-saw;860
Pine;Pulpwood;2100
''';
    final r = importer.parse(csv);
    expect(r.lines, hasLength(3));
    expect(r.lines.every((l) => l.unit == VolumeUnit.ton), isTrue);
    expect(r.lines[1].product.productClass, ProductClass.chipNSaw);
    expect(r.lines[0].product.speciesCode, 'pine');
  });

  test('unknown species become a mixed group with a warning', () {
    const csv = 'Species,Volume,Unit\nSassafras,2,MBF Scribner\nTamarack pine,1,mbf\n';
    final r = importer.parse(csv);
    expect(r.lines[0].product.speciesCode, 'mixed_hardwood');
    expect(r.lines[0].unit, VolumeUnit.mbfScribner);
    expect(r.lines[1].product.speciesCode, 'pine', reason: '"pine" alias matches');
    expect(r.warnings.single, contains('Sassafras'));
  });

  test('tree tally', () {
    const csv = '''
Plot,Species,DBH,Logs,Product,Count
1,Red oak,18,2.5,,1
1,Red maple,10,2,Pulpwood,2
2,White oak,22,3,Sawtimber,1
2,Black cherry,16,,,1
''';
    final r = importer.parse(csv);
    expect(r.kind, CruiseFileKind.treeTally);
    expect(r.trees, hasLength(3));
    expect(r.plotCount, 2);
    expect(r.trees[0].product.productClass, ProductClass.sawtimber);
    expect(r.trees[1].count, 2);
    expect(r.trees[1].product, const Product('soft_maple', ProductClass.pulpwood));
    expect(r.warnings.single, contains('Row 5'));
  });

  test('tree tally with height in feet', () {
    const csv = 'Plot,Species,DBH,Height ft\n1,Loblolly,12,40\n';
    final r = importer.parse(csv);
    expect(r.trees.single.logs, 2.5);
  });

  test('errors explain what is missing', () {
    expect(() => importer.parse('a,b\n1,2'), throwsA(isA<CruiseImportException>()));
    expect(
      () => importer.parse('Species,Product\nRed oak,Saw\n'),
      throwsA(predicate((e) => e.toString().contains('volume'))),
    );
    expect(
      () => importer.parse('Species,Volume\nRed oak,2\n'),
      throwsA(predicate((e) => e.toString().contains('unit'))),
    );
  });

  test('species matching prefers the longest alias', () {
    expect(SpeciesCatalog.match('Eastern White Pine')?.code, 'white_pine');
    expect(SpeciesCatalog.match('LOBLOLLY')?.code, 'pine');
    expect(SpeciesCatalog.match('N. Red Oak')?.code, 'red_oak');
    expect(SpeciesCatalog.match('zzz'), isNull);
  });

  test('unit matching', () {
    expect(VolumeUnit.match('MBF Scribner'), (VolumeUnit.mbfScribner, 1.0));
    expect(VolumeUnit.match('bf'), (VolumeUnit.mbfDoyle, 0.001));
    expect(VolumeUnit.match('Int 1/4 MBF')!.$1, VolumeUnit.mbfInternational);
    expect(VolumeUnit.match('cds'), (VolumeUnit.cord, 1.0));
    expect(VolumeUnit.match('gallons'), isNull);
  });
}
