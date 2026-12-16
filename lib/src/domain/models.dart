import 'dart:convert';

import 'catalog.dart';
import 'geo.dart';

// Plain, immutable records for everything Stumpbook stores.
//
// Each record converts to and from a map with snake_case keys. The same maps
// are used for SQLite rows and for JSON backups, so a backup is a faithful
// copy of the database.

String _dateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String? dateToDb(DateTime? d) => d == null ? null : _dateOnly(d);

DateTime? dateFromDb(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

double? _toDouble(Object? v) => v == null ? null : (v as num).toDouble();

/// Where a sale is in its life.
enum SaleStatus {
  planning('planning', 'Planning'),
  marketing('marketing', 'Taking bids'),
  underContract('under_contract', 'Under contract'),
  harvesting('harvesting', 'Harvesting'),
  closed('closed', 'Closed');

  const SaleStatus(this.key, this.label);
  final String key;
  final String label;

  static SaleStatus fromKey(String? key) =>
      SaleStatus.values.firstWhere((s) => s.key == key, orElse: () => SaleStatus.planning);
}

/// How the buyer pays for the timber.
enum SaleType {
  lumpSum('lump_sum', 'Lump sum', 'One price for all the marked timber, paid before cutting starts.'),
  perUnit('per_unit', 'Pay-as-cut', 'A price per ton, MBF or cord for each product, paid as loads are scaled.');

  const SaleType(this.key, this.label, this.description);
  final String key;
  final String label;
  final String description;

  static SaleType fromKey(String? key) =>
      SaleType.values.firstWhere((s) => s.key == key, orElse: () => SaleType.lumpSum);
}

/// Settings for the sealed-bid package.
class BidSettings {
  const BidSettings({
    this.saleType = SaleType.lumpSum,
    this.openingAt,
    this.openingPlace = '',
    this.contactName = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.depositPercent = 10,
    this.bondAmount = 0,
    this.contractMonths = 12,
    this.inspectionNotes = '',
    this.harvestNotes = '',
    this.accessNotes = '',
    this.showVolumes = true,
  });

  factory BidSettings.fromJson(Map<String, dynamic> j) => BidSettings(
    saleType: SaleType.fromKey(j['sale_type'] as String?),
    openingAt: dateFromDb(j['opening_at']),
    openingPlace: j['opening_place'] as String? ?? '',
    contactName: j['contact_name'] as String? ?? '',
    contactPhone: j['contact_phone'] as String? ?? '',
    contactEmail: j['contact_email'] as String? ?? '',
    depositPercent: _toDouble(j['deposit_percent']) ?? 10,
    bondAmount: _toDouble(j['bond_amount']) ?? 0,
    contractMonths: (j['contract_months'] as num?)?.toInt() ?? 12,
    inspectionNotes: j['inspection_notes'] as String? ?? '',
    harvestNotes: j['harvest_notes'] as String? ?? '',
    accessNotes: j['access_notes'] as String? ?? '',
    showVolumes: j['show_volumes'] as bool? ?? true,
  );

  final SaleType saleType;

  /// When sealed bids are opened.
  final DateTime? openingAt;
  final String openingPlace;
  final String contactName;
  final String contactPhone;
  final String contactEmail;

  /// Deposit due from the winning bidder, as a percent of the bid.
  final double depositPercent;

  /// Performance bond the buyer must post, in dollars.
  final double bondAmount;
  final int contractMonths;

  /// How boundaries and trees are marked, and when bidders may inspect.
  final String inspectionNotes;

  /// What is for sale (marked trees, diameter limit, clearcut, etc.).
  final String harvestNotes;
  final String accessNotes;

  /// Whether the estimated volumes are printed in the bid package.
  final bool showVolumes;

  Map<String, dynamic> toJson() => {
    'sale_type': saleType.key,
    'opening_at': openingAt?.toIso8601String(),
    'opening_place': openingPlace,
    'contact_name': contactName,
    'contact_phone': contactPhone,
    'contact_email': contactEmail,
    'deposit_percent': depositPercent,
    'bond_amount': bondAmount,
    'contract_months': contractMonths,
    'inspection_notes': inspectionNotes,
    'harvest_notes': harvestNotes,
    'access_notes': accessNotes,
    'show_volumes': showVolumes,
  };

  BidSettings copyWith({
    SaleType? saleType,
    DateTime? openingAt,
    bool clearOpeningAt = false,
    String? openingPlace,
    String? contactName,
    String? contactPhone,
    String? contactEmail,
    double? depositPercent,
    double? bondAmount,
    int? contractMonths,
    String? inspectionNotes,
    String? harvestNotes,
    String? accessNotes,
    bool? showVolumes,
  }) => BidSettings(
    saleType: saleType ?? this.saleType,
    openingAt: clearOpeningAt ? null : (openingAt ?? this.openingAt),
    openingPlace: openingPlace ?? this.openingPlace,
    contactName: contactName ?? this.contactName,
    contactPhone: contactPhone ?? this.contactPhone,
    contactEmail: contactEmail ?? this.contactEmail,
    depositPercent: depositPercent ?? this.depositPercent,
    bondAmount: bondAmount ?? this.bondAmount,
    contractMonths: contractMonths ?? this.contractMonths,
    inspectionNotes: inspectionNotes ?? this.inspectionNotes,
    harvestNotes: harvestNotes ?? this.harvestNotes,
    accessNotes: accessNotes ?? this.accessNotes,
    showVolumes: showVolumes ?? this.showVolumes,
  );
}

/// One timber sale: a property, its stands, and everything from cruise to
/// the last load.
class Sale {
  const Sale({
    required this.id,
    required this.name,
    this.ownerName = '',
    this.stateCode = '',
    this.county = '',
    this.location = '',
    this.status = SaleStatus.planning,
    this.logRule = LogRule.doyle,
    this.notes = '',
    this.bid = const BidSettings(),
    required this.createdAt,
    required this.updatedAt,
  });

  factory Sale.fromMap(Map<String, dynamic> m) => Sale(
    id: m['id'] as String,
    name: m['name'] as String,
    ownerName: m['owner_name'] as String? ?? '',
    stateCode: m['state_code'] as String? ?? '',
    county: m['county'] as String? ?? '',
    location: m['location'] as String? ?? '',
    status: SaleStatus.fromKey(m['status'] as String?),
    logRule: LogRule.fromKey(m['log_rule'] as String? ?? 'doyle'),
    notes: m['notes'] as String? ?? '',
    bid: m['bid_json'] == null || (m['bid_json'] as String).isEmpty
        ? const BidSettings()
        : BidSettings.fromJson(jsonDecode(m['bid_json'] as String) as Map<String, dynamic>),
    createdAt: DateTime.parse(m['created_at'] as String),
    updatedAt: DateTime.parse(m['updated_at'] as String),
  );

  final String id;
  final String name;
  final String ownerName;

  /// Two-letter US state code.
  final String stateCode;
  final String county;

  /// Directions or legal description.
  final String location;
  final SaleStatus status;

  /// Log rule for board-foot volumes from the owner's own plots.
  final LogRule logRule;
  final String notes;
  final BidSettings bid;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get place {
    final parts = [if (county.isNotEmpty) '$county County', if (stateCode.isNotEmpty) stateCode];
    return parts.join(', ');
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'owner_name': ownerName,
    'state_code': stateCode,
    'county': county,
    'location': location,
    'status': status.key,
    'log_rule': logRule.key,
    'notes': notes,
    'bid_json': jsonEncode(bid.toJson()),
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  Sale copyWith({
    String? name,
    String? ownerName,
    String? stateCode,
    String? county,
    String? location,
    SaleStatus? status,
    LogRule? logRule,
    String? notes,
    BidSettings? bid,
    DateTime? updatedAt,
  }) => Sale(
    id: id,
    name: name ?? this.name,
    ownerName: ownerName ?? this.ownerName,
    stateCode: stateCode ?? this.stateCode,
    county: county ?? this.county,
    location: location ?? this.location,
    status: status ?? this.status,
    logRule: logRule ?? this.logRule,
    notes: notes ?? this.notes,
    bid: bid ?? this.bid,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// A harvest unit drawn on the map.
class Stand {
  const Stand({
    required this.id,
    required this.saleId,
    required this.name,
    this.boundary = const [],
    this.acresOverride,
    this.notes = '',
    this.sortOrder = 0,
  });

  factory Stand.fromMap(Map<String, dynamic> m) => Stand(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    name: m['name'] as String,
    boundary: (jsonDecode(m['boundary_json'] as String? ?? '[]') as List)
        .map((e) => GeoPoint.fromJson(e as List))
        .toList(),
    acresOverride: _toDouble(m['acres_override']),
    notes: m['notes'] as String? ?? '',
    sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String saleId;
  final String name;
  final List<GeoPoint> boundary;

  /// Acres from a survey or deed, used instead of the drawn area when set.
  final double? acresOverride;
  final String notes;
  final int sortOrder;

  double get mappedAcres => Geo.areaAcres(boundary);

  double get acres => acresOverride ?? mappedAcres;

  bool get hasBoundary => boundary.length >= 3;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'name': name,
    'boundary_json': jsonEncode(boundary.map((p) => p.toJson()).toList()),
    'acres_override': acresOverride,
    'notes': notes,
    'sort_order': sortOrder,
  };

  Stand copyWith({
    String? name,
    List<GeoPoint>? boundary,
    double? acresOverride,
    bool clearAcresOverride = false,
    String? notes,
  }) => Stand(
    id: id,
    saleId: saleId,
    name: name ?? this.name,
    boundary: boundary ?? this.boundary,
    acresOverride: clearAcresOverride ? null : (acresOverride ?? this.acresOverride),
    notes: notes ?? this.notes,
    sortOrder: sortOrder,
  );
}

/// A line from a forester's cruise: total volume of one product.
class CruiseLine {
  const CruiseLine({
    required this.id,
    required this.saleId,
    this.standId,
    required this.product,
    required this.volume,
    required this.unit,
    this.trees,
    this.source = 'manual',
    this.note = '',
  });

  factory CruiseLine.fromMap(Map<String, dynamic> m) => CruiseLine(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    standId: m['stand_id'] as String?,
    product: Product(m['species'] as String, ProductClass.fromKey(m['product_class'] as String)),
    volume: (m['volume'] as num).toDouble(),
    unit: VolumeUnit.fromKey(m['unit'] as String),
    trees: (m['trees'] as num?)?.toInt(),
    source: m['source'] as String? ?? 'manual',
    note: m['note'] as String? ?? '',
  );

  final String id;
  final String saleId;
  final String? standId;
  final Product product;
  final double volume;
  final VolumeUnit unit;

  /// Number of trees, when the cruise reports it.
  final int? trees;

  /// 'import' for a forester's file, 'manual' when typed in.
  final String source;
  final String note;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'stand_id': standId,
    'species': product.speciesCode,
    'product_class': product.productClass.key,
    'volume': volume,
    'unit': unit.key,
    'trees': trees,
    'source': source,
    'note': note,
  };
}

/// How a plot was laid out.
enum PlotType {
  fixedRadius('fixed', 'Fixed-radius plot'),
  prism('prism', 'Prism (point) sample');

  const PlotType(this.key, this.label);
  final String key;
  final String label;

  static PlotType fromKey(String? key) =>
      PlotType.values.firstWhere((p) => p.key == key, orElse: () => PlotType.fixedRadius);
}

/// A tree tallied on a plot.
class PlotTree {
  const PlotTree({
    required this.id,
    required this.plotId,
    required this.product,
    required this.dbh,
    required this.logs,
    this.count = 1,
  });

  factory PlotTree.fromMap(Map<String, dynamic> m) => PlotTree(
    id: m['id'] as String,
    plotId: m['plot_id'] as String,
    product: Product(m['species'] as String, ProductClass.fromKey(m['product_class'] as String)),
    dbh: (m['dbh'] as num).toDouble(),
    logs: (m['logs'] as num).toDouble(),
    count: (m['count'] as num?)?.toInt() ?? 1,
  );

  final String id;
  final String plotId;
  final Product product;

  /// Diameter at breast height (4.5 ft), inches.
  final double dbh;

  /// Merchantable height in 16-foot logs.
  final double logs;

  /// How many identical trees this row stands for.
  final int count;

  Map<String, dynamic> toMap() => {
    'id': id,
    'plot_id': plotId,
    'species': product.speciesCode,
    'product_class': product.productClass.key,
    'dbh': dbh,
    'logs': logs,
    'count': count,
  };

  PlotTree copyWith({Product? product, double? dbh, double? logs, int? count}) => PlotTree(
    id: id,
    plotId: plotId,
    product: product ?? this.product,
    dbh: dbh ?? this.dbh,
    logs: logs ?? this.logs,
    count: count ?? this.count,
  );
}

/// A sample plot recorded by the owner on a phone.
class Plot {
  const Plot({
    required this.id,
    required this.saleId,
    this.standId,
    required this.number,
    this.type = PlotType.fixedRadius,
    this.factor = 0.1,
    this.location,
    required this.recordedAt,
    this.notes = '',
    this.trees = const [],
  });

  factory Plot.fromMap(Map<String, dynamic> m, {List<PlotTree> trees = const []}) => Plot(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    standId: m['stand_id'] as String?,
    number: (m['number'] as num).toInt(),
    type: PlotType.fromKey(m['plot_type'] as String?),
    factor: (m['factor'] as num).toDouble(),
    location: m['latitude'] == null
        ? null
        : GeoPoint((m['latitude'] as num).toDouble(), (m['longitude'] as num).toDouble()),
    recordedAt: DateTime.parse(m['recorded_at'] as String),
    notes: m['notes'] as String? ?? '',
    trees: trees,
  );

  final String id;
  final String saleId;
  final String? standId;
  final int number;
  final PlotType type;

  /// Plot size in acres for a fixed-radius plot, or the basal area factor
  /// for a prism plot.
  final double factor;
  final GeoPoint? location;
  final DateTime recordedAt;
  final String notes;
  final List<PlotTree> trees;

  String get factorLabel => type == PlotType.prism ? 'BAF ${_trim(factor)}' : '${_fraction(factor)} acre';

  static String _trim(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  static String _fraction(double acres) {
    const known = [(0.05, '1/20'), (0.1, '1/10'), (0.2, '1/5'), (0.25, '1/4'), (0.025, '1/40')];
    for (final (size, label) in known) {
      if ((size - acres).abs() < 1e-6) return label;
    }
    return _trim(acres);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'stand_id': standId,
    'number': number,
    'plot_type': type.key,
    'factor': factor,
    'latitude': location?.latitude,
    'longitude': location?.longitude,
    'recorded_at': recordedAt.toIso8601String(),
    'notes': notes,
  };

  Plot copyWith({
    String? standId,
    int? number,
    PlotType? type,
    double? factor,
    GeoPoint? location,
    String? notes,
    List<PlotTree>? trees,
  }) => Plot(
    id: id,
    saleId: saleId,
    standId: standId ?? this.standId,
    number: number ?? this.number,
    type: type ?? this.type,
    factor: factor ?? this.factor,
    location: location ?? this.location,
    recordedAt: recordedAt,
    notes: notes ?? this.notes,
    trees: trees ?? this.trees,
  );
}

/// A stumpage price range for one product.
class PriceEntry {
  const PriceEntry({
    required this.id,
    required this.saleId,
    required this.product,
    required this.unit,
    required this.low,
    required this.high,
    this.source = '',
    this.asOf,
  });

  factory PriceEntry.fromMap(Map<String, dynamic> m) => PriceEntry(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    product: Product(m['species'] as String, ProductClass.fromKey(m['product_class'] as String)),
    unit: VolumeUnit.fromKey(m['unit'] as String),
    low: (m['low'] as num).toDouble(),
    high: (m['high'] as num).toDouble(),
    source: m['source'] as String? ?? '',
    asOf: dateFromDb(m['as_of']),
  );

  final String id;
  final String saleId;
  final Product product;
  final VolumeUnit unit;

  /// Dollars per [unit].
  final double low;
  final double high;

  /// Where the price came from, e.g. "Penn State Timber Market Report, Q3".
  final String source;
  final DateTime? asOf;

  double get mid => (low + high) / 2;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'species': product.speciesCode,
    'product_class': product.productClass.key,
    'unit': unit.key,
    'low': low,
    'high': high,
    'source': source,
    'as_of': dateToDb(asOf),
  };

  PriceEntry copyWith({
    Product? product,
    VolumeUnit? unit,
    double? low,
    double? high,
    String? source,
    DateTime? asOf,
  }) => PriceEntry(
    id: id,
    saleId: saleId,
    product: product ?? this.product,
    unit: unit ?? this.unit,
    low: low ?? this.low,
    high: high ?? this.high,
    source: source ?? this.source,
    asOf: asOf ?? this.asOf,
  );
}

/// A product and its agreed price in the signed contract.
class ContractProduct {
  const ContractProduct({
    required this.id,
    required this.saleId,
    required this.product,
    required this.unit,
    required this.price,
  });

  factory ContractProduct.fromMap(Map<String, dynamic> m) => ContractProduct(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    product: Product(m['species'] as String, ProductClass.fromKey(m['product_class'] as String)),
    unit: VolumeUnit.fromKey(m['unit'] as String),
    price: (m['price'] as num).toDouble(),
  );

  final String id;
  final String saleId;
  final Product product;
  final VolumeUnit unit;

  /// Stumpage price, dollars per [unit].
  final double price;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'species': product.speciesCode,
    'product_class': product.productClass.key,
    'unit': unit.key,
    'price': price,
  };
}

/// The signed timber sale contract.
class Contract {
  const Contract({
    required this.saleId,
    this.buyerName = '',
    this.buyerContact = '',
    this.saleType = SaleType.perUnit,
    this.lumpSumAmount = 0,
    this.signedOn,
    this.startsOn,
    this.endsOn,
    this.paymentTermsDays = 14,
    this.bondAmount = 0,
    this.depositAmount = 0,
    this.ticketBookFrom = '',
    this.ticketBookTo = '',
    this.notes = '',
    this.products = const [],
  });

  factory Contract.fromMap(Map<String, dynamic> m, {List<ContractProduct> products = const []}) => Contract(
    saleId: m['sale_id'] as String,
    buyerName: m['buyer_name'] as String? ?? '',
    buyerContact: m['buyer_contact'] as String? ?? '',
    saleType: SaleType.fromKey(m['sale_type'] as String?),
    lumpSumAmount: _toDouble(m['lump_sum_amount']) ?? 0,
    signedOn: dateFromDb(m['signed_on']),
    startsOn: dateFromDb(m['starts_on']),
    endsOn: dateFromDb(m['ends_on']),
    paymentTermsDays: (m['payment_terms_days'] as num?)?.toInt() ?? 14,
    bondAmount: _toDouble(m['bond_amount']) ?? 0,
    depositAmount: _toDouble(m['deposit_amount']) ?? 0,
    ticketBookFrom: m['ticket_book_from'] as String? ?? '',
    ticketBookTo: m['ticket_book_to'] as String? ?? '',
    notes: m['notes'] as String? ?? '',
    products: products,
  );

  final String saleId;
  final String buyerName;
  final String buyerContact;
  final SaleType saleType;
  final double lumpSumAmount;
  final DateTime? signedOn;
  final DateTime? startsOn;
  final DateTime? endsOn;

  /// Days after a load is scaled by which the stumpage must be paid.
  final int paymentTermsDays;
  final double bondAmount;
  final double depositAmount;

  /// First and last number in the load-ticket book given to the logger.
  final String ticketBookFrom;
  final String ticketBookTo;
  final String notes;
  final List<ContractProduct> products;

  bool get isEmpty => buyerName.isEmpty && products.isEmpty && signedOn == null;

  ContractProduct? productFor(Product p) {
    for (final cp in products) {
      if (cp.product == p) return cp;
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
    'sale_id': saleId,
    'buyer_name': buyerName,
    'buyer_contact': buyerContact,
    'sale_type': saleType.key,
    'lump_sum_amount': lumpSumAmount,
    'signed_on': dateToDb(signedOn),
    'starts_on': dateToDb(startsOn),
    'ends_on': dateToDb(endsOn),
    'payment_terms_days': paymentTermsDays,
    'bond_amount': bondAmount,
    'deposit_amount': depositAmount,
    'ticket_book_from': ticketBookFrom,
    'ticket_book_to': ticketBookTo,
    'notes': notes,
  };

  Contract copyWith({
    String? buyerName,
    String? buyerContact,
    SaleType? saleType,
    double? lumpSumAmount,
    DateTime? signedOn,
    DateTime? startsOn,
    DateTime? endsOn,
    int? paymentTermsDays,
    double? bondAmount,
    double? depositAmount,
    String? ticketBookFrom,
    String? ticketBookTo,
    String? notes,
    List<ContractProduct>? products,
  }) => Contract(
    saleId: saleId,
    buyerName: buyerName ?? this.buyerName,
    buyerContact: buyerContact ?? this.buyerContact,
    saleType: saleType ?? this.saleType,
    lumpSumAmount: lumpSumAmount ?? this.lumpSumAmount,
    signedOn: signedOn ?? this.signedOn,
    startsOn: startsOn ?? this.startsOn,
    endsOn: endsOn ?? this.endsOn,
    paymentTermsDays: paymentTermsDays ?? this.paymentTermsDays,
    bondAmount: bondAmount ?? this.bondAmount,
    depositAmount: depositAmount ?? this.depositAmount,
    ticketBookFrom: ticketBookFrom ?? this.ticketBookFrom,
    ticketBookTo: ticketBookTo ?? this.ticketBookTo,
    notes: notes ?? this.notes,
    products: products ?? this.products,
  );
}

/// One item on the contract checklist.
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.saleId,
    required this.key,
    required this.section,
    required this.title,
    this.detail = '',
    this.done = false,
    this.note = '',
    this.sortOrder = 0,
  });

  factory ChecklistItem.fromMap(Map<String, dynamic> m) => ChecklistItem(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    key: m['item_key'] as String,
    section: m['section'] as String,
    title: m['title'] as String,
    detail: m['detail'] as String? ?? '',
    done: (m['done'] as num? ?? 0) != 0,
    note: m['note'] as String? ?? '',
    sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String saleId;
  final String key;
  final String section;
  final String title;
  final String detail;
  final bool done;
  final String note;
  final int sortOrder;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'item_key': key,
    'section': section,
    'title': title,
    'detail': detail,
    'done': done ? 1 : 0,
    'note': note,
    'sort_order': sortOrder,
  };

  ChecklistItem copyWith({bool? done, String? note}) => ChecklistItem(
    id: id,
    saleId: saleId,
    key: key,
    section: section,
    title: title,
    detail: detail,
    done: done ?? this.done,
    note: note ?? this.note,
    sortOrder: sortOrder,
  );
}

/// How a ticket got into Stumpbook.
enum EntryMode {
  manual('manual'),
  scan('scan');

  const EntryMode(this.key);
  final String key;

  static EntryMode fromKey(String? key) => key == 'scan' ? EntryMode.scan : EntryMode.manual;
}

/// A load of logs: the load (trip) ticket from the landing and the scale
/// ticket from the mill.
class ScaleTicket {
  const ScaleTicket({
    required this.id,
    required this.saleId,
    this.loadTicketNo = '',
    this.millTicketNo = '',
    required this.date,
    this.mill = '',
    this.truck = '',
    required this.product,
    this.grossLbs,
    this.tareLbs,
    this.netLbs,
    this.volume,
    required this.unit,
    this.rate,
    this.amount,
    this.photoPath,
    this.ocrText,
    this.entryMode = EntryMode.manual,
    this.note = '',
    required this.createdAt,
  });

  factory ScaleTicket.fromMap(Map<String, dynamic> m) => ScaleTicket(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    loadTicketNo: m['load_ticket_no'] as String? ?? '',
    millTicketNo: m['mill_ticket_no'] as String? ?? '',
    date: dateFromDb(m['date'])!,
    mill: m['mill'] as String? ?? '',
    truck: m['truck'] as String? ?? '',
    product: Product(m['species'] as String, ProductClass.fromKey(m['product_class'] as String)),
    grossLbs: _toDouble(m['gross_lbs']),
    tareLbs: _toDouble(m['tare_lbs']),
    netLbs: _toDouble(m['net_lbs']),
    volume: _toDouble(m['volume']),
    unit: VolumeUnit.fromKey(m['unit'] as String),
    rate: _toDouble(m['rate']),
    amount: _toDouble(m['amount']),
    photoPath: m['photo_path'] as String?,
    ocrText: m['ocr_text'] as String?,
    entryMode: EntryMode.fromKey(m['entry_mode'] as String?),
    note: m['note'] as String? ?? '',
    createdAt: DateTime.parse(m['created_at'] as String),
  );

  final String id;
  final String saleId;

  /// Number from the owner's load-ticket book, carried by the truck.
  final String loadTicketNo;

  /// The mill's scale ticket number.
  final String millTicketNo;
  final DateTime date;
  final String mill;
  final String truck;
  final Product product;
  final double? grossLbs;
  final double? tareLbs;
  final double? netLbs;

  /// Scaled volume in [unit]. For weight sales this is net tons.
  final double? volume;
  final VolumeUnit unit;

  /// Stumpage rate paid for this load, dollars per [unit].
  final double? rate;

  /// Stumpage paid for this load, in dollars.
  final double? amount;
  final String? photoPath;
  final String? ocrText;
  final EntryMode entryMode;
  final String note;
  final DateTime createdAt;

  /// Net weight from the gross and tare when the ticket did not print one.
  double? get effectiveNetLbs {
    if (netLbs != null) return netLbs;
    if (grossLbs != null && tareLbs != null) return grossLbs! - tareLbs!;
    return null;
  }

  /// Volume in [unit], derived from weight when the ticket shows only lbs.
  double? get effectiveVolume {
    if (volume != null) return volume;
    final net = effectiveNetLbs;
    if (net != null && unit == VolumeUnit.ton) return net / 2000;
    return null;
  }

  /// Stumpage for this load: the amount paid, or volume × rate.
  double? get effectiveAmount {
    if (amount != null) return amount;
    final v = effectiveVolume;
    if (v != null && rate != null) return v * rate!;
    return null;
  }

  String get displayNumber {
    if (loadTicketNo.isNotEmpty) return '#$loadTicketNo';
    if (millTicketNo.isNotEmpty) return 'Mill #$millTicketNo';
    return 'No number';
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'load_ticket_no': loadTicketNo,
    'mill_ticket_no': millTicketNo,
    'date': dateToDb(date),
    'mill': mill,
    'truck': truck,
    'species': product.speciesCode,
    'product_class': product.productClass.key,
    'gross_lbs': grossLbs,
    'tare_lbs': tareLbs,
    'net_lbs': netLbs,
    'volume': volume,
    'unit': unit.key,
    'rate': rate,
    'amount': amount,
    'photo_path': photoPath,
    'ocr_text': ocrText,
    'entry_mode': entryMode.key,
    'note': note,
    'created_at': createdAt.toIso8601String(),
  };
}

/// A stumpage payment received from the buyer.
class Payment {
  const Payment({
    required this.id,
    required this.saleId,
    required this.date,
    required this.amount,
    this.reference = '',
    this.note = '',
  });

  factory Payment.fromMap(Map<String, dynamic> m) => Payment(
    id: m['id'] as String,
    saleId: m['sale_id'] as String,
    date: dateFromDb(m['date'])!,
    amount: (m['amount'] as num).toDouble(),
    reference: m['reference'] as String? ?? '',
    note: m['note'] as String? ?? '',
  );

  final String id;
  final String saleId;
  final DateTime date;
  final double amount;

  /// Check number or transfer reference.
  final String reference;
  final String note;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sale_id': saleId,
    'date': dateToDb(date),
    'amount': amount,
    'reference': reference,
    'note': note,
  };
}

/// The owner's note that a flagged problem has been explained.
class FlagAck {
  const FlagAck({required this.saleId, required this.flagKey, this.note = '', required this.at});

  factory FlagAck.fromMap(Map<String, dynamic> m) => FlagAck(
    saleId: m['sale_id'] as String,
    flagKey: m['flag_key'] as String,
    note: m['note'] as String? ?? '',
    at: DateTime.parse(m['at'] as String),
  );

  final String saleId;
  final String flagKey;
  final String note;
  final DateTime at;

  Map<String, dynamic> toMap() => {'sale_id': saleId, 'flag_key': flagKey, 'note': note, 'at': at.toIso8601String()};
}
