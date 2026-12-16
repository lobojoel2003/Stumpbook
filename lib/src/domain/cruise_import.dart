import 'package:csv/csv.dart';

import 'catalog.dart';

/// The two cruise layouts Stumpbook reads.
enum CruiseFileKind {
  /// One row per product with a total volume ("Red oak, sawtimber, 42.6, MBF Doyle").
  summary,

  /// One row per tallied tree with a plot number, DBH and height.
  treeTally,
}

/// A product total from a summary cruise.
class ImportedLine {
  const ImportedLine({
    required this.product,
    required this.volume,
    required this.unit,
    this.trees,
    this.standName,
    required this.row,
  });

  final Product product;
  final double volume;
  final VolumeUnit unit;
  final int? trees;
  final String? standName;

  /// 1-based row in the file, for messages.
  final int row;
}

/// A tree from a tree-tally cruise.
class ImportedTree {
  const ImportedTree({
    required this.plot,
    required this.product,
    required this.dbh,
    required this.logs,
    this.count = 1,
    required this.row,
  });

  final int plot;
  final Product product;
  final double dbh;
  final double logs;
  final int count;
  final int row;
}

class CruiseImportResult {
  const CruiseImportResult({
    required this.kind,
    required this.headers,
    this.lines = const [],
    this.trees = const [],
    this.warnings = const [],
  });

  final CruiseFileKind kind;
  final List<String> headers;
  final List<ImportedLine> lines;
  final List<ImportedTree> trees;
  final List<String> warnings;

  bool get isEmpty => lines.isEmpty && trees.isEmpty;

  int get plotCount => trees.map((t) => t.plot).toSet().length;
}

class CruiseImportException implements Exception {
  const CruiseImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads a forester's cruise exported as CSV.
///
/// Column names are matched loosely, so exports from spreadsheets and
/// common cruise programs work without editing: "Species", "Product",
/// "Volume", "Unit" for a summary, or "Plot", "Species", "DBH", "Logs" for
/// a tree tally. A volume column can carry its unit in the name, such as
/// "Tons" or "Volume (MBF Doyle)".
class CruiseImporter {
  const CruiseImporter({this.defaultRule = VolumeUnit.mbfDoyle});

  /// The board-foot unit to assume when a file says MBF without a log rule.
  final VolumeUnit defaultRule;

  static const _species = ['species', 'spp', 'sp', 'species group', 'common name', 'species name'];
  static const _productCols = ['product', 'product class', 'class', 'product type', 'prod', 'products'];
  static const _volume = [
    'volume',
    'vol',
    'total volume',
    'quantity',
    'qty',
    'amount',
    'total',
    'net volume',
    'net vol',
    'gross volume',
  ];
  static const _unit = ['unit', 'units', 'uom', 'measure', 'unit of measure'];
  static const _trees = ['trees', 'tree count', 'stems', 'number of trees', 'no trees', '# trees'];
  static const _stand = ['stand', 'tract', 'harvest unit', 'stand name', 'compartment'];
  static const _dbh = ['dbh', 'diameter', 'dia', 'd b h', 'dbh in', 'dbh inches'];
  static const _logs = [
    'logs',
    'merch logs',
    '16 logs',
    'number of logs',
    'height logs',
    'merch height',
    'merch ht',
    'ht logs',
    'log height',
    'no logs',
  ];
  static const _heightFeet = [
    'height ft',
    'merch height ft',
    'merch ht ft',
    'height feet',
    'ht ft',
    'merchantable height ft',
  ];
  static const _plot = ['plot', 'plot no', 'plot number', 'point', 'pt', 'plot id'];
  static const _count = ['count', 'tally', 'frequency', 'freq', 'tree count', 'expansion count'];

  static String _norm(String h) => h.toLowerCase().replaceAll(RegExp(r'[^a-z0-9#]+'), ' ').trim();

  static int _find(List<String> headers, List<String> names, {Set<int> skip = const {}}) {
    for (final name in names) {
      for (var i = 0; i < headers.length; i++) {
        if (!skip.contains(i) && headers[i] == name) return i;
      }
    }
    for (final name in names) {
      for (var i = 0; i < headers.length; i++) {
        if (skip.contains(i)) continue;
        if (headers[i].startsWith('$name ') || headers[i].endsWith(' $name')) return i;
      }
    }
    return -1;
  }

  static double? _number(Object? v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    final s = v.toString().replaceAll(RegExp(r'[,\$\s]'), '');
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }

  CruiseImportResult parse(String content) {
    var text = content;
    if (text.startsWith('﻿')) text = text.substring(1);
    final List<List<dynamic>> rows;
    try {
      rows = Csv().decode(text);
    } catch (e) {
      throw CruiseImportException('This file could not be read as CSV ($e).');
    }
    // Skip title rows above the header: the header is the first row with a
    // species column.
    var headerIndex = -1;
    for (var i = 0; i < rows.length && i < 15; i++) {
      final normalized = rows[i].map((c) => _norm(c.toString())).toList();
      if (_find(normalized, _species) >= 0) {
        headerIndex = i;
        break;
      }
    }
    if (headerIndex < 0) {
      throw const CruiseImportException(
        'No "Species" column found. The first row of the file should name the columns.',
      );
    }
    final rawHeaders = rows[headerIndex].map((c) => c.toString().trim()).toList();
    final headers = rawHeaders.map(_norm).toList();
    final body = rows.sublist(headerIndex + 1);

    final dbhCol = _find(headers, _dbh);
    if (dbhCol >= 0) return _parseTally(rawHeaders, headers, body, headerIndex, dbhCol);
    return _parseSummary(rawHeaders, headers, body, headerIndex);
  }

  CruiseImportResult _parseSummary(
    List<String> rawHeaders,
    List<String> headers,
    List<List<dynamic>> body,
    int headerIndex,
  ) {
    final speciesCol = _find(headers, _species);
    final productCol = _find(headers, _productCols);
    final unitCol = _find(headers, _unit);
    final treesCol = _find(headers, _trees);
    final standCol = _find(headers, _stand);
    var volumeCol = _find(headers, _volume, skip: {speciesCol, productCol, unitCol});
    VolumeUnit? headerUnit;
    var headerFactor = 1.0;
    if (volumeCol >= 0) {
      final m = VolumeUnit.match(rawHeaders[volumeCol], defaultRule: defaultRule);
      if (m != null) {
        headerUnit = m.$1;
        headerFactor = m.$2;
      }
    } else {
      // A column named for its unit: "Tons", "MBF Doyle", "Cords".
      for (var i = 0; i < headers.length; i++) {
        if ({speciesCol, productCol, unitCol, treesCol, standCol}.contains(i)) continue;
        final m = VolumeUnit.match(rawHeaders[i], defaultRule: defaultRule);
        if (m != null) {
          volumeCol = i;
          headerUnit = m.$1;
          headerFactor = m.$2;
          break;
        }
      }
    }
    if (volumeCol < 0) {
      throw const CruiseImportException('No volume column found. Name it "Volume", "Tons", "MBF" or "Cords".');
    }
    if (unitCol < 0 && headerUnit == null) {
      throw const CruiseImportException(
        'No unit found. Add a "Unit" column (tons, MBF Doyle, cords) or put the unit in the volume column name.',
      );
    }

    final lines = <ImportedLine>[];
    final warnings = <String>[];
    for (var i = 0; i < body.length; i++) {
      final row = body[i];
      final rowNo = headerIndex + i + 2;
      String cell(int c) => c >= 0 && c < row.length ? row[c].toString().trim() : '';
      final speciesText = cell(speciesCol);
      if (speciesText.isEmpty) continue;
      if (RegExp(r'^(total|totals|grand total|sum)\b', caseSensitive: false).hasMatch(speciesText)) {
        continue;
      }
      final volume = _number(cell(volumeCol));
      if (volume == null || volume <= 0) {
        if (cell(volumeCol).isNotEmpty) {
          warnings.add('Row $rowNo: "${cell(volumeCol)}" is not a volume; skipped.');
        }
        continue;
      }
      VolumeUnit unit;
      double factor;
      if (unitCol >= 0 && cell(unitCol).isNotEmpty) {
        final m = VolumeUnit.match(cell(unitCol), defaultRule: defaultRule);
        if (m == null) {
          warnings.add('Row $rowNo: unit "${cell(unitCol)}" not recognized; skipped.');
          continue;
        }
        unit = m.$1;
        factor = m.$2;
      } else if (headerUnit != null) {
        unit = headerUnit;
        factor = headerFactor;
      } else {
        warnings.add('Row $rowNo: no unit; skipped.');
        continue;
      }
      final (product, note) = _toProduct(speciesText, cell(productCol), unit);
      if (note != null) warnings.add('Row $rowNo: $note');
      final trees = _number(cell(treesCol));
      lines.add(
        ImportedLine(
          product: product,
          volume: volume * factor,
          unit: unit,
          trees: trees?.round(),
          standName: cell(standCol).isEmpty ? null : cell(standCol),
          row: rowNo,
        ),
      );
    }
    if (lines.isEmpty) {
      throw const CruiseImportException('No volumes were found in the file.');
    }
    return CruiseImportResult(kind: CruiseFileKind.summary, headers: rawHeaders, lines: lines, warnings: warnings);
  }

  CruiseImportResult _parseTally(
    List<String> rawHeaders,
    List<String> headers,
    List<List<dynamic>> body,
    int headerIndex,
    int dbhCol,
  ) {
    final speciesCol = _find(headers, _species);
    final productCol = _find(headers, _productCols);
    final plotCol = _find(headers, _plot);
    final heightFtCol = _find(headers, _heightFeet);
    final logsCol = _find(headers, _logs, skip: {heightFtCol});
    final countCol = _find(headers, _count, skip: {speciesCol, plotCol});
    if (plotCol < 0) {
      throw const CruiseImportException('A tree tally needs a "Plot" column.');
    }
    if (logsCol < 0 && heightFtCol < 0) {
      throw const CruiseImportException('A tree tally needs a "Logs" column (16-foot logs) or a "Height ft" column.');
    }
    final trees = <ImportedTree>[];
    final warnings = <String>[];
    for (var i = 0; i < body.length; i++) {
      final row = body[i];
      final rowNo = headerIndex + i + 2;
      String cell(int c) => c >= 0 && c < row.length ? row[c].toString().trim() : '';
      final speciesText = cell(speciesCol);
      if (speciesText.isEmpty) continue;
      final plot = _number(cell(plotCol));
      final dbh = _number(cell(dbhCol));
      if (plot == null || dbh == null || dbh <= 0) {
        warnings.add('Row $rowNo: missing plot or DBH; skipped.');
        continue;
      }
      double? logs = _number(cell(logsCol));
      if (logs == null && heightFtCol >= 0) {
        final ft = _number(cell(heightFtCol));
        if (ft != null) logs = (ft / 16 * 2).round() / 2;
      }
      if (logs == null || logs <= 0) {
        warnings.add('Row $rowNo: missing height; skipped.');
        continue;
      }
      final count = _number(cell(countCol))?.round() ?? 1;
      final productText = cell(productCol);
      final cls =
          ProductClass.match(productText) ??
          (dbh >= (SpeciesCatalog.match(speciesText)?.woodType == WoodType.softwood ? 10 : 12)
              ? ProductClass.sawtimber
              : ProductClass.pulpwood);
      final (product, note) = _toProduct(speciesText, cls.label, VolumeUnit.ton);
      if (note != null) warnings.add('Row $rowNo: $note');
      trees.add(
        ImportedTree(
          plot: plot.round(),
          product: product,
          dbh: dbh,
          logs: logs,
          count: count < 1 ? 1 : count,
          row: rowNo,
        ),
      );
    }
    if (trees.isEmpty) {
      throw const CruiseImportException('No trees were found in the file.');
    }
    return CruiseImportResult(kind: CruiseFileKind.treeTally, headers: rawHeaders, trees: trees, warnings: warnings);
  }

  (Product, String?) _toProduct(String speciesText, String productText, VolumeUnit unit) {
    String? note;
    var species = SpeciesCatalog.match(speciesText);
    if (species == null) {
      final softwoodHint = RegExp(
        r'pine|fir|spruce|cedar|hemlock|cypress|larch|tamarack',
        caseSensitive: false,
      ).hasMatch(speciesText);
      species = SpeciesCatalog.byCode(softwoodHint ? 'mixed_softwood' : 'mixed_hardwood');
      note = '"$speciesText" imported as ${species.name}.';
    }
    final cls =
        ProductClass.match(productText) ??
        ProductClass.match(speciesText) ??
        (unit == VolumeUnit.cord ? ProductClass.pulpwood : ProductClass.sawtimber);
    return (Product(species.code, cls), note);
  }
}
