import 'package:flutter/foundation.dart';

import '../data/backup.dart';
import '../data/repository.dart';
import '../data/sample_sale.dart';
import '../domain/models.dart';
import '../services/device_services.dart';
import '../services/ocr_service.dart';
import '../services/pdf/pdf_theme.dart';

/// Platform services the screens use, swappable in tests.
class AppServices {
  AppServices({
    required this.device,
    required this.ocr,
    required this.loadFonts,
    this.appVersion = '',
    this.mapsSupported = true,
  });

  final DeviceServices device;
  final OcrService ocr;
  final Future<PdfFonts> Function() loadFonts;
  final String appVersion;

  /// Whether the MapLibre map can run (Android and iOS).
  final bool mapsSupported;

  PdfFonts? _fonts;
  Future<PdfFonts> fonts() async => _fonts ??= await loadFonts();
}

/// All sales, loaded into memory, and every change to them.
///
/// A woodland owner has a handful of sales at most, so the whole database is
/// small enough to keep in memory and recompute after every change.
class AppState extends ChangeNotifier {
  AppState(this.repo, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  final Repository repo;
  final DateTime Function() clock;

  List<SaleBundle> _bundles = const [];
  bool _loaded = false;
  Object? _error;

  bool get loaded => _loaded;
  Object? get error => _error;
  List<SaleBundle> get bundles => _bundles;

  SaleBundle? bundle(String saleId) {
    for (final b in _bundles) {
      if (b.sale.id == saleId) return b;
    }
    return null;
  }

  Future<void> load() async {
    try {
      _bundles = await repo.loadAll(asOf: clock());
      _error = null;
    } catch (e) {
      _error = e;
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _reload(String saleId) async {
    final fresh = await repo.loadSale(saleId, asOf: clock());
    final list = [..._bundles.where((b) => b.sale.id != saleId)];
    if (fresh != null) list.add(fresh);
    list.sort((a, b) => b.sale.updatedAt.compareTo(a.sale.updatedAt));
    _bundles = list;
    notifyListeners();
  }

  /// Runs [action] against the repository, then reloads the sale.
  Future<void> update(String saleId, Future<void> Function(Repository repo) action) async {
    await action(repo);
    await _reload(saleId);
  }

  Future<String> createSale({
    required String name,
    String ownerName = '',
    String stateCode = '',
    String county = '',
  }) async {
    final sale = await repo.createSale(name: name, ownerName: ownerName, stateCode: stateCode, county: county);
    await _reload(sale.id);
    return sale.id;
  }

  /// Adds the worked example sale, dated so the harvest is in progress today.
  Future<String> addSampleSale() async {
    await repo.writeBundle(SampleSale.build(now: clock()));
    await _reload(SampleSale.saleId);
    return SampleSale.saleId;
  }

  Future<void> saveSale(Sale sale) => update(sale.id, (r) => r.saveSale(sale));

  Future<void> deleteSale(String saleId, {DeviceServices? device}) async {
    final b = bundle(saleId);
    await repo.deleteSale(saleId);
    if (device != null && b != null) {
      for (final t in b.tickets) {
        try {
          await device.deletePhoto(t.photoPath);
        } catch (_) {
          // A missing photo is not worth failing the delete for.
        }
      }
    }
    _bundles = [..._bundles.where((x) => x.sale.id != saleId)];
    notifyListeners();
  }

  String exportBackup({String appVersion = ''}) => Backup.encode(_bundles, appVersion: appVersion, at: clock());

  Future<int> restoreBackup(String json) async {
    final count = await Backup.restore(repo, json);
    await load();
    return count;
  }
}
