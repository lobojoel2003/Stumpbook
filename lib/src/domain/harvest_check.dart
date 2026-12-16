import 'dart:math' as math;

import 'catalog.dart';
import 'cruise.dart';
import 'models.dart';
import 'volume.dart';

enum FlagSeverity {
  problem('Problem'),
  warning('Check'),
  info('Note');

  const FlagSeverity(this.label);
  final String label;
}

enum FlagKind {
  missingTicket,
  noTicketNumber,
  duplicateTicket,
  possibleDuplicate,
  priceMismatch,
  amountMismatch,
  weightMath,
  unknownProduct,
  unitDiffers,
  outsideContract,
  overCruise,
  notCruised,
  paymentBehind,
  futureDate,
}

/// Something about the loads that the owner should look at.
class TicketFlag {
  const TicketFlag({
    required this.key,
    required this.kind,
    required this.severity,
    required this.title,
    required this.detail,
    this.ticketIds = const [],
  });

  /// Stable identifier, so the owner can mark a flag as explained.
  final String key;
  final FlagKind kind;
  final FlagSeverity severity;
  final String title;
  final String detail;
  final List<String> ticketIds;
}

/// Running totals for one product.
class ProductTally {
  const ProductTally({
    required this.product,
    required this.unit,
    required this.loads,
    required this.harvested,
    this.cruise,
    this.cruiseConverted = false,
    this.contractPrice,
    required this.value,
  });

  final Product product;
  final VolumeUnit unit;
  final int loads;
  final double harvested;

  /// Cruise volume in [unit].
  final double? cruise;
  final bool cruiseConverted;
  final double? contractPrice;

  /// Stumpage earned by these loads at the contract price (or as paid,
  /// when the product is not in the contract).
  final double value;

  double? get fractionOfCruise => cruise == null || cruise! <= 0 ? null : harvested / cruise!;
}

/// Money owed against money received.
class PaymentSummary {
  const PaymentSummary({
    required this.saleType,
    required this.earned,
    required this.dueNow,
    required this.received,
    required this.reportedOnTickets,
  });

  final SaleType saleType;

  /// For pay-as-cut, stumpage earned by every load at contract prices. For a
  /// lump sum, the lump sum.
  final double earned;

  /// Part of [earned] that is past the contract's payment terms.
  final double dueNow;

  /// Payments recorded by the owner.
  final double received;

  /// Sum of the amounts printed on tickets or settlement statements.
  final double reportedOnTickets;

  double get balance => earned - received;
  double get overdue => math.max(0, dueNow - received);
}

/// Everything the harvest screen shows.
class HarvestReport {
  const HarvestReport({
    required this.tally,
    required this.flags,
    required this.acknowledged,
    required this.payments,
    required this.loads,
    this.firstLoad,
    this.lastLoad,
    this.flagsByTicket = const {},
  });

  final List<ProductTally> tally;
  final List<TicketFlag> flags;
  final List<TicketFlag> acknowledged;
  final PaymentSummary payments;
  final int loads;
  final DateTime? firstLoad;
  final DateTime? lastLoad;

  /// Open flags for each ticket id.
  final Map<String, List<TicketFlag>> flagsByTicket;

  int get problemCount => flags.where((f) => f.severity == FlagSeverity.problem).length;
}

/// Checks scale tickets against the contract, the cruise and the payments.
class HarvestChecker {
  HarvestChecker._();

  /// Gaps up to this size are reported as missing tickets; bigger jumps are
  /// usually a new ticket book.
  static const int maxGap = 50;

  /// How far over the cruise a product can run before it is flagged.
  static const double overCruiseTolerance = 0.15;

  static String money(double v) {
    final neg = v < 0;
    final s = v.abs().toStringAsFixed(2);
    final parts = s.split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return '${neg ? '-' : ''}\$$whole.${parts[1]}';
  }

  static String _num(double v, [int digits = 2]) {
    var s = v.toStringAsFixed(digits);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
    final parts = s.split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return parts.length > 1 ? '$whole.${parts[1]}' : whole;
  }

  static String _date(DateTime d) => '${d.month}/${d.day}/${d.year}';

  /// Splits "A-1043" into ("A-", 1043).
  static (String, int)? splitTicketNumber(String raw) {
    final t = raw.trim().toUpperCase();
    final m = RegExp(r'^(.*?)(\d+)$').firstMatch(t);
    if (m == null) return null;
    final n = int.tryParse(m[2]!);
    if (n == null) return null;
    return (m[1]!, n);
  }

  static String _range(String prefix, int from, int to) => from == to ? '#$prefix$from' : '#$prefix$from–$prefix$to';

  static HarvestReport check({
    required List<ScaleTicket> tickets,
    required Contract? contract,
    required CruiseSummary cruise,
    required List<Payment> payments,
    List<FlagAck> acks = const [],
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final flags = <TicketFlag>[];
    final perUnit = contract != null && contract.saleType == SaleType.perUnit;

    void add(TicketFlag f) => flags.add(f);

    // --- Ticket numbers ------------------------------------------------
    final byPrefix = <String, Map<int, List<ScaleTicket>>>{};
    for (final t in tickets) {
      final split = splitTicketNumber(t.loadTicketNo);
      if (t.loadTicketNo.trim().isEmpty) {
        add(
          TicketFlag(
            key: 'nonum:${t.id}',
            kind: FlagKind.noTicketNumber,
            severity: FlagSeverity.warning,
            title: 'Load ticket number missing',
            detail:
                'The load on ${_date(t.date)}${t.millTicketNo.isNotEmpty ? ' (mill ticket #${t.millTicketNo})' : ''} has no load-ticket number, so it cannot be matched to your ticket book.',
            ticketIds: [t.id],
          ),
        );
        continue;
      }
      if (split == null) continue;
      byPrefix.putIfAbsent(split.$1, () => {}).putIfAbsent(split.$2, () => []).add(t);
    }

    final bookFrom = splitTicketNumber(contract?.ticketBookFrom ?? '');
    final bookTo = splitTicketNumber(contract?.ticketBookTo ?? '');

    for (final entry in byPrefix.entries) {
      final prefix = entry.key;
      final numbers = entry.value.keys.toList()..sort();

      // Duplicates.
      for (final n in numbers) {
        final list = entry.value[n]!;
        if (list.length > 1) {
          add(
            TicketFlag(
              key: 'dup-load:$prefix$n',
              kind: FlagKind.duplicateTicket,
              severity: FlagSeverity.problem,
              title: 'Load ticket #$prefix$n used ${list.length} times',
              detail: 'Each load ticket should travel with one truck. Check whether one entry is a duplicate or a different load was written on the same ticket.',
              ticketIds: [for (final t in list) t.id],
            ),
          );
        }
      }

      // Missing from the start of the book.
      if (bookFrom != null && bookFrom.$1 == prefix && numbers.first > bookFrom.$2) {
        final from = bookFrom.$2;
        final to = numbers.first - 1;
        if (to - from + 1 <= maxGap) {
          add(
            _missing(
              prefix,
              from,
              to,
              'Your ticket book starts at #$prefix$from, but the first load in Stumpbook is #$prefix${numbers.first}.',
            ),
          );
        }
      }

      // Gaps between used numbers.
      for (var i = 1; i < numbers.length; i++) {
        final a = numbers[i - 1];
        final b = numbers[i];
        final gap = b - a - 1;
        if (gap <= 0) continue;
        if (gap <= maxGap) {
          add(
            _missing(
              prefix,
              a + 1,
              b - 1,
              'Tickets #$prefix$a and #$prefix$b are recorded, but ${gap == 1 ? 'the one between them is' : 'the $gap between them are'} not.',
            ),
          );
        } else {
          add(
            TicketFlag(
              key: 'jump:$prefix$a-$b',
              kind: FlagKind.missingTicket,
              severity: FlagSeverity.info,
              title: 'Ticket numbers jump from #$prefix$a to #$prefix$b',
              detail:
                  'A jump of $gap numbers usually means a new ticket book. If not, ask the buyer about the loads in between.',
              ticketIds: [...entry.value[a]!.map((t) => t.id), ...entry.value[b]!.map((t) => t.id)],
            ),
          );
        }
      }

      // Numbers outside the book.
      if (bookTo != null && bookTo.$1 == prefix && numbers.last > bookTo.$2) {
        final outside = numbers.where((n) => n > bookTo.$2).toList();
        add(
          TicketFlag(
            key: 'outside-book:$prefix${outside.first}',
            kind: FlagKind.missingTicket,
            severity: FlagSeverity.warning,
            title: 'Ticket ${_range(prefix, outside.first, outside.last)} is past the end of your book',
            detail: 'Your ticket book ends at #$prefix${bookTo.$2}. Make sure these loads came from your sale.',
            ticketIds: [for (final n in outside) ...entry.value[n]!.map((t) => t.id)],
          ),
        );
      }
    }

    // Mill ticket duplicates.
    final millNumbers = <String, List<ScaleTicket>>{};
    for (final t in tickets) {
      if (t.millTicketNo.trim().isEmpty) continue;
      final key = '${t.mill.trim().toLowerCase()}|${t.millTicketNo.trim().toUpperCase()}';
      millNumbers.putIfAbsent(key, () => []).add(t);
    }
    for (final e in millNumbers.entries) {
      if (e.value.length < 2) continue;
      final t = e.value.first;
      add(
        TicketFlag(
          key: 'dup-mill:${e.key}',
          kind: FlagKind.duplicateTicket,
          severity: FlagSeverity.problem,
          title: 'Mill ticket #${t.millTicketNo} entered ${e.value.length} times',
          detail:
              'The same mill scale ticket${t.mill.isNotEmpty ? ' from ${t.mill}' : ''} appears more than once, so the load may be counted twice.',
          ticketIds: [for (final x in e.value) x.id],
        ),
      );
    }

    // Same day, same truck, same net — probably entered twice.
    final fingerprints = <String, List<ScaleTicket>>{};
    for (final t in tickets) {
      final v = t.effectiveNetLbs ?? t.effectiveVolume;
      if (v == null) continue;
      final key =
          '${t.date.toIso8601String().substring(0, 10)}|${t.truck.trim().toUpperCase()}|${v.toStringAsFixed(2)}';
      fingerprints.putIfAbsent(key, () => []).add(t);
    }
    for (final e in fingerprints.entries) {
      if (e.value.length < 2) continue;
      final numbers = e.value.map((t) => t.loadTicketNo.trim().toUpperCase()).toSet();
      final millNos = e.value.map((t) => t.millTicketNo.trim().toUpperCase()).toSet();
      if (numbers.length == 1 || millNos.length == 1) continue; // already flagged
      add(
        TicketFlag(
          key: 'same:${e.key}',
          kind: FlagKind.possibleDuplicate,
          severity: FlagSeverity.warning,
          title: 'Two loads look identical',
          detail:
              'Loads on ${_date(e.value.first.date)} have the same truck and the same net scale. Check that they are different loads.',
          ticketIds: [for (final x in e.value) x.id],
        ),
      );
    }

    // --- Each ticket against the contract ------------------------------
    for (final t in tickets) {
      if (t.date.isAfter(day)) {
        add(
          TicketFlag(
            key: 'future:${t.id}',
            kind: FlagKind.futureDate,
            severity: FlagSeverity.warning,
            title: 'Ticket ${t.displayNumber} is dated in the future',
            detail: 'The date reads ${_date(t.date)}. Check the date on the photo.',
            ticketIds: [t.id],
          ),
        );
      }

      // Weight arithmetic.
      if (t.grossLbs != null && t.tareLbs != null && t.netLbs != null) {
        final diff = (t.grossLbs! - t.tareLbs!) - t.netLbs!;
        if (diff.abs() > 20) {
          add(
            TicketFlag(
              key: 'weight:${t.id}',
              kind: FlagKind.weightMath,
              severity: FlagSeverity.problem,
              title: 'Ticket ${t.displayNumber}: gross − tare ≠ net',
              detail:
                  '${_num(t.grossLbs!, 0)} − ${_num(t.tareLbs!, 0)} = ${_num(t.grossLbs! - t.tareLbs!, 0)} lb, but the ticket shows a net of ${_num(t.netLbs!, 0)} lb.',
              ticketIds: [t.id],
            ),
          );
        }
      }
      final net = t.effectiveNetLbs;
      if (t.unit == VolumeUnit.ton && t.volume != null && net != null) {
        final tons = net / 2000;
        if ((tons - t.volume!).abs() > 0.02) {
          add(
            TicketFlag(
              key: 'tons:${t.id}',
              kind: FlagKind.weightMath,
              severity: FlagSeverity.problem,
              title: 'Ticket ${t.displayNumber}: tons do not match the net weight',
              detail: '${_num(net, 0)} lb is ${_num(tons)} tons, but the ticket shows ${_num(t.volume!)} tons.',
              ticketIds: [t.id],
            ),
          );
        }
      }

      if (contract == null) continue;

      // Contract dates.
      if (contract.startsOn != null && t.date.isBefore(contract.startsOn!)) {
        add(
          TicketFlag(
            key: 'date:${t.id}',
            kind: FlagKind.outsideContract,
            severity: FlagSeverity.warning,
            title: 'Ticket ${t.displayNumber} is before the contract starts',
            detail: 'Loaded ${_date(t.date)}; the contract starts ${_date(contract.startsOn!)}.',
            ticketIds: [t.id],
          ),
        );
      } else if (contract.endsOn != null && t.date.isAfter(contract.endsOn!)) {
        add(
          TicketFlag(
            key: 'date:${t.id}',
            kind: FlagKind.outsideContract,
            severity: FlagSeverity.warning,
            title: 'Ticket ${t.displayNumber} is after the contract ends',
            detail:
                'Loaded ${_date(t.date)}; the contract ended ${_date(contract.endsOn!)}. Check whether an extension was agreed and paid for.',
            ticketIds: [t.id],
          ),
        );
      }

      final cp = contract.productFor(t.product);
      if (contract.products.isNotEmpty && cp == null) {
        add(
          TicketFlag(
            key: 'product:${t.id}',
            kind: FlagKind.unknownProduct,
            severity: FlagSeverity.warning,
            title: 'Ticket ${t.displayNumber}: ${t.product.label} is not in the contract',
            detail:
                'The contract lists ${contract.products.map((p) => p.product.label).join(', ')}. Ask the buyer which contract price applies.',
            ticketIds: [t.id],
          ),
        );
        continue;
      }
      if (cp == null || !perUnit) continue;

      if (cp.unit != t.unit) {
        add(
          TicketFlag(
            key: 'unit:${t.id}',
            kind: FlagKind.unitDiffers,
            severity: FlagSeverity.info,
            title: 'Ticket ${t.displayNumber} is in ${t.unit.label}, the contract in ${cp.unit.label}',
            detail: 'Stumpbook converted the volume with a rule-of-thumb factor. Ask the buyer how this load was paid.',
            ticketIds: [t.id],
          ),
        );
        continue;
      }

      final unitLabel = cp.unit.short;
      if (t.rate != null && (t.rate! - cp.price).abs() > 0.005) {
        add(
          TicketFlag(
            key: 'price:${t.id}',
            kind: FlagKind.priceMismatch,
            severity: FlagSeverity.problem,
            title:
                'Ticket ${t.displayNumber}: price ${money(t.rate!)}/$unitLabel, contract ${money(cp.price)}/$unitLabel',
            detail:
                'The ${t.product.label.toLowerCase()} price on this load does not match the contract.${t.effectiveVolume != null ? ' At the contract price this load is worth ${money(t.effectiveVolume! * cp.price)}.' : ''}',
            ticketIds: [t.id],
          ),
        );
        continue;
      }

      final vol = t.effectiveVolume;
      if (t.amount != null && vol != null) {
        final expected = vol * cp.price;
        final tolerance = math.max(1.0, expected * 0.005);
        if ((t.amount! - expected).abs() > tolerance) {
          add(
            TicketFlag(
              key: 'paid:${t.id}',
              kind: FlagKind.amountMismatch,
              severity: FlagSeverity.problem,
              title: 'Ticket ${t.displayNumber}: paid ${money(t.amount!)}, contract gives ${money(expected)}',
              detail:
                  '${_num(vol, 3)} ${cp.unit.label} × ${money(cp.price)}/$unitLabel = ${money(expected)}. The difference is ${money(t.amount! - expected)}.',
              ticketIds: [t.id],
            ),
          );
        }
      }
    }

    // --- Tally by product --------------------------------------------
    final products = <Product>{for (final t in tickets) t.product};
    final tally = <ProductTally>[];
    var earned = 0.0;
    var dueNow = 0.0;
    var reported = 0.0;
    for (final t in tickets) {
      reported += t.amount ?? 0;
    }
    for (final p in products) {
      final loads = tickets.where((t) => t.product == p).toList();
      final cp = contract?.productFor(p);
      final unit = cp?.unit ?? loads.first.unit;
      var harvested = 0.0;
      var value = 0.0;
      for (final t in loads) {
        final v = t.effectiveVolume;
        if (v == null) continue;
        final inUnit = Conversions.convert(v, t.unit, unit, p.species);
        harvested += inUnit;
        final loadValue = (perUnit && cp != null) ? inUnit * cp.price : (t.effectiveAmount ?? 0);
        value += loadValue;
        if (perUnit) {
          final due = t.date.add(Duration(days: contract.paymentTermsDays));
          if (!due.isAfter(day)) dueNow += loadValue;
        }
      }
      if (perUnit) earned += value;
      final cv = cruise.forProduct(p);
      tally.add(
        ProductTally(
          product: p,
          unit: unit,
          loads: loads.length,
          harvested: harvested,
          cruise: cv?.volumeIn(unit),
          cruiseConverted: cv != null && cv.unit != unit,
          contractPrice: cp?.price,
          value: value,
        ),
      );
    }
    // Products in the cruise with no loads yet.
    for (final cv in cruise.products) {
      if (products.contains(cv.product)) continue;
      final cp = contract?.productFor(cv.product);
      final unit = cp?.unit ?? cv.unit;
      tally.add(
        ProductTally(
          product: cv.product,
          unit: unit,
          loads: 0,
          harvested: 0,
          cruise: cv.volumeIn(unit),
          cruiseConverted: cv.unit != unit,
          contractPrice: cp?.price,
          value: 0,
        ),
      );
    }
    tally.sort((a, b) {
      final byLoads = b.loads.compareTo(a.loads);
      return byLoads != 0 ? byLoads : a.product.label.compareTo(b.product.label);
    });

    for (final pt in tally) {
      if (pt.loads == 0) continue;
      if (pt.cruise == null) {
        if (!cruise.isEmpty) {
          add(
            TicketFlag(
              key: 'notcruised:${pt.product.key}',
              kind: FlagKind.notCruised,
              severity: FlagSeverity.info,
              title: '${pt.product.label} was not in the cruise',
              detail:
                  '${pt.loads} load${pt.loads == 1 ? '' : 's'} of a product the cruise did not estimate. Check that these trees were part of the sale.',
              ticketIds: [
                for (final t in tickets)
                  if (t.product == pt.product) t.id,
              ],
            ),
          );
        }
        continue;
      }
      final f = pt.fractionOfCruise;
      if (f != null && f > 1 + overCruiseTolerance) {
        add(
          TicketFlag(
            key: 'over:${pt.product.key}:${(f * 10).floor()}',
            kind: FlagKind.overCruise,
            severity: FlagSeverity.warning,
            title: '${pt.product.label} is ${((f - 1) * 100).round()}% over the cruise',
            detail:
                '${_num(pt.harvested)} ${pt.unit.label} cut against ${_num(pt.cruise!)} estimated. The cruise may have been low, or trees may be coming from outside the sale area.',
          ),
        );
      }
    }

    // --- Payments ------------------------------------------------------
    final received = payments.fold<double>(0, (a, p) => a + p.amount);
    final saleType = contract?.saleType ?? SaleType.perUnit;
    if (contract != null && saleType == SaleType.lumpSum) {
      earned = contract.lumpSumAmount;
      final started = tickets.isNotEmpty || (contract.startsOn != null && !contract.startsOn!.isAfter(day));
      dueNow = started ? earned : 0;
    } else if (contract == null) {
      earned = reported;
      dueNow = 0;
    }
    final summary = PaymentSummary(
      saleType: saleType,
      earned: earned,
      dueNow: dueNow,
      received: received,
      reportedOnTickets: reported,
    );
    if (contract != null && summary.overdue > 1) {
      add(
        TicketFlag(
          key: 'behind:${summary.dueNow.round()}',
          kind: FlagKind.paymentBehind,
          severity: FlagSeverity.problem,
          title: 'Payments are ${money(summary.overdue)} behind',
          detail: saleType == SaleType.lumpSum
              ? 'The lump sum of ${money(contract.lumpSumAmount)} should be paid before cutting starts; ${money(received)} has been recorded.'
              : 'Loads scaled more than ${contract.paymentTermsDays} days ago are worth ${money(summary.dueNow)} at contract prices; ${money(received)} has been received.',
        ),
      );
    }

    // --- Sort and split by acknowledgement ----------------------------
    flags.sort((a, b) {
      final s = a.severity.index.compareTo(b.severity.index);
      return s != 0 ? s : a.title.compareTo(b.title);
    });
    final ackKeys = {for (final a in acks) a.flagKey};
    final open = flags.where((f) => !ackKeys.contains(f.key)).toList();
    final acked = flags.where((f) => ackKeys.contains(f.key)).toList();
    final byTicket = <String, List<TicketFlag>>{};
    for (final f in open) {
      for (final id in f.ticketIds) {
        byTicket.putIfAbsent(id, () => []).add(f);
      }
    }

    final dates = tickets.map((t) => t.date).toList()..sort();
    return HarvestReport(
      tally: tally,
      flags: open,
      acknowledged: acked,
      payments: summary,
      loads: tickets.length,
      firstLoad: dates.isEmpty ? null : dates.first,
      lastLoad: dates.isEmpty ? null : dates.last,
      flagsByTicket: byTicket,
    );
  }

  static TicketFlag _missing(String prefix, int from, int to, String why) {
    final count = to - from + 1;
    return TicketFlag(
      key: 'gap:$prefix$from-$to',
      kind: FlagKind.missingTicket,
      severity: FlagSeverity.problem,
      title: count == 1
          ? 'Load ticket ${_range(prefix, from, to)} is missing'
          : '$count load tickets missing: ${_range(prefix, from, to)}',
      detail:
          '$why Ask the buyer for the mill ticket${count == 1 ? '' : 's'}, or note why ${count == 1 ? 'it was' : 'they were'} voided.',
    );
  }
}
