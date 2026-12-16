import 'catalog.dart';

/// Fields read from a photographed scale ticket, before the owner checks
/// them. Every field is optional: OCR misses things and tickets differ by
/// mill.
class TicketDraft {
  String? loadTicketNo;
  String? millTicketNo;
  DateTime? date;
  String? mill;
  String? truck;
  Species? species;
  ProductClass? productClass;
  double? grossLbs;
  double? tareLbs;
  double? netLbs;
  double? volume;
  VolumeUnit? unit;
  double? rate;
  double? amount;

  /// Names of the fields that were found, for highlighting in the form.
  final Set<String> found = {};

  bool get isEmpty => found.isEmpty;

  Product? get product => species == null && productClass == null
      ? null
      : Product(species?.code ?? 'mixed_hardwood', productClass ?? ProductClass.sawtimber);
}

/// Reads scale-ticket fields out of OCR text.
///
/// Mill tickets have no standard layout, so this looks for the labels mills
/// commonly print ("Ticket No", "Gross", "Tare", "Net Tons", "Doyle",
/// "Rate") and the values next to them, on the same line or the next one.
/// The owner always reviews the result before it is saved.
class TicketParser {
  const TicketParser({this.defaultRule = VolumeUnit.mbfDoyle});

  /// The board-foot unit to assume when a ticket shows board feet without
  /// naming a log rule.
  final VolumeUnit defaultRule;

  static final _num = r'(\d{1,3}(?:[,\s]\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?)';

  static const _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  TicketDraft parse(String rawText) {
    final draft = TicketDraft();
    final lines = rawText.split(RegExp(r'\r?\n')).map((l) => _fixDigits(l.trim())).where((l) => l.isNotEmpty).toList();
    if (lines.isEmpty) return draft;
    final text = lines.join('\n');

    _parseTicketNumbers(lines, draft);
    _parseDate(lines, draft);
    _parseWeights(lines, draft);
    _parseVolume(lines, text, draft);
    _parseMoney(lines, draft);
    _parseTruck(lines, draft);
    _parseProduct(lines, text, draft);
    _parseMill(lines, draft);

    if (draft.unit == null && draft.netLbs != null) {
      draft.unit = VolumeUnit.ton;
    }
    return draft;
  }

  // OCR often reads 0 as O and 1 as l inside numbers.
  static String _fixDigits(String line) {
    return line.replaceAllMapped(RegExp(r'[0-9OolI,.]{3,}'), (m) {
      final token = m[0]!;
      final digits = token.replaceAll(RegExp(r'[^0-9]'), '').length;
      if (digits == 0 || digits / token.length < 0.5) return token;
      return token.replaceAll(RegExp('[Oo]'), '0').replaceAll(RegExp('[lI]'), '1');
    });
  }

  static double? _toNumber(String? s) {
    if (s == null) return null;
    final cleaned = s.replaceAll(RegExp(r'[,\s]'), '');
    return double.tryParse(cleaned);
  }

  /// Finds [label] on a line and returns the first number after it, or the
  /// first number on the next line when the label stands alone.
  static String? _valueAfter(List<String> lines, RegExp label, {RegExp? exclude, String pattern = ''}) {
    final valuePattern = pattern.isEmpty ? _num : pattern;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (exclude != null && exclude.hasMatch(line)) continue;
      final m = label.firstMatch(line);
      if (m == null) continue;
      final rest = line.substring(m.end);
      final v = RegExp('^[^0-9\$]{0,14}?\\\$?\\s*$valuePattern', caseSensitive: false).firstMatch(rest);
      if (v != null) return v[1];
      if (rest.trim().isEmpty && i + 1 < lines.length) {
        final next = RegExp('^\\\$?\\s*$valuePattern', caseSensitive: false).firstMatch(lines[i + 1]);
        if (next != null) return next[1];
      }
    }
    return null;
  }

  static final _loadLabel = RegExp(
    r'\b(load|trip|haul|wood|landing|truck)\s*(ticket|tkt|tix|slip)\b\.?\s*(no\.?|number|num|#)?\s*[:#]?\s*',
    caseSensitive: false,
  );

  static final _millLabel = RegExp(
    r'\b(mill\s*|scale\s*|weigh\s*)?(ticket|tkt|tix)\b\.?\s*(no\.?|number|num|#)?\s*[:#]?\s*',
    caseSensitive: false,
  );

  static final _ticketValue = RegExp(r'^([A-Z]{0,3}-?\d[\d-]{1,})', caseSensitive: false);

  void _parseTicketNumbers(List<String> lines, TicketDraft d) {
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      final load = _loadLabel.firstMatch(line);
      if (load != null && d.loadTicketNo == null) {
        var value = _ticketValue.firstMatch(line.substring(load.end))?[1];
        if (value == null && line.substring(load.end).trim().isEmpty && i + 1 < lines.length) {
          value = _ticketValue.firstMatch(lines[i + 1])?[1];
        }
        if (value != null) {
          d.loadTicketNo = value.toUpperCase();
          d.found.add('loadTicketNo');
        }
        line = line.replaceRange(load.start, line.length, '');
      }
      if (d.millTicketNo != null) continue;
      final mill = _millLabel.firstMatch(line);
      if (mill != null) {
        var value = _ticketValue.firstMatch(line.substring(mill.end))?[1];
        if (value == null &&
            line.substring(mill.end).trim().isEmpty &&
            i + 1 < lines.length &&
            !_loadLabel.hasMatch(lines[i + 1])) {
          value = _ticketValue.firstMatch(lines[i + 1])?[1];
        }
        // "SCALE TICKET  No. 20931"
        value ??= RegExp(
          r'\bno\.?\s*[:#]?\s*(\d{3,})',
          caseSensitive: false,
        ).firstMatch(line.substring(mill.start))?[1];
        if (value != null) {
          d.millTicketNo = value.toUpperCase();
          d.found.add('millTicketNo');
        }
      }
    }
  }

  void _parseDate(List<String> lines, TicketDraft d) {
    DateTime? fromLine(String line) {
      final us = RegExp(r'\b(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})\b').firstMatch(line);
      if (us != null) {
        final m = int.parse(us[1]!);
        final day = int.parse(us[2]!);
        var y = int.parse(us[3]!);
        if (y < 100) y += 2000;
        if (m >= 1 && m <= 12 && day >= 1 && day <= 31 && y >= 1990 && y <= 2100) {
          return DateTime(y, m, day);
        }
      }
      final iso = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b').firstMatch(line);
      if (iso != null) {
        final y = int.parse(iso[1]!);
        final m = int.parse(iso[2]!);
        final day = int.parse(iso[3]!);
        if (m >= 1 && m <= 12 && day >= 1 && day <= 31) return DateTime(y, m, day);
      }
      final named = RegExp(
        r'\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})\b',
        caseSensitive: false,
      ).firstMatch(line);
      if (named != null) {
        final m = _months[named[1]!.toLowerCase()]!;
        return DateTime(int.parse(named[3]!), m, int.parse(named[2]!));
      }
      final dayFirst = RegExp(
        r'\b(\d{1,2})[\s\-]+(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-,]+(\d{2,4})\b',
        caseSensitive: false,
      ).firstMatch(line);
      if (dayFirst != null) {
        var y = int.parse(dayFirst[3]!);
        if (y < 100) y += 2000;
        return DateTime(y, _months[dayFirst[2]!.toLowerCase()]!, int.parse(dayFirst[1]!));
      }
      return null;
    }

    // Prefer a line that says "date".
    final ordered = [...lines.where((l) => RegExp(r'date', caseSensitive: false).hasMatch(l)), ...lines];
    for (final line in ordered) {
      final date = fromLine(line);
      if (date != null) {
        d.date = date;
        d.found.add('date');
        return;
      }
    }
  }

  void _parseWeights(List<String> lines, TicketDraft d) {
    final tonsWord = RegExp(r'\b(tons?|tn)\b', caseSensitive: false);
    final gross = _toNumber(
      _valueAfter(lines, RegExp(r'\bgross\b(\s*(wt|weight))?\.?', caseSensitive: false), exclude: tonsWord),
    );
    final tare = _toNumber(
      _valueAfter(lines, RegExp(r'\b(tare|empty)\b(\s*(wt|weight))?\.?', caseSensitive: false), exclude: tonsWord),
    );
    final net = _toNumber(
      _valueAfter(
        lines,
        RegExp(r'\bnet\b(\s*(wt|weight|lbs?))?\.?', caseSensitive: false),
        exclude: RegExp(r'\b(tons?|tn|pay|amount|bf|mbf|board|doyle|scribner|cords?)\b', caseSensitive: false),
      ),
    );
    // Weights in pounds are in the thousands; smaller numbers are tons.
    if (gross != null && gross >= 1000) {
      d.grossLbs = gross;
      d.found.add('grossLbs');
    }
    if (tare != null && tare >= 1000) {
      d.tareLbs = tare;
      d.found.add('tareLbs');
    }
    if (net != null && net >= 1000) {
      d.netLbs = net;
      d.found.add('netLbs');
    } else if (d.grossLbs != null && d.tareLbs != null) {
      d.netLbs = d.grossLbs! - d.tareLbs!;
    }
  }

  void _parseVolume(List<String> lines, String text, TicketDraft d) {
    // Tons: "Net Tons 25.13", "Tons: 25.13", "25.13 tons".
    final tonsLabel = _toNumber(
      _valueAfter(
        lines,
        RegExp(r'\b(net\s*)?(tons?|tn)\b\.?', caseSensitive: false),
        exclude: RegExp(r'\$\s*\d|/\s*tons?|per\s+ton|rate|price', caseSensitive: false),
      ),
    );
    final tonsAfter = RegExp('$_num\\s*(tons?|tn)\\b', caseSensitive: false)
        .allMatches(text)
        .where((m) {
          final before = text.substring(0, m.start);
          return !before.endsWith('\$') && !before.endsWith('/');
        })
        .map((m) => _toNumber(m[1]))
        .whereType<double>()
        .toList();
    final tons = tonsLabel ?? (tonsAfter.isEmpty ? null : tonsAfter.first);
    if (tons != null && tons > 0 && tons < 200) {
      d.volume = tons;
      d.unit = VolumeUnit.ton;
      d.found.add('volume');
      return;
    }

    // Board feet.
    final lower = text.toLowerCase();
    VolumeUnit rule = defaultRule;
    if (lower.contains('doyle')) {
      rule = VolumeUnit.mbfDoyle;
    } else if (lower.contains('scrib')) {
      rule = VolumeUnit.mbfScribner;
    } else if (RegExp(r"\bint(l|'l|ernational)?\b").hasMatch(lower)) {
      rule = VolumeUnit.mbfInternational;
    }
    final mbf = RegExp('$_num\\s*mbf\\b', caseSensitive: false).firstMatch(text);
    if (mbf != null) {
      d.volume = _toNumber(mbf[1]);
      d.unit = rule;
      d.found.add('volume');
      return;
    }
    final bf =
        RegExp('$_num\\s*(bf|bd\\.?\\s*ft\\.?|board\\s*feet|fbm)\\b', caseSensitive: false).firstMatch(text) ??
        RegExp(
          '(?:scale|volume|net\\s*scale|doyle|scribner)\\b[^0-9\\n]{0,12}$_num',
          caseSensitive: false,
        ).firstMatch(text);
    if (bf != null) {
      final value = _toNumber(bf[1]);
      if (value != null && value > 0) {
        d.volume = value >= 100 ? value / 1000 : value;
        d.unit = rule;
        d.found.add('volume');
        return;
      }
    }

    // Cords.
    final cords =
        RegExp('$_num\\s*(cords?|cds?)\\b', caseSensitive: false).firstMatch(text) ??
        RegExp('\\bcords?\\b[^0-9\\n]{0,6}$_num', caseSensitive: false).firstMatch(text);
    if (cords != null) {
      final value = _toNumber(cords[1]);
      if (value != null && value > 0 && value < 100) {
        d.volume = value;
        d.unit = VolumeUnit.cord;
        d.found.add('volume');
      }
    }
  }

  void _parseMoney(List<String> lines, TicketDraft d) {
    for (final line in lines) {
      if (d.rate != null) break;
      final m = RegExp(
        '(?:\\b(?:stumpage\\s*rate|unit\\s*price|rate|price)\\b|@)\\s*[:]?\\s*\\\$?\\s*$_num\\s*(/|per)?\\s*(tons?|tn|mbf|cords?|cd|t)?',
        caseSensitive: false,
      ).firstMatch(line);
      if (m != null) {
        final value = _toNumber(m[1]);
        if (value != null && value > 0) {
          d.rate = value;
          d.found.add('rate');
        }
      } else {
        final per = RegExp(
          '\\\$\\s*$_num\\s*(/|per)\\s*(tons?|tn|mbf|cords?|cd)\\b',
          caseSensitive: false,
        ).firstMatch(line);
        if (per != null) {
          d.rate = _toNumber(per[1]);
          d.found.add('rate');
        }
      }
    }

    final amount = _valueAfter(
      lines,
      RegExp(
        r'\b(amount|total|stumpage|payment|pay|due|net\s*pay|extension|value)\b(\s*(due|paid|amount|\$))?\.?',
        caseSensitive: false,
      ),
      exclude: RegExp(r'rate|price|/\s*(tons?|mbf|cords?)|per\s+(ton|mbf|cord)', caseSensitive: false),
    );
    final value = _toNumber(amount);
    if (value != null && value > 0) {
      d.amount = value;
      d.found.add('amount');
    }
  }

  void _parseTruck(List<String> lines, TicketDraft d) {
    for (final line in lines) {
      final m = RegExp(
        r'\b(truck|trk|tractor|vehicle)\b\.?\s*(no\.?|number|#|id)?\s*[:#]?\s*([A-Z0-9][A-Z0-9-]*)',
        caseSensitive: false,
      ).firstMatch(line);
      if (m != null && !_loadLabel.hasMatch(line)) {
        final value = m[3]!;
        if (RegExp(r'^(ticket|tkt|weight|wt)$', caseSensitive: false).hasMatch(value)) continue;
        d.truck = value.toUpperCase();
        d.found.add('truck');
        return;
      }
    }
  }

  void _parseProduct(List<String> lines, String text, TicketDraft d) {
    String? labelled;
    for (var i = 0; i < lines.length; i++) {
      final m = RegExp(
        r'\b(product|species|commodity|material|item|description|grade)\b\.?\s*[:#]?\s*(.*)$',
        caseSensitive: false,
      ).firstMatch(lines[i]);
      if (m != null) {
        labelled = m[2]!.trim().isEmpty && i + 1 < lines.length ? lines[i + 1] : m[2];
        break;
      }
    }
    final species = (labelled == null ? null : SpeciesCatalog.match(labelled)) ?? SpeciesCatalog.match(text);
    final cls = (labelled == null ? null : ProductClass.match(labelled)) ?? _productClassFromText(text);
    if (species != null) {
      d.species = species;
      d.found.add('species');
    }
    if (cls != null) {
      d.productClass = cls;
      d.found.add('productClass');
    }
  }

  ProductClass? _productClassFromText(String text) {
    final t = text.toLowerCase();
    if (RegExp(r'chip[\s\-]*(n|and|&)?[\s\-]*saw|\bcns\b').hasMatch(t)) {
      return ProductClass.chipNSaw;
    }
    if (t.contains('pulp')) return ProductClass.pulpwood;
    if (t.contains('veneer')) return ProductClass.veneer;
    if (RegExp(r'sawtimber|saw\s*logs?|sawlogs?|log scale').hasMatch(t)) {
      return ProductClass.sawtimber;
    }
    return null;
  }

  void _parseMill(List<String> lines, TicketDraft d) {
    final company = RegExp(
      r'\b(mill|mills|lumber|wood\s*yard|woodyard|hardwoods?|sawmill|timber|forest\s*products|paper|pulp\s*&|packaging|inc\.?|llc|co\.|company|corp\.?|wood\s*products|land\s*&)\b',
      caseSensitive: false,
    );
    final label = RegExp(r'^(mill|destination|location|facility|consumer)\s*[:#]\s*(.+)$', caseSensitive: false);
    for (final line in lines) {
      final m = label.firstMatch(line);
      if (m != null) {
        d.mill = m[2]!.trim();
        d.found.add('mill');
        return;
      }
    }
    for (final line in lines.take(4)) {
      final letters = line.replaceAll(RegExp(r'[^A-Za-z]'), '').length;
      if (letters < 4) continue;
      if (RegExp(r'ticket|settlement|statement|scale|date|receipt', caseSensitive: false).hasMatch(line) &&
          !company.hasMatch(line)) {
        continue;
      }
      if (company.hasMatch(line) || line == lines.first) {
        d.mill = _titleCase(line.replaceAll(RegExp(r'\s{2,}'), ' '));
        d.found.add('mill');
        return;
      }
    }
  }

  static String _titleCase(String s) {
    if (s.toUpperCase() != s) return s;
    return s
        .toLowerCase()
        .split(' ')
        .map((w) {
          if (w.isEmpty) return w;
          if (const {'llc', 'inc', 'inc.'}.contains(w)) {
            return w == 'llc' ? 'LLC' : 'Inc.';
          }
          return w[0].toUpperCase() + w.substring(1);
        })
        .join(' ');
  }
}
