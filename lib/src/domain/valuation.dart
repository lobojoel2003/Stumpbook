import 'catalog.dart';
import 'cruise.dart';
import 'models.dart';

/// The value of one product at the low and high stumpage prices.
class ValueLine {
  const ValueLine({
    required this.product,
    required this.volume,
    required this.unit,
    this.price,
    this.priceIsFallback = false,
    this.converted = false,
  });

  final Product product;

  /// Volume in the price's unit (or the cruise unit if there is no price).
  final double volume;
  final VolumeUnit unit;
  final PriceEntry? price;

  /// True when the price is for a species group rather than the species.
  final bool priceIsFallback;

  /// True when the volume was converted between units with rule-of-thumb
  /// factors to match the price.
  final bool converted;

  double? get low => price == null ? null : volume * price!.low;
  double? get high => price == null ? null : volume * price!.high;
  double? get mid => price == null ? null : volume * price!.mid;
}

/// A value range for the whole sale.
class Valuation {
  const Valuation(this.lines);

  factory Valuation.build(CruiseSummary cruise, List<PriceEntry> prices) {
    final lines = <ValueLine>[];
    for (final pv in cruise.products) {
      final (price, fallback) = findPrice(pv.product, prices);
      if (price == null) {
        lines.add(ValueLine(product: pv.product, volume: pv.volume, unit: pv.unit));
        continue;
      }
      final converted = price.unit != pv.unit;
      lines.add(
        ValueLine(
          product: pv.product,
          volume: pv.volumeIn(price.unit),
          unit: price.unit,
          price: price,
          priceIsFallback: fallback,
          converted: converted,
        ),
      );
    }
    return Valuation(lines);
  }

  final List<ValueLine> lines;

  double get low => lines.fold(0, (a, l) => a + (l.low ?? 0));
  double get high => lines.fold(0, (a, l) => a + (l.high ?? 0));
  double get mid => lines.fold(0, (a, l) => a + (l.mid ?? 0));

  bool get isEmpty => lines.isEmpty;

  List<Product> get unpriced => [
    for (final l in lines)
      if (l.price == null) l.product,
  ];

  bool get anyConverted => lines.any((l) => l.converted);

  /// Finds the price for a product: the species itself, then the mixed
  /// hardwood or softwood group with the same product class.
  static (PriceEntry?, bool) findPrice(Product product, List<PriceEntry> prices) {
    for (final p in prices) {
      if (p.product == product) return (p, false);
    }
    final group = product.species.woodType == WoodType.hardwood ? 'mixed_hardwood' : 'mixed_softwood';
    final fallback = Product(group, product.productClass);
    for (final p in prices) {
      if (p.product == fallback) return (p, true);
    }
    if (product.species.woodType == WoodType.softwood && product.speciesCode != 'pine') {
      final pine = Product('pine', product.productClass);
      for (final p in prices) {
        if (p.product == pine) return (p, true);
      }
    }
    return (null, false);
  }
}
