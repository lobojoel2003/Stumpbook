import 'package:sqflite/sqflite.dart';

typedef Row = Map<String, Object?>;

/// The few table operations Stumpbook needs.
///
/// The repository is written once against this interface; SQLite backs it in
/// the app and a map backs it in widget tests and screenshots.
abstract class TableStore {
  Future<List<Row>> rows(String table, {String? where, Object? equals, String? orderBy});

  /// Updates the row whose [key] matches, or inserts it.
  Future<void> upsert(String table, Row row, {String key = 'id'});

  /// Deletes rows where [column] equals [value].
  Future<void> delete(String table, String column, Object value);

  /// Deletes rows where both columns match.
  Future<void> delete2(String table, String c1, Object v1, String c2, Object v2);

  Future<T> transaction<T>(Future<T> Function(TableStore store) action);

  Future<void> close();
}

/// Table definitions. Every child table carries `sale_id`, so deleting a
/// sale is one delete per table.
class Schema {
  Schema._();

  static const int version = 1;

  static const tables = [
    'sales',
    'stands',
    'cruise_lines',
    'plots',
    'plot_trees',
    'prices',
    'contracts',
    'contract_products',
    'checklist_items',
    'tickets',
    'payments',
    'flag_acks',
  ];

  static const List<String> create = [
    '''CREATE TABLE sales (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      owner_name TEXT,
      state_code TEXT,
      county TEXT,
      location TEXT,
      status TEXT,
      log_rule TEXT,
      notes TEXT,
      bid_json TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    '''CREATE TABLE stands (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      name TEXT NOT NULL,
      boundary_json TEXT,
      acres_override REAL,
      notes TEXT,
      sort_order INTEGER
    )''',
    '''CREATE TABLE cruise_lines (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      stand_id TEXT,
      species TEXT NOT NULL,
      product_class TEXT NOT NULL,
      volume REAL NOT NULL,
      unit TEXT NOT NULL,
      trees INTEGER,
      source TEXT,
      note TEXT
    )''',
    '''CREATE TABLE plots (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      stand_id TEXT,
      number INTEGER NOT NULL,
      plot_type TEXT NOT NULL,
      factor REAL NOT NULL,
      latitude REAL,
      longitude REAL,
      recorded_at TEXT NOT NULL,
      notes TEXT
    )''',
    '''CREATE TABLE plot_trees (
      id TEXT PRIMARY KEY,
      plot_id TEXT NOT NULL,
      sale_id TEXT NOT NULL,
      species TEXT NOT NULL,
      product_class TEXT NOT NULL,
      dbh REAL NOT NULL,
      logs REAL NOT NULL,
      count INTEGER NOT NULL
    )''',
    '''CREATE TABLE prices (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      species TEXT NOT NULL,
      product_class TEXT NOT NULL,
      unit TEXT NOT NULL,
      low REAL NOT NULL,
      high REAL NOT NULL,
      source TEXT,
      as_of TEXT
    )''',
    '''CREATE TABLE contracts (
      sale_id TEXT PRIMARY KEY,
      buyer_name TEXT,
      buyer_contact TEXT,
      sale_type TEXT,
      lump_sum_amount REAL,
      signed_on TEXT,
      starts_on TEXT,
      ends_on TEXT,
      payment_terms_days INTEGER,
      bond_amount REAL,
      deposit_amount REAL,
      ticket_book_from TEXT,
      ticket_book_to TEXT,
      notes TEXT
    )''',
    '''CREATE TABLE contract_products (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      species TEXT NOT NULL,
      product_class TEXT NOT NULL,
      unit TEXT NOT NULL,
      price REAL NOT NULL
    )''',
    '''CREATE TABLE checklist_items (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      item_key TEXT NOT NULL,
      section TEXT NOT NULL,
      title TEXT NOT NULL,
      detail TEXT,
      done INTEGER NOT NULL DEFAULT 0,
      note TEXT,
      sort_order INTEGER
    )''',
    '''CREATE TABLE tickets (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      load_ticket_no TEXT,
      mill_ticket_no TEXT,
      date TEXT NOT NULL,
      mill TEXT,
      truck TEXT,
      species TEXT NOT NULL,
      product_class TEXT NOT NULL,
      gross_lbs REAL,
      tare_lbs REAL,
      net_lbs REAL,
      volume REAL,
      unit TEXT NOT NULL,
      rate REAL,
      amount REAL,
      photo_path TEXT,
      ocr_text TEXT,
      entry_mode TEXT,
      note TEXT,
      created_at TEXT NOT NULL
    )''',
    '''CREATE TABLE payments (
      id TEXT PRIMARY KEY,
      sale_id TEXT NOT NULL,
      date TEXT NOT NULL,
      amount REAL NOT NULL,
      reference TEXT,
      note TEXT
    )''',
    '''CREATE TABLE flag_acks (
      sale_id TEXT NOT NULL,
      flag_key TEXT NOT NULL,
      note TEXT,
      at TEXT NOT NULL,
      PRIMARY KEY (sale_id, flag_key)
    )''',
    'CREATE INDEX idx_stands_sale ON stands(sale_id)',
    'CREATE INDEX idx_cruise_sale ON cruise_lines(sale_id)',
    'CREATE INDEX idx_plots_sale ON plots(sale_id)',
    'CREATE INDEX idx_trees_sale ON plot_trees(sale_id)',
    'CREATE INDEX idx_prices_sale ON prices(sale_id)',
    'CREATE INDEX idx_cproducts_sale ON contract_products(sale_id)',
    'CREATE INDEX idx_checklist_sale ON checklist_items(sale_id)',
    'CREATE INDEX idx_tickets_sale ON tickets(sale_id)',
    'CREATE INDEX idx_payments_sale ON payments(sale_id)',
  ];
}

/// [TableStore] on SQLite through sqflite.
class SqliteTableStore implements TableStore {
  SqliteTableStore._(this._db);

  final DatabaseExecutor _db;

  /// Opens (and creates or migrates) the database at [path].
  static Future<SqliteTableStore> open(String path, {DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: Schema.version,
        onCreate: (db, version) async {
          final batch = db.batch();
          for (final sql in Schema.create) {
            batch.execute(sql);
          }
          await batch.commit(noResult: true);
        },
      ),
    );
    return SqliteTableStore._(db);
  }

  @override
  Future<List<Row>> rows(String table, {String? where, Object? equals, String? orderBy}) async {
    final result = await _db.query(
      table,
      where: where == null ? null : '$where = ?',
      whereArgs: where == null ? null : [equals],
      orderBy: orderBy,
    );
    return [for (final r in result) Map<String, Object?>.of(r)];
  }

  @override
  Future<void> upsert(String table, Row row, {String key = 'id'}) async {
    if (table == 'flag_acks') {
      await _db.delete(table, where: 'sale_id = ? AND flag_key = ?', whereArgs: [row['sale_id'], row['flag_key']]);
      await _db.insert(table, row);
      return;
    }
    final updated = await _db.update(table, row, where: '$key = ?', whereArgs: [row[key]]);
    if (updated == 0) await _db.insert(table, row);
  }

  @override
  Future<void> delete(String table, String column, Object value) =>
      _db.delete(table, where: '$column = ?', whereArgs: [value]);

  @override
  Future<void> delete2(String table, String c1, Object v1, String c2, Object v2) =>
      _db.delete(table, where: '$c1 = ? AND $c2 = ?', whereArgs: [v1, v2]);

  @override
  Future<T> transaction<T>(Future<T> Function(TableStore store) action) {
    final db = _db;
    if (db is Database) {
      return db.transaction((txn) => action(SqliteTableStore._(txn)));
    }
    return action(this);
  }

  @override
  Future<void> close() async {
    final db = _db;
    if (db is Database) await db.close();
  }
}

/// [TableStore] in memory, for tests and screenshots.
class MemoryTableStore implements TableStore {
  final Map<String, List<Row>> _tables = {for (final t in Schema.tables) t: []};

  @override
  Future<List<Row>> rows(String table, {String? where, Object? equals, String? orderBy}) async {
    final list = _tables[table]!
        .where((r) => where == null || r[where] == equals)
        .map(Map<String, Object?>.of)
        .toList();
    if (orderBy != null) {
      final parts = orderBy.split(' ');
      final column = parts.first;
      final desc = parts.length > 1 && parts[1].toUpperCase() == 'DESC';
      list.sort((a, b) {
        final x = a[column];
        final y = b[column];
        final c = (x == null || y == null) ? 0 : (x as Comparable).compareTo(y);
        return desc ? -c : c;
      });
    }
    return list;
  }

  @override
  Future<void> upsert(String table, Row row, {String key = 'id'}) async {
    final list = _tables[table]!;
    final index = table == 'flag_acks'
        ? list.indexWhere((r) => r['sale_id'] == row['sale_id'] && r['flag_key'] == row['flag_key'])
        : list.indexWhere((r) => r[key] == row[key]);
    if (index >= 0) {
      list[index] = {...list[index], ...row};
    } else {
      list.add(Map.of(row));
    }
  }

  @override
  Future<void> delete(String table, String column, Object value) async {
    _tables[table]!.removeWhere((r) => r[column] == value);
  }

  @override
  Future<void> delete2(String table, String c1, Object v1, String c2, Object v2) async {
    _tables[table]!.removeWhere((r) => r[c1] == v1 && r[c2] == v2);
  }

  @override
  Future<T> transaction<T>(Future<T> Function(TableStore store) action) => action(this);

  @override
  Future<void> close() async {}
}
