import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/cruise.dart';
import 'package:stumpbook/src/domain/models.dart';
import 'package:stumpbook/src/domain/valuation.dart';
import 'package:stumpbook/src/domain/volume.dart';

const redOakSaw = Product('red_oak', ProductClass.sawtimber);
const pinePulp = Product('pine', ProductClass.pulpwood);

Stand stand(String id, double acres) => Stand(id: id, saleId: 's', name: id, acresOverride: acres);

Plot plot(int n, List<PlotTree> trees, {PlotType type = PlotType.fixedRadius, double factor = 0.1, String? standId}) =>
    Plot(
      id: 'p$n',
      saleId: 's',
      standId: standId,
      number: n,
      type: type,
      factor: factor,
      recordedAt: DateTime(2026, 3, 1),
      trees: trees,
    );

PlotTree tree(Product p, double dbh, double logs, {int count = 1}) =>
    PlotTree(id: 't$dbh$logs$count', plotId: 'x', product: p, dbh: dbh, logs: logs, count: count);

void main() {
  group('PlotCruise', () {
    test('fixed-radius plot expands by 1 / plot size', () {
      final p = plot(1, [tree(redOakSaw, 16, 2)]);
      expect(PlotCruise.treesPerAcreFactor(p, 16), closeTo(10, 1e-9));
      final perAcre = PlotCruise.plotPerAcre(p, LogRule.doyle);
      final bf = TreeVolume.boardFeet(dbh: 16, logs: 2);
      expect(perAcre[redOakSaw], closeTo(bf * 10 / 1000, 1e-9));
    });

    test('prism plot expands by BAF / basal area', () {
      final p = plot(1, [tree(redOakSaw, 16, 2)], type: PlotType.prism, factor: 10);
      expect(PlotCruise.treesPerAcreFactor(p, 16), closeTo(10 / TreeVolume.basalArea(16), 1e-9));
    });

    test('estimate multiplies the plot mean by stand acres', () {
      final plots = [
        plot(1, [tree(redOakSaw, 16, 2)]),
        plot(2, [tree(redOakSaw, 16, 2), tree(redOakSaw, 16, 2)]),
        plot(3, [tree(pinePulp, 8, 2)]),
      ];
      final est = PlotCruise.estimate(plots: plots, stands: [stand('a', 20)], rule: LogRule.doyle);
      final bf = TreeVolume.boardFeet(dbh: 16, logs: 2);
      // Mean over three plots: (10 + 20 + 0) trees/acre × bf / 3
      final oak = est.products.firstWhere((p) => p.product == redOakSaw);
      expect(oak.unit, VolumeUnit.mbfDoyle);
      expect(oak.volume, closeTo(10 * bf / 1000 * 20, 1e-6));
      expect(oak.trees, 3);
      final pulp = est.products.firstWhere((p) => p.product == pinePulp);
      expect(pulp.unit, VolumeUnit.cord);
      expect(est.plotCount, 3);
      expect(est.treeCount, 4);
      expect(est.treesPerAcre, closeTo(40 / 3, 1e-9));
      expect(est.acres, 20);
      expect(oak.samplingErrorPercent, isNotNull);
    });

    test('plots tagged with a stand use that stand\'s acres', () {
      final plots = [
        plot(1, [tree(redOakSaw, 16, 2)], standId: 'a'),
        plot(2, [tree(redOakSaw, 16, 2)], standId: 'b'),
      ];
      final est = PlotCruise.estimate(plots: plots, stands: [stand('a', 10), stand('b', 30)], rule: LogRule.doyle);
      final bf = TreeVolume.boardFeet(dbh: 16, logs: 2);
      expect(est.products.single.volume, closeTo(10 * bf / 1000 * 40, 1e-6));
      expect(est.acres, 40);
    });

    test('count multiplies a tree', () {
      final one = PlotCruise.plotPerAcre(plot(1, [tree(redOakSaw, 14, 2)]), LogRule.doyle);
      final three = PlotCruise.plotPerAcre(plot(1, [tree(redOakSaw, 14, 2, count: 3)]), LogRule.doyle);
      expect(three[redOakSaw], closeTo(one[redOakSaw]! * 3, 1e-9));
    });

    test('sampling error', () {
      expect(PlotCruise.samplingError([5]), isNull);
      expect(PlotCruise.samplingError([0, 0]), isNull);
      // mean 10, sd 2, se 1, t(3) = 3.182 → 31.8%
      final e = PlotCruise.samplingError([8, 10, 12, 10])!;
      expect(e, closeTo(3.182 * (1.632993 / 2) / 10 * 100, 0.1));
    });

    test('t value table', () {
      expect(PlotCruise.tValue(1), closeTo(12.706, 1e-3));
      expect(PlotCruise.tValue(11), closeTo(2.179, 1e-3));
      expect(PlotCruise.tValue(500), 1.96);
    });
  });

  group('CruiseSummary', () {
    CruiseLine line(Product p, double v, VolumeUnit u) =>
        CruiseLine(id: '${p.key}$v', saleId: 's', product: p, volume: v, unit: u);

    test('prefers the forester\'s cruise over plots', () {
      final summary = CruiseSummary.build(
        lines: [line(redOakSaw, 40, VolumeUnit.mbfDoyle)],
        plots: [
          plot(1, [tree(redOakSaw, 16, 2)]),
        ],
        stands: [stand('a', 10)],
        rule: LogRule.doyle,
      );
      expect(summary.basis, CruiseBasis.forester);
      expect(summary.products.single.volume, 40);
      expect(summary.plotEstimate.isEmpty, isFalse);
    });

    test('combines lines for the same product', () {
      final summary = CruiseSummary.build(
        lines: [line(pinePulp, 100, VolumeUnit.ton), line(pinePulp, 10, VolumeUnit.cord)],
        plots: const [],
        stands: const [],
        rule: LogRule.doyle,
      );
      expect(summary.products.single.volume, closeTo(126.5, 1e-9));
      expect(summary.products.single.unit, VolumeUnit.ton);
    });

    test('falls back to plots, then to nothing', () {
      final fromPlots = CruiseSummary.build(
        lines: const [],
        plots: [
          plot(1, [tree(redOakSaw, 16, 2)]),
        ],
        stands: [stand('a', 10)],
        rule: LogRule.doyle,
      );
      expect(fromPlots.basis, CruiseBasis.plots);
      final none = CruiseSummary.build(lines: const [], plots: const [], stands: const [], rule: LogRule.doyle);
      expect(none.basis, CruiseBasis.none);
      expect(none.isEmpty, isTrue);
    });
  });

  group('Valuation', () {
    PriceEntry price(Product p, VolumeUnit u, double low, double high) =>
        PriceEntry(id: p.key, saleId: 's', product: p, unit: u, low: low, high: high);

    CruiseSummary cruiseOf(List<ProductVolume> products) =>
        CruiseSummary(basis: CruiseBasis.forester, products: products, plotEstimate: PlotEstimate.empty);

    test('multiplies volume by low and high prices', () {
      final v = Valuation.build(
        cruiseOf([const ProductVolume(product: redOakSaw, volume: 40, unit: VolumeUnit.mbfDoyle)]),
        [price(redOakSaw, VolumeUnit.mbfDoyle, 300, 500)],
      );
      expect(v.low, 12000);
      expect(v.high, 20000);
      expect(v.mid, 16000);
      expect(v.unpriced, isEmpty);
      expect(v.anyConverted, isFalse);
    });

    test('converts units to match the price', () {
      final v = Valuation.build(cruiseOf([const ProductVolume(product: pinePulp, volume: 10, unit: VolumeUnit.cord)]), [
        price(pinePulp, VolumeUnit.ton, 10, 10),
      ]);
      expect(v.lines.single.volume, closeTo(26.5, 1e-9));
      expect(v.low, closeTo(265, 1e-9));
      expect(v.anyConverted, isTrue);
    });

    test('falls back to the mixed group price and reports unpriced products', () {
      const whiteOak = Product('white_oak', ProductClass.sawtimber);
      const walnutVeneer = Product('black_walnut', ProductClass.veneer);
      final v = Valuation.build(
        cruiseOf(const [
          ProductVolume(product: whiteOak, volume: 10, unit: VolumeUnit.mbfDoyle),
          ProductVolume(product: walnutVeneer, volume: 1, unit: VolumeUnit.mbfDoyle),
        ]),
        [price(const Product('mixed_hardwood', ProductClass.sawtimber), VolumeUnit.mbfDoyle, 100, 200)],
      );
      expect(v.lines.first.priceIsFallback, isTrue);
      expect(v.low, 1000);
      expect(v.unpriced, [walnutVeneer]);
    });
  });
}
