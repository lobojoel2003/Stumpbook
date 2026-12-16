import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/repository.dart';
import '../../domain/catalog.dart';
import '../../domain/harvest_check.dart';
import '../../domain/models.dart';
import '../../domain/stumpage.dart';
import 'pdf_theme.dart';

/// The PDFs Stumpbook makes.
class Reports {
  Reports(this.fonts);

  final PdfFonts fonts;

  pw.Document _doc(String title, String author) =>
      pw.Document(theme: fonts.theme, title: title, author: author, creator: 'Stumpbook', subject: title);

  pw.PageTheme _page() =>
      const pw.PageTheme(pageFormat: PdfPageFormat.letter, margin: pw.EdgeInsets.fromLTRB(54, 48, 54, 40));

  static String _vol(double v, VolumeUnit unit) {
    final digits = unit.isBoardFeet ? 1 : 0;
    final n = digits == 1 ? PdfStyle.number1.format(v) : PdfStyle.number.format(v.round());
    return '$n ${unit.label}';
  }

  /// Notice of sale, terms, volume estimate, map and bid form.
  Future<Uint8List> bidPackage(SaleBundle b) async {
    final sale = b.sale;
    final bid = sale.bid;
    final f = fonts;
    final doc = _doc('Notice of timber sale — ${sale.name}', sale.ownerName);
    final state = usStates[sale.stateCode] ?? sale.stateCode;

    final requirements = <String>[
      'Comply with ${state.isEmpty ? 'state' : '$state\'s'} forestry best management practices (BMPs), including streamside management zones.',
      'Cut only designated timber inside the marked sale boundary.',
      'Carry general liability and workers\' compensation insurance and provide certificates before work starts.',
      'Hold the seller harmless for injuries and damage arising from the harvest.',
      if (bid.bondAmount > 0)
        'Post a performance bond of ${PdfStyle.money0.format(bid.bondAmount)}, returned after final inspection.',
      'Complete the harvest within ${bid.contractMonths} months of signing.',
      'Repair damage to roads, fences, gates and residual trees, and stabilize skid trails and landings.',
      if (bid.saleType == SaleType.perUnit) 'Deliver a numbered load ticket with every truck and provide copies of all mill scale tickets with each payment.',
      'Not assign the contract or subcontract without the seller\'s written consent.',
    ];

    final volumeRows = [
      for (final p in b.cruise.products)
        [p.product.label, _vol(p.volume, p.unit), p.trees == null ? '—' : PdfStyle.number.format(p.trees)],
    ];

    doc.addPage(
      pw.MultiPage(
        pageTheme: _page(),
        footer: (c) => PdfStyle.footer(f, c, '${sale.name} · Notice of timber sale'),
        build: (context) => [
          PdfStyle.header(
            f,
            'Notice of timber sale · sealed bids',
            sale.name,
            subtitle: [
              sale.place,
              if (b.acres > 0) '${PdfStyle.number1.format(b.acres)} acres',
            ].where((s) => s.isNotEmpty).join(' · '),
          ),
          pw.Text(
            'Sealed bids are invited for the ${bid.saleType == SaleType.lumpSum ? 'lump-sum' : 'pay-as-cut'} sale of designated standing timber'
            '${sale.ownerName.isEmpty ? '' : ' owned by ${sale.ownerName}'}, described below.',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfStyle.forest, width: 1)),
            child: PdfStyle.keyValues(f, [
              ('Bids opened', bid.openingAt == null ? 'To be announced' : PdfStyle.dateTime.format(bid.openingAt!)),
              if (bid.openingPlace.isNotEmpty) ('Place', bid.openingPlace),
              ('Sale type', '${bid.saleType.label} — ${bid.saleType.description}'),
              (
                'Deposit',
                '${PdfStyle.number.format(bid.depositPercent)}% of the bid, due from the successful bidder at signing',
              ),
              if (bid.bondAmount > 0) ('Performance bond', PdfStyle.money0.format(bid.bondAmount)),
              ('Contract period', '${bid.contractMonths} months'),
              if (bid.contactName.isNotEmpty || bid.contactPhone.isNotEmpty || bid.contactEmail.isNotEmpty)
                (
                  'Contact',
                  [bid.contactName, bid.contactPhone, bid.contactEmail].where((s) => s.isNotEmpty).join(' · '),
                ),
            ]),
          ),
          PdfStyle.section(f, 'Location and access'),
          pw.Text(
            [sale.location, bid.accessNotes].where((s) => s.isNotEmpty).join('\n\n').ifEmpty('See the map below.'),
          ),
          pw.SizedBox(height: 10),
          PdfStyle.standMap(f, b.stands),
          PdfStyle.section(f, 'Timber for sale'),
          pw.Text(bid.harvestNotes.ifEmpty('All merchantable timber inside the marked sale boundary.')),
          if (bid.inspectionNotes.isNotEmpty) ...[pw.SizedBox(height: 6), pw.Text(bid.inspectionNotes)],
          if (bid.showVolumes && volumeRows.isNotEmpty) ...[
            PdfStyle.section(f, 'Estimated volumes'),
            PdfStyle.table(
              f,
              headers: ['Product', 'Estimated volume', 'Trees'],
              rows: volumeRows,
              rightAligned: const {1, 2},
              widths: const {0: pw.FlexColumnWidth(2.2), 1: pw.FlexColumnWidth(1.6), 2: pw.FlexColumnWidth(0.8)},
            ),
            pw.SizedBox(height: 6),
            PdfStyle.note(
              'Volumes are estimates provided for bidders\' convenience and are not guaranteed. Bidders are urged to inspect the timber and make their own estimates.',
            ),
          ],
          PdfStyle.section(f, 'Conditions of sale'),
          pw.Text('The successful bidder will sign a written timber sale contract that requires the buyer to:'),
          pw.SizedBox(height: 4),
          ...requirements.map(
            (r) => pw.Bullet(text: r, bulletColor: PdfStyle.forest, style: const pw.TextStyle(fontSize: 10)),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Bids must be on the attached bid form, in a sealed envelope marked "Timber bid — ${sale.name}". The seller reserves the right to reject any and all bids.',
            style: pw.TextStyle(font: f.medium),
          ),
        ],
      ),
    );

    // Bid form.
    final products = b.contract?.products.isNotEmpty == true
        ? [for (final p in b.contract!.products) (p.product, p.unit)]
        : [for (final p in b.valuation.lines) (p.product, p.unit)];
    doc.addPage(
      pw.Page(
        pageTheme: _page(),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            PdfStyle.header(f, 'Sealed bid form', sale.name, subtitle: sale.place),
            if (bid.saleType == SaleType.lumpSum) ...[
              pw.Text('I offer the following lump sum for all designated timber described in the notice of sale:'),
              pw.SizedBox(height: 18),
              pw.Row(
                children: [
                  pw.Text('Total bid  ', style: pw.TextStyle(font: f.bold, fontSize: 12)),
                  pw.Expanded(child: _blank(height: 22, label: '\$')),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Text('Amount in words', style: const pw.TextStyle(fontSize: 8, color: PdfStyle.muted)),
              _blank(height: 22),
            ] else ...[
              pw.Text('I offer the following prices per unit for the designated timber, paid on mill scale:'),
              pw.SizedBox(height: 10),
              PdfStyle.table(
                f,
                headers: ['Product', 'Unit', 'Price bid per unit'],
                rows: [
                  for (final (product, unit) in products) [product.label, unit.label, '\$ ______________'],
                  if (products.isEmpty) ['', '', '\$ ______________'],
                ],
                widths: const {0: pw.FlexColumnWidth(2), 1: pw.FlexColumnWidth(1.2), 2: pw.FlexColumnWidth(1.4)},
              ),
            ],
            pw.SizedBox(height: 14),
            pw.Text(
              'If my bid is accepted I will pay a deposit of ${PdfStyle.number.format(bid.depositPercent)}% of the bid and sign the timber sale contract'
              '${bid.bondAmount > 0 ? ', and post a performance bond of ${PdfStyle.money0.format(bid.bondAmount)}' : ''}. I have inspected the timber and rely on my own estimate of its volume and value.',
            ),
            pw.SizedBox(height: 18),
            for (final label in ['Bidder name', 'Company', 'Address', 'Phone and email'])
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: _blank(label: label),
              ),
            pw.Row(
              children: [
                pw.Expanded(flex: 3, child: _blank(label: 'Signature')),
                pw.SizedBox(width: 18),
                pw.Expanded(child: _blank(label: 'Date')),
              ],
            ),
            pw.Spacer(),
            PdfStyle.note(
              'Return this form in a sealed envelope ${bid.openingAt == null ? 'before the bid opening' : 'before ${PdfStyle.dateTime.format(bid.openingAt!)}'}'
              '${bid.openingPlace.isEmpty ? '' : ', to ${bid.openingPlace}'}. The seller reserves the right to reject any and all bids.',
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  pw.Widget _blank({String? label, double height = 18}) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Container(
        height: height,
        alignment: pw.Alignment.bottomLeft,
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: PdfStyle.ink, width: 0.6)),
        ),
        child: label == '\$' ? pw.Text('\$', style: const pw.TextStyle(fontSize: 12)) : null,
      ),
      if (label != null && label != '\$')
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2),
          child: pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfStyle.muted)),
        ),
    ],
  );

  /// The contract checklist with the owner's notes.
  Future<Uint8List> checklist(SaleBundle b) async {
    final f = fonts;
    final doc = _doc('Contract checklist — ${b.sale.name}', b.sale.ownerName);
    final sections = <String, List<ChecklistItem>>{};
    for (final item in b.checklist) {
      sections.putIfAbsent(item.section, () => []).add(item);
    }
    doc.addPage(
      pw.MultiPage(
        pageTheme: _page(),
        footer: (c) => PdfStyle.footer(f, c, '${b.sale.name} · Contract checklist · not legal advice'),
        build: (context) => [
          PdfStyle.header(
            f,
            'Timber sale contract checklist',
            b.sale.name,
            subtitle: '${b.checklistDone} of ${b.checklist.length} items covered',
          ),
          for (final entry in sections.entries) ...[
            PdfStyle.section(f, entry.key),
            for (final item in entry.value)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 7),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 11,
                      height: 11,
                      margin: const pw.EdgeInsets.only(top: 1, right: 8),
                      decoration: pw.BoxDecoration(
                        color: item.done ? PdfStyle.forest : null,
                        border: pw.Border.all(color: PdfStyle.forest, width: 1),
                      ),
                      child: item.done
                          ? pw.Center(
                              child: pw.Text(
                                '✓',
                                style: pw.TextStyle(font: f.bold, fontSize: 8, color: PdfColors.white),
                              ),
                            )
                          : null,
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(item.title, style: pw.TextStyle(font: f.medium)),
                          pw.Text(item.detail, style: const pw.TextStyle(fontSize: 8.5, color: PdfStyle.muted)),
                          if (item.note.isNotEmpty)
                            pw.Text(
                              'Note: ${item.note}',
                              style: pw.TextStyle(font: f.medium, fontSize: 8.5, color: PdfStyle.bark),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
    return doc.save();
  }

  /// Loads, tally, payments and open problems: what to bring to the buyer.
  Future<Uint8List> harvestReport(SaleBundle b, {DateTime? today}) async {
    final f = fonts;
    final r = b.harvest(today);
    final doc = _doc('Harvest report — ${b.sale.name}', b.sale.ownerName);
    final c = b.contract;
    doc.addPage(
      pw.MultiPage(
        pageTheme: _page(),
        footer: (ctx) => PdfStyle.footer(
          f,
          ctx,
          '${b.sale.name} · Harvest report · ${PdfStyle.date.format(today ?? DateTime.now())}',
        ),
        build: (context) => [
          PdfStyle.header(
            f,
            'Harvest report',
            b.sale.name,
            subtitle: [
              if (c != null && c.buyerName.isNotEmpty) 'Buyer: ${c.buyerName}',
              '${r.loads} loads',
              if (r.firstLoad != null)
                '${PdfStyle.shortDate.format(r.firstLoad!)} – ${PdfStyle.shortDate.format(r.lastLoad!)}',
            ].join(' · '),
          ),
          PdfStyle.section(f, 'Volume by product'),
          PdfStyle.table(
            f,
            headers: ['Product', 'Loads', 'Harvested', 'Cruise', '% of cruise', 'Value'],
            rows: [
              for (final t in r.tally)
                [
                  t.product.label,
                  '${t.loads}',
                  _vol(t.harvested, t.unit),
                  t.cruise == null ? '—' : _vol(t.cruise!, t.unit),
                  t.fractionOfCruise == null ? '—' : '${(t.fractionOfCruise! * 100).round()}%',
                  PdfStyle.money.format(t.value),
                ],
            ],
            rightAligned: const {1, 2, 3, 4, 5},
            widths: const {0: pw.FlexColumnWidth(2.1), 1: pw.FlexColumnWidth(0.7)},
          ),
          PdfStyle.section(f, 'Payments'),
          PdfStyle.keyValues(f, [
            (
              r.payments.saleType == SaleType.lumpSum ? 'Lump sum' : 'Earned at contract prices',
              PdfStyle.money.format(r.payments.earned),
            ),
            ('Received', PdfStyle.money.format(r.payments.received)),
            ('Balance', PdfStyle.money.format(r.payments.balance)),
            if (r.payments.overdue > 0) ('Past due', PdfStyle.money.format(r.payments.overdue)),
          ]),
          if (r.flags.isNotEmpty) ...[
            PdfStyle.section(f, 'Open questions for the buyer'),
            for (final flag in r.flags)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 52,
                      margin: const pw.EdgeInsets.only(right: 8, top: 1),
                      padding: const pw.EdgeInsets.symmetric(vertical: 1),
                      alignment: pw.Alignment.center,
                      color: switch (flag.severity) {
                        FlagSeverity.problem => PdfStyle.problem,
                        FlagSeverity.warning => PdfStyle.warning,
                        FlagSeverity.info => PdfStyle.muted,
                      },
                      child: pw.Text(
                        flag.severity.label.toUpperCase(),
                        style: pw.TextStyle(font: f.bold, fontSize: 7, color: PdfColors.white),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(flag.title, style: pw.TextStyle(font: f.medium)),
                          pw.Text(flag.detail, style: const pw.TextStyle(fontSize: 8.5, color: PdfStyle.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          PdfStyle.section(f, 'Loads'),
          PdfStyle.table(
            f,
            headers: ['Date', 'Load #', 'Mill #', 'Product', 'Volume', 'Rate', 'Amount'],
            rows: [
              for (final t in [...b.tickets]..sort((a, b) => a.date.compareTo(b.date)))
                [
                  PdfStyle.shortDate.format(t.date),
                  t.loadTicketNo.ifEmpty('—'),
                  t.millTicketNo.ifEmpty('—'),
                  t.product.label,
                  t.effectiveVolume == null ? '—' : '${PdfStyle.number.format(t.effectiveVolume)} ${t.unit.short}',
                  t.rate == null ? '—' : PdfStyle.money.format(t.rate),
                  t.effectiveAmount == null ? '—' : PdfStyle.money.format(t.effectiveAmount),
                ],
            ],
            rightAligned: const {4, 5, 6},
            widths: const {3: pw.FlexColumnWidth(2)},
          ),
          if (b.payments.isNotEmpty) ...[
            PdfStyle.section(f, 'Payments received'),
            PdfStyle.table(
              f,
              headers: ['Date', 'Reference', 'Amount'],
              rows: [
                for (final p in [...b.payments]..sort((a, b) => a.date.compareTo(b.date)))
                  [PdfStyle.shortDate.format(p.date), p.reference.ifEmpty('—'), PdfStyle.money.format(p.amount)],
              ],
              footer: ['', 'Total', PdfStyle.money.format(r.payments.received)],
              rightAligned: const {2},
            ),
          ],
        ],
      ),
    );
    return doc.save();
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
