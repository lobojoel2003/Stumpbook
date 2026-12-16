import 'package:uuid/uuid.dart';

import '../domain/catalog.dart';
import '../domain/checklist.dart';
import '../domain/cruise.dart';
import '../domain/harvest_check.dart';
import '../domain/models.dart';
import '../domain/stumpage.dart';
import '../domain/valuation.dart';
import 'table_store.dart';

const _uuid = Uuid();

/// A new random identifier.
String newId() => _uuid.v4();

/// Everything stored for one sale, with the derived numbers the screens show.
class SaleBundle {
  SaleBundle({
    required this.sale,
    this.stands = const [],
    this.cruiseLines = const [],
    this.plots = const [],
    this.prices = const [],
    this.contract,
    this.checklist = const [],
    this.tickets = const [],
    this.payments = const [],
    this.acks = const [],
    this.asOf,
  });

  final Sale sale;
  final List<Stand> stands;
  final List<CruiseLine> cruiseLines;
  final List<Plot> plots;
  final List<PriceEntry> prices;
  final Contract? contract;
  final List<ChecklistItem> checklist;
  final List<ScaleTicket> tickets;
  final List<Payment> payments;
  final List<FlagAck> acks;

  /// The date the harvest check runs as of; today when null.
  final DateTime? asOf;

  double get acres => stands.fold(0, (a, s) => a + s.acres);

  late final CruiseSummary cruise = CruiseSummary.build(
    lines: cruiseLines,
    plots: plots,
    stands: stands,
    rule: sale.logRule,
  );

  late final Valuation valuation = Valuation.build(cruise, prices);

  /// The harvest check as of [today]; pass a fixed date in tests.
  HarvestReport harvest([DateTime? today]) => HarvestChecker.check(
    tickets: tickets,
    contract: contract,
    cruise: cruise,
    payments: payments,
    acks: acks,
    today: today,
  );

  late final HarvestReport report = harvest(asOf);

  int get checklistDone => checklist.where((c) => c.done).length;

  /// True when every price is still one of the shipped examples.
  bool get pricesAreExamples => prices.isNotEmpty && prices.every((p) => p.source == StumpageReference.exampleSource);

  Map<String, dynamic> toJson() => {
    'sale': sale.toMap(),
    'stands': [for (final s in stands) s.toMap()],
    'cruise_lines': [for (final c in cruiseLines) c.toMap()],
    'plots': [
      for (final p in plots)
        {
          ...p.toMap(),
          'trees': [for (final t in p.trees) t.toMap()],
        },
    ],
    'prices': [for (final p in prices) p.toMap()],
    'contract': contract == null
        ? null
        : {
            ...contract!.toMap(),
            'products': [for (final p in contract!.products) p.toMap()],
          },
    'checklist': [for (final c in checklist) c.toMap()],
    'tickets': [for (final t in tickets) t.toMap()],
    'payments': [for (final p in payments) p.toMap()],
    'acks': [for (final a in acks) a.toMap()],
  };

  factory SaleBundle.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String key) => [
      for (final e in (j[key] as List? ?? const [])) Map<String, dynamic>.from(e as Map),
    ];
    final contractJson = j['contract'] as Map?;
    return SaleBundle(
      sale: Sale.fromMap(Map<String, dynamic>.from(j['sale'] as Map)),
      stands: list('stands').map(Stand.fromMap).toList(),
      cruiseLines: list('cruise_lines').map(CruiseLine.fromMap).toList(),
      plots: [
        for (final p in list('plots'))
          Plot.fromMap(
            p,
            trees: [
              for (final t in (p['trees'] as List? ?? const [])) PlotTree.fromMap(Map<String, dynamic>.from(t as Map)),
            ],
          ),
      ],
      prices: list('prices').map(PriceEntry.fromMap).toList(),
      contract: contractJson == null
          ? null
          : Contract.fromMap(
              Map<String, dynamic>.from(contractJson),
              products: [
                for (final p in (contractJson['products'] as List? ?? const []))
                  ContractProduct.fromMap(Map<String, dynamic>.from(p as Map)),
              ],
            ),
      checklist: list('checklist').map(ChecklistItem.fromMap).toList(),
      tickets: list('tickets').map(ScaleTicket.fromMap).toList(),
      payments: list('payments').map(Payment.fromMap).toList(),
      acks: list('acks').map(FlagAck.fromMap).toList(),
    );
  }
}

/// Reads and writes sales.
class Repository {
  Repository(this.store);

  final TableStore store;

  Future<List<Sale>> sales() async {
    final rows = await store.rows('sales', orderBy: 'updated_at DESC');
    return rows.map(Sale.fromMap).toList();
  }

  Future<SaleBundle?> loadSale(String id, {DateTime? asOf}) async {
    final saleRows = await store.rows('sales', where: 'id', equals: id);
    if (saleRows.isEmpty) return null;
    Future<List<Row>> of(String table, [String? orderBy]) =>
        store.rows(table, where: 'sale_id', equals: id, orderBy: orderBy);

    final treeRows = await of('plot_trees');
    final treesByPlot = <String, List<PlotTree>>{};
    for (final r in treeRows) {
      final t = PlotTree.fromMap(r);
      treesByPlot.putIfAbsent(t.plotId, () => []).add(t);
    }
    final contractRows = await of('contracts');
    final productRows = await of('contract_products');

    final tickets = (await of('tickets')).map(ScaleTicket.fromMap).toList()
      ..sort((a, b) {
        final d = b.date.compareTo(a.date);
        return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
      });
    final payments = (await of('payments')).map(Payment.fromMap).toList()..sort((a, b) => b.date.compareTo(a.date));

    return SaleBundle(
      sale: Sale.fromMap(saleRows.single),
      stands: (await of('stands', 'sort_order')).map(Stand.fromMap).toList(),
      cruiseLines: (await of('cruise_lines')).map(CruiseLine.fromMap).toList(),
      plots: [for (final r in await of('plots', 'number')) Plot.fromMap(r, trees: treesByPlot[r['id']] ?? const [])],
      prices: (await of('prices')).map(PriceEntry.fromMap).toList(),
      contract: contractRows.isEmpty
          ? null
          : Contract.fromMap(contractRows.single, products: productRows.map(ContractProduct.fromMap).toList()),
      checklist: (await of('checklist_items', 'sort_order')).map(ChecklistItem.fromMap).toList(),
      tickets: tickets,
      payments: payments,
      acks: (await of('flag_acks')).map(FlagAck.fromMap).toList(),
      asOf: asOf,
    );
  }

  Future<List<SaleBundle>> loadAll({DateTime? asOf}) async {
    final out = <SaleBundle>[];
    for (final s in await sales()) {
      final b = await loadSale(s.id, asOf: asOf);
      if (b != null) out.add(b);
    }
    return out;
  }

  /// Creates a sale with its checklist and an example price sheet for the
  /// state, so every screen has something to work with.
  Future<Sale> createSale({
    required String name,
    String ownerName = '',
    String stateCode = '',
    String county = '',
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final sale = Sale(
      id: newId(),
      name: name,
      ownerName: ownerName,
      stateCode: stateCode,
      county: county,
      logRule: StumpageReference.defaultRuleFor(stateCode),
      bid: BidSettings(
        // Extension foresters generally recommend a lump-sum sealed-bid sale
        // for owners: the buyer carries the volume risk and pays up front.
        saleType: SaleType.lumpSum,
        contactName: ownerName,
      ),
      createdAt: at,
      updatedAt: at,
    );
    await store.transaction((s) async {
      await s.upsert('sales', sale.toMap());
      await _writeChecklist(s, sale.id);
      await _writeExamplePrices(s, sale.id, stateCode);
    });
    return sale;
  }

  Future<void> _writeChecklist(TableStore s, String saleId) async {
    var order = 0;
    for (final t in ContractChecklist.template) {
      await s.upsert(
        'checklist_items',
        ChecklistItem(
          id: newId(),
          saleId: saleId,
          key: t.key,
          section: t.section,
          title: t.title,
          detail: t.detail,
          sortOrder: order++,
        ).toMap(),
      );
    }
  }

  Future<void> _writeExamplePrices(TableStore s, String saleId, String stateCode) async {
    final region = StumpageReference.regionFor(stateCode);
    for (final p in StumpageReference.examplePrices(region)) {
      await s.upsert(
        'prices',
        PriceEntry(
          id: newId(),
          saleId: saleId,
          product: p.product,
          unit: p.unit,
          low: p.low,
          high: p.high,
          source: StumpageReference.exampleSource,
        ).toMap(),
      );
    }
  }

  /// Replaces the price sheet with the example sheet for [stateCode].
  Future<void> resetPrices(String saleId, String stateCode) => store.transaction((s) async {
    await s.delete('prices', 'sale_id', saleId);
    await _writeExamplePrices(s, saleId, stateCode);
    await _touch(s, saleId);
  });

  Future<void> _touch(TableStore s, String saleId) async {
    final rows = await s.rows('sales', where: 'id', equals: saleId);
    if (rows.isEmpty) return;
    await s.upsert('sales', {...rows.single, 'updated_at': DateTime.now().toIso8601String()});
  }

  Future<void> saveSale(Sale sale) => store.upsert('sales', sale.copyWith(updatedAt: DateTime.now()).toMap());

  Future<void> deleteSale(String saleId) => store.transaction((s) async {
    for (final table in Schema.tables) {
      await s.delete(table, table == 'sales' ? 'id' : 'sale_id', saleId);
    }
  });

  Future<void> saveStand(Stand stand) => store.transaction((s) async {
    await s.upsert('stands', stand.toMap());
    await _touch(s, stand.saleId);
  });

  Future<void> deleteStand(Stand stand) => store.transaction((s) async {
    await s.delete('stands', 'id', stand.id);
    await _touch(s, stand.saleId);
  });

  Future<void> saveCruiseLine(CruiseLine line) => store.transaction((s) async {
    await s.upsert('cruise_lines', line.toMap());
    await _touch(s, line.saleId);
  });

  Future<void> deleteCruiseLine(CruiseLine line) => store.transaction((s) async {
    await s.delete('cruise_lines', 'id', line.id);
    await _touch(s, line.saleId);
  });

  /// Replaces every cruise line for the sale.
  Future<void> replaceCruiseLines(String saleId, List<CruiseLine> lines) => store.transaction((s) async {
    await s.delete('cruise_lines', 'sale_id', saleId);
    for (final l in lines) {
      await s.upsert('cruise_lines', l.toMap());
    }
    await _touch(s, saleId);
  });

  Future<void> savePlot(Plot plot) => store.transaction((s) async {
    await s.upsert('plots', plot.toMap());
    await s.delete('plot_trees', 'plot_id', plot.id);
    for (final t in plot.trees) {
      await s.upsert('plot_trees', {...t.toMap(), 'plot_id': plot.id, 'sale_id': plot.saleId});
    }
    await _touch(s, plot.saleId);
  });

  Future<void> deletePlot(Plot plot) => store.transaction((s) async {
    await s.delete('plot_trees', 'plot_id', plot.id);
    await s.delete('plots', 'id', plot.id);
    await _touch(s, plot.saleId);
  });

  Future<void> savePrice(PriceEntry price) => store.transaction((s) async {
    await s.upsert('prices', price.toMap());
    await _touch(s, price.saleId);
  });

  Future<void> deletePrice(PriceEntry price) => store.transaction((s) async {
    await s.delete('prices', 'id', price.id);
    await _touch(s, price.saleId);
  });

  Future<void> saveContract(Contract contract) => store.transaction((s) async {
    await s.upsert('contracts', contract.toMap(), key: 'sale_id');
    await s.delete('contract_products', 'sale_id', contract.saleId);
    for (final p in contract.products) {
      await s.upsert('contract_products', p.toMap());
    }
    await _touch(s, contract.saleId);
  });

  Future<void> saveChecklistItem(ChecklistItem item) => store.transaction((s) async {
    await s.upsert('checklist_items', item.toMap());
    await _touch(s, item.saleId);
  });

  Future<void> saveTicket(ScaleTicket ticket) => store.transaction((s) async {
    await s.upsert('tickets', ticket.toMap());
    await _touch(s, ticket.saleId);
  });

  Future<void> deleteTicket(ScaleTicket ticket) => store.transaction((s) async {
    await s.delete('tickets', 'id', ticket.id);
    await _touch(s, ticket.saleId);
  });

  Future<void> savePayment(Payment payment) => store.transaction((s) async {
    await s.upsert('payments', payment.toMap());
    await _touch(s, payment.saleId);
  });

  Future<void> deletePayment(Payment payment) => store.transaction((s) async {
    await s.delete('payments', 'id', payment.id);
    await _touch(s, payment.saleId);
  });

  Future<void> saveAck(FlagAck ack) => store.upsert('flag_acks', ack.toMap(), key: 'flag_key');

  Future<void> deleteAck(String saleId, String flagKey) =>
      store.delete2('flag_acks', 'sale_id', saleId, 'flag_key', flagKey);

  /// Writes a whole sale, replacing any sale with the same id.
  Future<void> writeBundle(SaleBundle b) => store.transaction((s) async {
    for (final table in Schema.tables) {
      await s.delete(table, table == 'sales' ? 'id' : 'sale_id', b.sale.id);
    }
    await s.upsert('sales', b.sale.toMap());
    for (final x in b.stands) {
      await s.upsert('stands', x.toMap());
    }
    for (final x in b.cruiseLines) {
      await s.upsert('cruise_lines', x.toMap());
    }
    for (final p in b.plots) {
      await s.upsert('plots', p.toMap());
      for (final t in p.trees) {
        await s.upsert('plot_trees', {...t.toMap(), 'plot_id': p.id, 'sale_id': p.saleId});
      }
    }
    for (final x in b.prices) {
      await s.upsert('prices', x.toMap());
    }
    if (b.contract != null) {
      await s.upsert('contracts', b.contract!.toMap(), key: 'sale_id');
      for (final p in b.contract!.products) {
        await s.upsert('contract_products', p.toMap());
      }
    }
    for (final x in b.checklist) {
      await s.upsert('checklist_items', x.toMap());
    }
    for (final x in b.tickets) {
      await s.upsert('tickets', x.toMap());
    }
    for (final x in b.payments) {
      await s.upsert('payments', x.toMap());
    }
    for (final x in b.acks) {
      await s.upsert('flag_acks', x.toMap(), key: 'flag_key');
    }
  });

  /// Next free plot number in a sale.
  static int nextPlotNumber(List<Plot> plots) =>
      plots.isEmpty ? 1 : plots.map((p) => p.number).reduce((a, b) => a > b ? a : b) + 1;

  /// Contract products for every product in the cruise, priced at the
  /// middle of the price sheet, as a starting point for the contract form.
  static List<ContractProduct> suggestedProducts(SaleBundle b) {
    final out = <ContractProduct>[];
    final seen = <Product>{};
    for (final line in b.valuation.lines) {
      if (!seen.add(line.product)) continue;
      out.add(
        ContractProduct(
          id: newId(),
          saleId: b.sale.id,
          product: line.product,
          unit: line.unit,
          price: line.price?.mid ?? 0,
        ),
      );
    }
    return out;
  }
}
