// Species, product classes and volume units shared by every part of a sale.
//
// A *product* is a species (or species group) plus a product class, such as
// "Red oak sawtimber" or "Pine pulpwood". The same product key is used by the
// cruise, the price sheet, the contract and every scale ticket, so volumes can
// be compared from the first estimate to the last load.

/// Broad wood type, used for default conversion factors.
enum WoodType { softwood, hardwood }

/// A commercial species or species group.
class Species {
  const Species(this.code, this.name, this.woodType, {this.aliases = const []});

  /// Stable identifier stored in the database.
  final String code;

  /// Display name.
  final String name;

  final WoodType woodType;

  /// Lower-case words that identify this species on tickets and in cruises.
  final List<String> aliases;

  @override
  String toString() => name;
}

/// The catalog of species Stumpbook knows about.
class SpeciesCatalog {
  SpeciesCatalog._();

  static const List<Species> all = [
    Species(
      'pine',
      'Southern yellow pine',
      WoodType.softwood,
      aliases: ['syp', 'pine', 'loblolly', 'shortleaf', 'slash', 'longleaf', 'virginia pine', 'yellow pine'],
    ),
    Species('white_pine', 'Eastern white pine', WoodType.softwood, aliases: ['white pine', 'ewp', 'w pine', 'wp']),
    Species('red_pine', 'Red pine', WoodType.softwood, aliases: ['red pine', 'norway pine', 'rp']),
    Species(
      'spruce_fir',
      'Spruce–fir',
      WoodType.softwood,
      aliases: ['spruce', 'fir', 'balsam', 'spruce-fir', 'spruce fir', 's-f'],
    ),
    Species('hemlock', 'Hemlock', WoodType.softwood, aliases: ['hemlock', 'hem']),
    Species('douglas_fir', 'Douglas-fir', WoodType.softwood, aliases: ['douglas', 'doug fir', 'douglas-fir', 'df']),
    Species('ponderosa', 'Ponderosa pine', WoodType.softwood, aliases: ['ponderosa', 'pp', 'ponderosa pine']),
    Species('cedar', 'Cedar', WoodType.softwood, aliases: ['cedar', 'red cedar', 'redcedar', 'wrc']),
    Species(
      'red_oak',
      'Red oak',
      WoodType.hardwood,
      aliases: ['red oak', 'ro', 'northern red oak', 'black oak', 'scarlet oak'],
    ),
    Species('white_oak', 'White oak', WoodType.hardwood, aliases: ['white oak', 'wo', 'chestnut oak', 'bur oak']),
    Species('hard_maple', 'Hard maple', WoodType.hardwood, aliases: ['hard maple', 'sugar maple', 'hm', 'rock maple']),
    Species('soft_maple', 'Soft maple', WoodType.hardwood, aliases: ['soft maple', 'red maple', 'sm']),
    Species('black_cherry', 'Black cherry', WoodType.hardwood, aliases: ['cherry', 'black cherry', 'bc']),
    Species(
      'yellow_poplar',
      'Yellow-poplar',
      WoodType.hardwood,
      aliases: ['poplar', 'yellow poplar', 'yellow-poplar', 'tulip', 'yp'],
    ),
    Species('ash', 'Ash', WoodType.hardwood, aliases: ['ash', 'white ash']),
    Species('black_walnut', 'Black walnut', WoodType.hardwood, aliases: ['walnut', 'black walnut', 'bw']),
    Species('hickory', 'Hickory', WoodType.hardwood, aliases: ['hickory', 'hick', 'pecan']),
    Species('beech', 'Beech', WoodType.hardwood, aliases: ['beech']),
    Species('birch', 'Birch', WoodType.hardwood, aliases: ['birch', 'yellow birch', 'paper birch']),
    Species('aspen', 'Aspen', WoodType.hardwood, aliases: ['aspen', 'popple', 'cottonwood aspen']),
    Species('sweetgum', 'Sweetgum', WoodType.hardwood, aliases: ['sweetgum', 'gum', 'sweet gum']),
    Species('cottonwood', 'Cottonwood', WoodType.hardwood, aliases: ['cottonwood', 'cw']),
    Species(
      'mixed_hardwood',
      'Mixed hardwood',
      WoodType.hardwood,
      aliases: ['hardwood', 'mixed hardwood', 'mixed hdwd', 'hdwd', 'hw', 'misc hardwood'],
    ),
    Species(
      'mixed_softwood',
      'Mixed softwood',
      WoodType.softwood,
      aliases: ['softwood', 'mixed softwood', 'sw', 'conifer'],
    ),
  ];

  static final Map<String, Species> _byCode = {for (final s in all) s.code: s};

  /// Returns the species for [code], falling back to mixed hardwood.
  static Species byCode(String code) => _byCode[code] ?? _byCode['mixed_hardwood']!;

  static bool isKnown(String code) => _byCode.containsKey(code);

  /// Matches free text (from a ticket or a cruise file) to a species.
  ///
  /// Longer aliases win, so "white pine" matches white pine and not
  /// southern yellow pine.
  static Species? match(String text) {
    final t = ' ${text.toLowerCase().replaceAll(RegExp(r'[^a-z\- ]'), ' ')} '.replaceAll(RegExp(r'\s+'), ' ');
    Species? best;
    var bestLength = 0;
    for (final s in all) {
      for (final alias in [s.name.toLowerCase(), ...s.aliases]) {
        if (alias.length <= bestLength) continue;
        if (t.contains(' $alias ')) {
          best = s;
          bestLength = alias.length;
        }
      }
    }
    return best;
  }
}

/// What the logs are cut into.
enum ProductClass {
  sawtimber('sawtimber', 'Sawtimber'),
  chipNSaw('chip_n_saw', 'Chip-n-saw'),
  pulpwood('pulpwood', 'Pulpwood'),
  veneer('veneer', 'Veneer'),
  poles('poles', 'Poles & piling'),
  other('other', 'Other');

  const ProductClass(this.key, this.label);

  final String key;
  final String label;

  static ProductClass fromKey(String key) =>
      ProductClass.values.firstWhere((p) => p.key == key, orElse: () => ProductClass.other);

  /// Matches free text such as "Pine pulp" or "CNS" to a product class.
  static ProductClass? match(String text) {
    final t = text.toLowerCase();
    if (RegExp(r'chip[\s\-]*(n|and|&)?[\s\-]*saw|\bcns\b|\bc-n-s\b').hasMatch(t)) {
      return ProductClass.chipNSaw;
    }
    if (RegExp(r'pulp|\bpw\b|chip|fiber|fibre|bolt').hasMatch(t)) {
      return ProductClass.pulpwood;
    }
    if (RegExp(r'veneer').hasMatch(t)) return ProductClass.veneer;
    if (RegExp(r'\bpoles?\b|piling').hasMatch(t)) return ProductClass.poles;
    if (RegExp(r'saw|log|grade|lumber|\bst\b|timber').hasMatch(t)) {
      return ProductClass.sawtimber;
    }
    return null;
  }
}

/// A species and a product class.
class Product {
  const Product(this.speciesCode, this.productClass);

  factory Product.fromKey(String key) {
    final parts = key.split(':');
    return Product(parts.first, ProductClass.fromKey(parts.length > 1 ? parts[1] : 'other'));
  }

  final String speciesCode;
  final ProductClass productClass;

  Species get species => SpeciesCatalog.byCode(speciesCode);

  String get key => '$speciesCode:${productClass.key}';

  String get label {
    final name = species.name;
    final cls = productClass.label.toLowerCase();
    return '$name $cls';
  }

  @override
  bool operator ==(Object other) =>
      other is Product && other.speciesCode == speciesCode && other.productClass == productClass;

  @override
  int get hashCode => Object.hash(speciesCode, productClass);

  @override
  String toString() => label;
}

/// Units that timber is measured and sold in.
enum VolumeUnit {
  ton('ton', 'tons', 'ton'),
  mbfDoyle('mbf_doyle', 'MBF Doyle', 'MBF'),
  mbfScribner('mbf_scribner', 'MBF Scribner', 'MBF'),
  mbfInternational('mbf_international', 'MBF International ¼″', 'MBF'),
  cord('cord', 'cords', 'cord');

  const VolumeUnit(this.key, this.label, this.short);

  final String key;
  final String label;

  /// Short label used after a price, as in "$28/ton".
  final String short;

  bool get isBoardFeet => this == mbfDoyle || this == mbfScribner || this == mbfInternational;

  static VolumeUnit fromKey(String key) =>
      VolumeUnit.values.firstWhere((u) => u.key == key, orElse: () => VolumeUnit.ton);

  /// Matches unit text from a file or ticket. Returns the unit and a factor
  /// that converts the value as written into that unit (board feet → MBF).
  static (VolumeUnit, double)? match(String text, {VolumeUnit? defaultRule}) {
    final t = text.toLowerCase().trim();
    if (t.isEmpty) return null;
    if (RegExp(r'\btons?\b|\bt\b|tonnes?|\bgt\b').hasMatch(t)) {
      return (VolumeUnit.ton, 1);
    }
    if (RegExp(r'cords?|\bcd\b|\bcds\b').hasMatch(t)) {
      return (VolumeUnit.cord, 1);
    }
    final isMbf = RegExp(r'mbf|\bm\b|thousand').hasMatch(t);
    final isBf = !isMbf && RegExp(r'\bbf\b|board\s*f(ee)?t|\bfbm\b').hasMatch(t);
    if (isMbf || isBf || RegExp(r'doyle|scribner|international|intl').hasMatch(t)) {
      VolumeUnit rule;
      if (t.contains('doyle')) {
        rule = VolumeUnit.mbfDoyle;
      } else if (t.contains('scrib')) {
        rule = VolumeUnit.mbfScribner;
      } else if (t.contains('int')) {
        rule = VolumeUnit.mbfInternational;
      } else {
        rule = defaultRule ?? VolumeUnit.mbfDoyle;
      }
      return (rule, isBf ? 0.001 : 1);
    }
    return null;
  }
}

/// Log rules for board-foot volume.
enum LogRule {
  doyle('doyle', 'Doyle', VolumeUnit.mbfDoyle),
  scribner('scribner', 'Scribner', VolumeUnit.mbfScribner),
  international('international', 'International ¼″', VolumeUnit.mbfInternational);

  const LogRule(this.key, this.label, this.unit);

  final String key;
  final String label;

  /// The MBF unit that matches this rule.
  final VolumeUnit unit;

  static LogRule fromKey(String key) => LogRule.values.firstWhere((r) => r.key == key, orElse: () => LogRule.doyle);
}
