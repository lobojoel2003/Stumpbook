import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/geo.dart';
import '../../domain/models.dart';

/// Fonts embedded in every PDF, so units like ″ and ½ print correctly.
class PdfFonts {
  PdfFonts({required ByteData regular, required ByteData medium, required ByteData bold, required ByteData display})
    : regular = pw.Font.ttf(regular),
      medium = pw.Font.ttf(medium),
      bold = pw.Font.ttf(bold),
      display = pw.Font.ttf(display);

  final pw.Font regular;
  final pw.Font medium;
  final pw.Font bold;
  final pw.Font display;

  pw.ThemeData get theme =>
      pw.ThemeData.withFont(base: regular, bold: bold, italic: regular, boldItalic: bold).copyWith(
        defaultTextStyle: pw.TextStyle(font: regular, fontSize: 10, color: PdfStyle.ink, lineSpacing: 2),
      );
}

/// Colors and helpers shared by the PDFs.
class PdfStyle {
  PdfStyle._();

  static const forest = PdfColor.fromInt(0xFF2E5E3E);
  static const bark = PdfColor.fromInt(0xFF7A5230);
  static const amber = PdfColor.fromInt(0xFFD9A441);
  static const paper = PdfColor.fromInt(0xFFF7F3EA);
  static const ink = PdfColor.fromInt(0xFF1F2A22);
  static const muted = PdfColor.fromInt(0xFF5D6B60);
  static const line = PdfColor.fromInt(0xFFD8D2C4);
  static const problem = PdfColor.fromInt(0xFFB3261E);
  static const warning = PdfColor.fromInt(0xFFB26B00);

  static final money = NumberFormat.currency(locale: 'en_US', symbol: '\$');
  static final money0 = NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 0);
  static final number = NumberFormat('#,##0.##', 'en_US');
  static final number1 = NumberFormat('#,##0.0', 'en_US');
  static final date = DateFormat.yMMMMd('en_US');
  static final shortDate = DateFormat.yMd('en_US');
  static final dateTime = DateFormat("EEEE, MMMM d, y 'at' h:mm a", 'en_US');

  static pw.Widget header(PdfFonts f, String kicker, String title, {String? subtitle}) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          kicker.toUpperCase(),
          style: pw.TextStyle(font: f.bold, fontSize: 9, letterSpacing: 1.6, color: forest),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          title,
          style: pw.TextStyle(font: f.display, fontSize: 24, color: ink),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Text(subtitle, style: const pw.TextStyle(fontSize: 11, color: muted)),
        ],
        pw.SizedBox(height: 10),
        pw.Container(height: 2, width: 48, color: amber),
        pw.SizedBox(height: 14),
      ],
    );
  }

  static pw.Widget section(PdfFonts f, String title) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Text(
      title,
      style: pw.TextStyle(font: f.display, fontSize: 14, color: forest),
    ),
  );

  static pw.Widget footer(PdfFonts f, pw.Context context, String left) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 12),
    padding: const pw.EdgeInsets.only(top: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: line, width: 0.5)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(left, style: const pw.TextStyle(fontSize: 8, color: muted)),
        pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: muted),
        ),
      ],
    ),
  );

  static pw.Widget keyValues(PdfFonts f, List<(String, String)> rows) => pw.Table(
    columnWidths: const {0: pw.FixedColumnWidth(130), 1: pw.FlexColumnWidth()},
    children: [
      for (final (k, v) in rows)
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Text(
                k,
                style: pw.TextStyle(font: f.medium, color: muted),
              ),
            ),
            pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: pw.Text(v)),
          ],
        ),
    ],
  );

  static pw.Widget table(
    PdfFonts f, {
    required List<String> headers,
    required List<List<String>> rows,
    List<String>? footer,
    Map<int, pw.TableColumnWidth>? widths,
    Set<int> rightAligned = const {},
  }) {
    pw.Widget cell(String text, int col, {bool head = false, bool foot = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        textAlign: rightAligned.contains(col) ? pw.TextAlign.right : pw.TextAlign.left,
        style: head
            ? pw.TextStyle(font: f.bold, fontSize: 8.5, color: PdfColors.white)
            : foot
            ? pw.TextStyle(font: f.bold)
            : null,
      ),
    );
    return pw.Table(
      columnWidths: widths,
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: line, width: 0.5)),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: forest),
          children: [for (var i = 0; i < headers.length; i++) cell(headers[i], i, head: true)],
        ),
        for (var r = 0; r < rows.length; r++)
          pw.TableRow(
            decoration: pw.BoxDecoration(color: r.isOdd ? paper : PdfColors.white),
            children: [for (var i = 0; i < rows[r].length; i++) cell(rows[r][i], i)],
          ),
        if (footer != null)
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: ink, width: 0.8)),
            ),
            children: [for (var i = 0; i < footer.length; i++) cell(footer[i], i, foot: true)],
          ),
      ],
    );
  }

  static pw.Widget note(String text) => pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: const pw.BoxDecoration(
      color: paper,
      border: pw.Border(left: pw.BorderSide(color: amber, width: 3)),
    ),
    child: pw.Text(text, style: const pw.TextStyle(fontSize: 9, color: muted)),
  );

  /// A vector map of the stands, with a north arrow and a scale bar in feet.
  static pw.Widget standMap(PdfFonts f, List<Stand> stands, {double height = 230}) {
    final drawn = stands.where((s) => s.hasBoundary).toList();
    if (drawn.isEmpty) {
      return pw.Container(
        height: 60,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(border: pw.Border.all(color: line)),
        child: pw.Text('No stand boundary drawn yet.', style: const pw.TextStyle(color: muted)),
      );
    }
    final bounds = Geo.bounds(drawn.expand((s) => s.boundary))!;
    final cosLat = math.cos(bounds.center.latitude * math.pi / 180);
    final colors = [forest, bark, const PdfColor.fromInt(0xFF3F7F8C), const PdfColor.fromInt(0xFF8C6D1F)];

    return pw.LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints?.maxWidth ?? 480;
        const pad = 24.0;
        final spanX = math.max(bounds.width * cosLat, 1e-9);
        final spanY = math.max(bounds.height, 1e-9);
        final scale = math.min((width - 2 * pad) / spanX, (height - 2 * pad) / spanY);
        final offX = (width - spanX * scale) / 2;
        final offY = (height - spanY * scale) / 2;
        PdfPoint project(GeoPoint p) =>
            PdfPoint(offX + (p.longitude - bounds.west) * cosLat * scale, offY + (p.latitude - bounds.south) * scale);
        // Meters per PDF point (1° latitude ≈ 111,320 m).
        final metersPerPoint = 111320 / scale;
        const choicesFt = [50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 2640.0, 5280.0, 10560.0];
        var barFt = choicesFt.first;
        for (final c in choicesFt) {
          if (c * Geo.metersPerFoot / metersPerPoint <= width / 4) barFt = c;
        }
        final barPts = barFt * Geo.metersPerFoot / metersPerPoint;
        final barLabel = barFt >= 2640
            ? '${PdfStyle.number.format(barFt / 5280)} mi'
            : '${barFt.toStringAsFixed(0)} ft';

        return pw.Container(
          height: height,
          width: width,
          decoration: pw.BoxDecoration(
            color: paper,
            border: pw.Border.all(color: line),
          ),
          child: pw.Stack(
            children: [
              pw.CustomPaint(
                size: PdfPoint(width, height),
                painter: (canvas, size) {
                  for (var i = 0; i < drawn.length; i++) {
                    final ring = drawn[i].boundary.map(project).toList();
                    final color = colors[i % colors.length];
                    canvas
                      ..saveContext()
                      ..setGraphicState(PdfGraphicState(fillOpacity: 0.25))
                      ..setFillColor(color)
                      ..moveTo(ring.first.x, ring.first.y);
                    for (final p in ring.skip(1)) {
                      canvas.lineTo(p.x, p.y);
                    }
                    canvas
                      ..closePath()
                      ..fillPath()
                      ..restoreContext();
                    canvas
                      ..setStrokeColor(color)
                      ..setLineWidth(1.4)
                      ..moveTo(ring.first.x, ring.first.y);
                    for (final p in ring.skip(1)) {
                      canvas.lineTo(p.x, p.y);
                    }
                    canvas
                      ..closePath()
                      ..strokePath();
                  }
                  // Scale bar, bottom left.
                  canvas
                    ..setStrokeColor(ink)
                    ..setLineWidth(1)
                    ..moveTo(12, 14)
                    ..lineTo(12 + barPts, 14)
                    ..moveTo(12, 11)
                    ..lineTo(12, 17)
                    ..moveTo(12 + barPts, 11)
                    ..lineTo(12 + barPts, 17)
                    ..strokePath();
                  // North arrow, top right.
                  final x = size.x - 18;
                  final y = size.y - 34;
                  canvas
                    ..setFillColor(ink)
                    ..moveTo(x, y + 18)
                    ..lineTo(x - 5, y)
                    ..lineTo(x, y + 4)
                    ..lineTo(x + 5, y)
                    ..closePath()
                    ..fillPath();
                },
              ),
              pw.Positioned(
                left: 12,
                bottom: 19,
                child: pw.Text(barLabel, style: const pw.TextStyle(fontSize: 7, color: ink)),
              ),
              pw.Positioned(
                right: 14,
                top: 2,
                child: pw.Text('N', style: pw.TextStyle(font: f.bold, fontSize: 8)),
              ),
              for (final s in drawn)
                () {
                  final c = project(Geo.centroid(s.boundary)!);
                  return pw.Positioned(
                    left: c.x - 50,
                    bottom: c.y - 10,
                    child: pw.SizedBox(
                      width: 100,
                      child: pw.Column(
                        children: [
                          pw.Text(
                            s.name,
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(font: f.bold, fontSize: 8),
                          ),
                          pw.Text(
                            '${PdfStyle.number1.format(s.acres)} ac',
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(fontSize: 7, color: muted),
                          ),
                        ],
                      ),
                    ),
                  );
                }(),
            ],
          ),
        );
      },
    );
  }
}
