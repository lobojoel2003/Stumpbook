import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/data/repository.dart';
import 'package:stumpbook/src/data/sample_sale.dart';
import 'package:stumpbook/src/domain/models.dart';
import 'package:stumpbook/src/services/exports.dart';
import 'package:stumpbook/src/services/pdf/pdf_theme.dart';
import 'package:stumpbook/src/services/pdf/reports.dart';

ByteData _font(String name) => ByteData.sublistView(File('assets/fonts/$name').readAsBytesSync());

void main() {
  final fonts = PdfFonts(
    regular: _font('Inter-Regular.ttf'),
    medium: _font('Inter-Medium.ttf'),
    bold: _font('Inter-Bold.ttf'),
    display: _font('Fraunces-SemiBold.ttf'),
  );
  final reports = Reports(fonts);
  final sample = SampleSale.build(now: DateTime(2026, 12, 16));

  bool isPdf(Uint8List bytes) => String.fromCharCodes(bytes.take(5)) == '%PDF-';

  // Set STUMPBOOK_PDF_DIR to keep the files for a look.
  Future<void> keep(String name, Uint8List bytes) async {
    final dir = Platform.environment['STUMPBOOK_PDF_DIR'];
    if (dir != null) await File('$dir/$name').writeAsBytes(bytes);
  }

  test('bid package for a pay-as-cut sale', () async {
    final bytes = await reports.bidPackage(sample);
    expect(isPdf(bytes), isTrue);
    expect(bytes.length, greaterThan(10000));
    await keep('bid_package.pdf', bytes);
  });

  test('bid package for a lump-sum sale with no stands or volumes', () async {
    final bare = SaleBundle(
      sale: Sale(
        id: 'x',
        name: 'Bare',
        bid: const BidSettings(saleType: SaleType.lumpSum),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
    final bytes = await reports.bidPackage(bare);
    expect(isPdf(bytes), isTrue);
    await keep('bid_package_bare.pdf', bytes);
  });

  test('checklist', () async {
    final bytes = await reports.checklist(sample);
    expect(isPdf(bytes), isTrue);
    await keep('checklist.pdf', bytes);
  });

  test('harvest report', () async {
    final bytes = await reports.harvestReport(sample, today: DateTime(2026, 12, 16));
    expect(isPdf(bytes), isTrue);
    await keep('harvest_report.pdf', bytes);
  });

  test('tickets CSV', () {
    final csv = CsvExports.tickets(sample);
    final lines = csv.trim().split('\n');
    expect(lines.first, startsWith('Date,Load ticket,Mill ticket'));
    expect(lines, hasLength(sample.tickets.length + 1));
  });
}
