import 'dart:math' as math;

import 'catalog.dart';
import 'models.dart';
import 'volume.dart';

/// A volume of one product in one unit.
class ProductVolume {
  const ProductVolume({
    required this.product,
    required this.volume,
    required this.unit,
    this.trees,
    this.samplingErrorPercent,
  });

  final Product product;
  final double volume;
  final VolumeUnit unit;
  final int? trees;

  /// 95% sampling error of the estimate, when it comes from plots.
  final double? samplingErrorPercent;

  /// The volume in another unit, converted with rule-of-thumb factors.
  double volumeIn(VolumeUnit target) => Conversions.convert(volume, unit, target, product.species);
}

/// Per-acre numbers and stand totals from the owner's plots.
class PlotEstimate {
  const PlotEstimate({
    required this.plotCount,
    required this.treeCount,
    required this.basalAreaPerAcre,
    required this.treesPerAcre,
    required this.acres,
    required this.products,
  });

  static const empty = PlotEstimate(
    plotCount: 0,
    treeCount: 0,
    basalAreaPerAcre: 0,
    treesPerAcre: 0,
    acres: 0,
    products: [],
  );

  final int plotCount;
  final int treeCount;
  final double basalAreaPerAcre;
  final double treesPerAcre;
  final double acres;

  /// Stand totals by product.
  final List<ProductVolume> products;

  bool get isEmpty => plotCount == 0;
}

/// Turns plots into per-acre and total volumes.
class PlotCruise {
  PlotCruise._();

  /// The unit plots report a product in: board feet for sawlog products and
  /// cords for pulpwood.
  static VolumeUnit unitFor(ProductClass cls, LogRule rule) {
    switch (cls) {
      case ProductClass.sawtimber:
      case ProductClass.veneer:
      case ProductClass.poles:
        return rule.unit;
      case ProductClass.chipNSaw:
      case ProductClass.pulpwood:
      case ProductClass.other:
        return VolumeUnit.cord;
    }
  }

  /// Trees per acre that one tallied tree stands for.
  static double treesPerAcreFactor(Plot plot, double dbh) {
    switch (plot.type) {
      case PlotType.fixedRadius:
        return plot.factor <= 0 ? 0 : 1 / plot.factor;
      case PlotType.prism:
        final ba = TreeVolume.basalArea(dbh);
        return ba <= 0 ? 0 : plot.factor / ba;
    }
  }

  /// Volume of one tree in the unit returned by [unitFor].
  static double treeVolume(PlotTree tree, LogRule rule) {
    final unit = unitFor(tree.product.productClass, rule);
    if (unit == VolumeUnit.cord) {
      return TreeVolume.cords(dbh: tree.dbh, heightFeet: tree.logs * 16);
    }
    return TreeVolume.boardFeet(dbh: tree.dbh, logs: tree.logs, rule: rule) / 1000;
  }

  /// Per-acre volume by product for a single plot.
  static Map<Product, double> plotPerAcre(Plot plot, LogRule rule) {
    final out = <Product, double>{};
    for (final t in plot.trees) {
      final tpa = treesPerAcreFactor(plot, t.dbh) * t.count;
      out[t.product] = (out[t.product] ?? 0) + tpa * treeVolume(t, rule);
    }
    return out;
  }

  /// Two-sided 95% Student's t for [df] degrees of freedom.
  static double tValue(int df) {
    const table = <int, double>{
      1: 12.706,
      2: 4.303,
      3: 3.182,
      4: 2.776,
      5: 2.571,
      6: 2.447,
      7: 2.365,
      8: 2.306,
      9: 2.262,
      10: 2.228,
      12: 2.179,
      15: 2.131,
      20: 2.086,
      25: 2.060,
      30: 2.042,
      40: 2.021,
      60: 2.000,
      120: 1.980,
    };
    if (df <= 0) return double.infinity;
    if (table.containsKey(df)) return table[df]!;
    final keys = table.keys.toList()..sort();
    for (final k in keys) {
      if (k > df) return table[k]!;
    }
    return 1.96;
  }

  /// Expands plots to the stands they were taken in.
  ///
  /// Plots tagged with a stand are expanded by that stand's acres. Plots not
  /// tagged with a stand are expanded by the acres of all stands that have no
  /// plots of their own.
  static PlotEstimate estimate({required List<Plot> plots, required List<Stand> stands, required LogRule rule}) {
    if (plots.isEmpty) return PlotEstimate.empty;

    final standAcres = {for (final s in stands) s.id: s.acres};
    final groups = <String?, List<Plot>>{};
    for (final p in plots) {
      final key = standAcres.containsKey(p.standId) ? p.standId : null;
      groups.putIfAbsent(key, () => []).add(p);
    }
    final taggedStandIds = groups.keys.whereType<String>().toSet();
    final untaggedAcres = stands.where((s) => !taggedStandIds.contains(s.id)).fold<double>(0, (a, s) => a + s.acres);

    final totals = <Product, double>{};
    final trees = <Product, int>{};
    var totalAcres = 0.0;
    var weightedBa = 0.0;
    var weightedTpa = 0.0;
    final perPlotByProduct = <Product, List<double>>{};
    final allPerPlot = <Map<Product, double>>[];

    for (final entry in groups.entries) {
      final acres = entry.key == null ? untaggedAcres : (standAcres[entry.key] ?? 0);
      final groupPlots = entry.value;
      final n = groupPlots.length;
      final sums = <Product, double>{};
      var ba = 0.0;
      var tpa = 0.0;
      for (final plot in groupPlots) {
        final perAcre = plotPerAcre(plot, rule);
        allPerPlot.add(perAcre);
        perAcre.forEach((k, v) => sums[k] = (sums[k] ?? 0) + v);
        for (final t in plot.trees) {
          final f = treesPerAcreFactor(plot, t.dbh) * t.count;
          tpa += f;
          ba += f * TreeVolume.basalArea(t.dbh);
          trees[t.product] = (trees[t.product] ?? 0) + t.count;
        }
      }
      sums.forEach((k, v) => totals[k] = (totals[k] ?? 0) + v / n * acres);
      totalAcres += acres;
      weightedBa += ba / n * acres;
      weightedTpa += tpa / n * acres;
    }

    // Sampling error across all plots, product by product.
    final products = totals.keys.toList();
    for (final p in products) {
      perPlotByProduct[p] = [for (final m in allPerPlot) m[p] ?? 0];
    }

    final out = <ProductVolume>[];
    for (final p in products) {
      final values = perPlotByProduct[p]!;
      out.add(
        ProductVolume(
          product: p,
          volume: totals[p]!,
          unit: unitFor(p.productClass, rule),
          trees: trees[p],
          samplingErrorPercent: samplingError(values),
        ),
      );
    }
    out.sort((a, b) => a.product.label.compareTo(b.product.label));

    return PlotEstimate(
      plotCount: plots.length,
      treeCount: plots.fold(0, (a, p) => a + p.trees.fold(0, (b, t) => b + t.count)),
      basalAreaPerAcre: totalAcres > 0 ? weightedBa / totalAcres : 0,
      treesPerAcre: totalAcres > 0 ? weightedTpa / totalAcres : 0,
      acres: totalAcres,
      products: out,
    );
  }

  /// 95% sampling error of the mean, as a percent of the mean.
  static double? samplingError(List<double> values) {
    final n = values.length;
    if (n < 2) return null;
    final mean = values.reduce((a, b) => a + b) / n;
    if (mean <= 0) return null;
    final variance = values.fold<double>(0, (a, v) => a + math.pow(v - mean, 2)) / (n - 1);
    final se = math.sqrt(variance) / math.sqrt(n);
    return tValue(n - 1) * se / mean * 100;
  }
}

/// Which volumes Stumpbook compares harvest and value against.
enum CruiseBasis { forester, plots, none }

/// The sale's working volume estimate, by product.
class CruiseSummary {
  const CruiseSummary({required this.basis, required this.products, required this.plotEstimate});

  /// Uses the forester's cruise lines when there are any, otherwise the
  /// owner's plots.
  factory CruiseSummary.build({
    required List<CruiseLine> lines,
    required List<Plot> plots,
    required List<Stand> stands,
    required LogRule rule,
  }) {
    final plotEstimate = PlotCruise.estimate(plots: plots, stands: stands, rule: rule);
    if (lines.isNotEmpty) {
      final byProduct = <Product, ProductVolume>{};
      for (final l in lines) {
        final existing = byProduct[l.product];
        if (existing == null) {
          byProduct[l.product] = ProductVolume(product: l.product, volume: l.volume, unit: l.unit, trees: l.trees);
        } else {
          byProduct[l.product] = ProductVolume(
            product: l.product,
            volume: existing.volume + Conversions.convert(l.volume, l.unit, existing.unit, l.product.species),
            unit: existing.unit,
            trees: (existing.trees == null && l.trees == null) ? null : (existing.trees ?? 0) + (l.trees ?? 0),
          );
        }
      }
      final products = byProduct.values.toList()..sort((a, b) => a.product.label.compareTo(b.product.label));
      return CruiseSummary(basis: CruiseBasis.forester, products: products, plotEstimate: plotEstimate);
    }
    if (!plotEstimate.isEmpty) {
      return CruiseSummary(basis: CruiseBasis.plots, products: plotEstimate.products, plotEstimate: plotEstimate);
    }
    return CruiseSummary(basis: CruiseBasis.none, products: const [], plotEstimate: plotEstimate);
  }

  final CruiseBasis basis;
  final List<ProductVolume> products;
  final PlotEstimate plotEstimate;

  bool get isEmpty => products.isEmpty;

  ProductVolume? forProduct(Product p) {
    for (final v in products) {
      if (v.product == p) return v;
    }
    return null;
  }

  /// Total volume across products in one unit (approximate when units mix).
  double totalIn(VolumeUnit unit) => products.fold(0, (a, p) => a + p.volumeIn(unit));
}
