import 'package:csv/csv.dart';
import 'package:flutter/services.dart';

import '../data/repository.dart';
import '../domain/models.dart';
import 'pdf/pdf_theme.dart';

/// Loads the PDF fonts from the app bundle.
Future<PdfFonts> loadPdfFonts([AssetBundle? bundle]) async {
  final b = bundle ?? rootBundle;
  return PdfFonts(
    regular: await b.load('assets/fonts/Inter-Regular.ttf'),
    medium: await b.load('assets/fonts/Inter-Medium.ttf'),
    bold: await b.load('assets/fonts/Inter-Bold.ttf'),
    display: await b.load('assets/fonts/Fraunces-SemiBold.ttf'),
  );
}

/// Spreadsheet-friendly exports.
class CsvExports {
  CsvExports._();

  static String tickets(SaleBundle b) {
    final rows = <List<Object?>>[
      [
        'Date',
        'Load ticket',
        'Mill ticket',
        'Mill',
        'Truck',
        'Species',
        'Product',
        'Gross lb',
        'Tare lb',
        'Net lb',
        'Volume',
        'Unit',
        'Rate',
        'Amount',
        'Entry',
        'Note',
      ],
      for (final t in [...b.tickets]..sort((a, b) => a.date.compareTo(b.date)))
        [
          dateToDb(t.date),
          t.loadTicketNo,
          t.millTicketNo,
          t.mill,
          t.truck,
          t.product.species.name,
          t.product.productClass.label,
          t.grossLbs,
          t.tareLbs,
          t.effectiveNetLbs,
          t.effectiveVolume,
          t.unit.label,
          t.rate,
          t.effectiveAmount,
          t.entryMode.key,
          t.note,
        ],
    ];
    return Csv(lineDelimiter: '\n').encode(rows);
  }
}
