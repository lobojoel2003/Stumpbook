import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:stumpbook/src/data/backup.dart';
import 'package:stumpbook/src/data/repository.dart';
import 'package:stumpbook/src/data/sample_sale.dart';
import 'package:stumpbook/src/data/table_store.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/checklist.dart';
import 'package:stumpbook/src/domain/geo.dart';
import 'package:stumpbook/src/domain/harvest_check.dart';
import 'package:stumpbook/src/domain/models.dart';
import 'package:stumpbook/src/domain/stumpage.dart';

void main() {
  sqfliteFfiInit();

  Future<Repository> sqliteRepo() async {
    final store = await SqliteTableStore.open(inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    addTearDown(store.close);
    return Repository(store);
  }

  for (final (name, make) in [('SQLite', sqliteRepo), ('memory', () async => Repository(MemoryTableStore()))]) {
    group('Repository on $name', () {
      test('creates a sale with a checklist and example prices', () async {
        final repo = await make();
        final sale = await repo.createSale(name: 'Back forty', stateCode: 'PA', ownerName: 'Ann');
        expect(sale.logRule, LogRule.doyle);
        final b = (await repo.loadSale(sale.id))!;
        expect(b.sale.name, 'Back forty');
        expect(b.checklist, hasLength(ContractChecklist.template.length));
        expect(b.checklist.first.key, ContractChecklist.template.first.key);
        expect(b.prices, isNotEmpty);
        expect(b.pricesAreExamples, isTrue);
        expect(b.prices.first.source, StumpageReference.exampleSource);
        expect(await repo.sales(), hasLength(1));
      });

      test('saves and reloads every kind of record', () async {
        final repo = await make();
        final sale = await repo.createSale(name: 'Ridge', stateCode: 'GA');
        const pine = Product('pine', ProductClass.pulpwood);
        await repo.saveStand(
          Stand(
            id: 'st',
            saleId: sale.id,
            name: 'North',
            boundary: const [GeoPoint(1, 1), GeoPoint(1, 2), GeoPoint(2, 2)],
          ),
        );
        await repo.saveCruiseLine(
          CruiseLine(id: 'c', saleId: sale.id, product: pine, volume: 100, unit: VolumeUnit.ton),
        );
        await repo.savePlot(
          Plot(
            id: 'p',
            saleId: sale.id,
            number: 1,
            recordedAt: DateTime(2026),
            location: const GeoPoint(40, -80),
            trees: const [
              PlotTree(id: 't1', plotId: 'p', product: pine, dbh: 8, logs: 2),
              PlotTree(id: 't2', plotId: 'p', product: pine, dbh: 10, logs: 2.5, count: 2),
            ],
          ),
        );
        await repo.saveContract(
          Contract(
            saleId: sale.id,
            buyerName: 'Buyer',
            startsOn: DateTime(2026, 1, 5),
            products: [ContractProduct(id: 'cp', saleId: sale.id, product: pine, unit: VolumeUnit.ton, price: 9)],
          ),
        );
        await repo.saveTicket(
          ScaleTicket(
            id: 'tk',
            saleId: sale.id,
            loadTicketNo: '1',
            date: DateTime(2026, 2, 1),
            product: pine,
            netLbs: 50000,
            unit: VolumeUnit.ton,
            createdAt: DateTime(2026, 2, 1),
          ),
        );
        await repo.savePayment(Payment(id: 'pay', saleId: sale.id, date: DateTime(2026, 2, 10), amount: 225));
        await repo.saveAck(FlagAck(saleId: sale.id, flagKey: 'k', note: 'ok', at: DateTime(2026)));
        await repo.saveAck(FlagAck(saleId: sale.id, flagKey: 'k', note: 'updated', at: DateTime(2026)));

        final b = (await repo.loadSale(sale.id))!;
        expect(b.stands.single.boundary, hasLength(3));
        expect(b.cruiseLines.single.volume, 100);
        expect(b.plots.single.trees, hasLength(2));
        expect(b.plots.single.location, const GeoPoint(40, -80));
        expect(b.contract!.products.single.price, 9);
        expect(b.contract!.startsOn, DateTime(2026, 1, 5));
        expect(b.tickets.single.effectiveVolume, 25);
        expect(b.payments.single.amount, 225);
        expect(b.acks.single.note, 'updated');
        expect(b.cruise.products.single.volume, 100);
        final report = b.harvest(DateTime(2026, 3, 1));
        expect(report.payments.earned, 225);
        expect(report.payments.balance, 0);

        // Replacing a plot's trees removes the old ones.
        await repo.savePlot(b.plots.single.copyWith(trees: const []));
        expect((await repo.loadSale(sale.id))!.plots.single.trees, isEmpty);

        await repo.deleteAck(sale.id, 'k');
        await repo.deleteTicket(b.tickets.single);
        await repo.deletePayment(b.payments.single);
        final after = (await repo.loadSale(sale.id))!;
        expect(after.acks, isEmpty);
        expect(after.tickets, isEmpty);
        expect(after.payments, isEmpty);
      });

      test('deleting a sale removes its records', () async {
        final repo = await make();
        final a = await repo.createSale(name: 'A');
        final b = await repo.createSale(name: 'B');
        await repo.deleteSale(a.id);
        expect(await repo.loadSale(a.id), isNull);
        expect((await repo.loadSale(b.id))!.checklist, isNotEmpty);
        expect(await repo.sales(), hasLength(1));
      });

      test('backup round trip of the sample sale', () async {
        final repo = await make();
        final sample = SampleSale.build(now: DateTime(2026, 12, 16));
        final json = Backup.encode([sample], appVersion: '1.0.0', at: DateTime(2026, 12, 16));
        expect(await Backup.restore(repo, json), 1);
        final loaded = (await repo.loadSale(SampleSale.saleId))!;
        expect(loaded.tickets, hasLength(sample.tickets.length));
        expect(loaded.plots.map((p) => p.trees.length), sample.plots.map((p) => p.trees.length));
        expect(loaded.contract!.products, hasLength(4));
        expect(loaded.stands.first.boundary, sample.stands.first.boundary);
        expect(loaded.valuation.high, closeTo(sample.valuation.high, 1e-6));
        // Restoring again replaces rather than duplicates.
        await Backup.restore(repo, json);
        expect((await repo.loadSale(SampleSale.saleId))!.tickets, hasLength(sample.tickets.length));
      });
    });
  }

  test('backup rejects other files', () {
    expect(() => Backup.decode('not json'), throwsA(isA<BackupException>()));
    expect(() => Backup.decode('{"format":"other"}'), throwsA(isA<BackupException>()));
    expect(
      () => Backup.decode('{"format":"stumpbook-backup","format_version":99,"sales":[]}'),
      throwsA(predicate((e) => e.toString().contains('newer'))),
    );
  });

  test('the sample sale shows the problems the checker is meant to catch', () {
    final b = SampleSale.build(now: DateTime(2026, 12, 16));
    final r = b.harvest(DateTime(2026, 12, 16));
    final kinds = r.flags.map((f) => f.kind).toSet();
    expect(
      kinds,
      containsAll([FlagKind.missingTicket, FlagKind.priceMismatch, FlagKind.weightMath, FlagKind.paymentBehind]),
    );
    expect(r.flags.firstWhere((f) => f.kind == FlagKind.missingTicket).title, contains('4113'));
    expect(b.acres, greaterThan(40));
    expect(b.valuation.low, greaterThan(0));
    expect(r.tally.where((t) => t.loads > 0), hasLength(4));
  });

  test('suggested contract products come from the cruise and the price sheet', () {
    final b = SampleSale.build(now: DateTime(2026, 12, 16));
    final products = Repository.suggestedProducts(b);
    expect(products, hasLength(4));
    expect(products.every((p) => p.price > 0), isTrue);
  });
}
