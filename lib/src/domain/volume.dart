import 'dart:math' as math;

import 'catalog.dart';

/// Standing-tree volume estimates.
///
/// Board-foot volumes use Wiant's (1986) equations for the Mesavage and
/// Girard form class 78 volume tables, adjusted 3% per form-class point.
/// Wiant, H.V. Jr. 1986. Formulas for Mesavage and Girard's volume tables.
/// Northern Journal of Applied Forestry 3(3):124.
///
/// These are the same tables most eastern foresters cruise with, so the
/// owner's own plots can be compared with a professional cruise. They are
/// estimates: a professional cruise of a large or valuable sale is always
/// worth more than plots taken by an owner.
class TreeVolume {
  TreeVolume._();

  /// Basal area of one tree in square feet, from DBH in inches.
  static double basalArea(double dbhInches) => 0.005454154 * dbhInches * dbhInches;

  /// Gross board feet in a standing tree.
  ///
  /// [dbh] is diameter at breast height in inches; [logs] is merchantable
  /// height in 16-foot logs (half logs allowed). Returns 0 for trees below
  /// sawtimber size.
  static double boardFeet({
    required double dbh,
    required double logs,
    LogRule rule = LogRule.doyle,
    int formClass = 78,
  }) {
    if (dbh < 8 || logs <= 0) return 0;
    final l = logs.clamp(0.5, 5.0).toDouble();
    final d = dbh;
    double v;
    switch (rule) {
      case LogRule.international:
        v =
            (-13.35212 + 9.58615 * l + 1.52968 * l * l) +
            (1.79620 - 2.59995 * l - 0.27465 * l * l) * d +
            (0.04482 + 0.45997 * l - 0.00961 * l * l) * d * d;
      case LogRule.scribner:
        v =
            (-22.50365 + 17.53508 * l - 0.59242 * l * l) +
            (3.02988 - 4.34381 * l - 0.02302 * l * l) * d +
            (-0.01969 + 0.51593 * l - 0.02035 * l * l) * d * d;
      case LogRule.doyle:
        v =
            (-29.37337 + 41.51275 * l + 0.55743 * l * l) +
            (2.78043 - 8.77272 * l - 0.04516 * l * l) * d +
            (0.04177 + 0.59042 * l - 0.01578 * l * l) * d * d;
    }
    final formAdjustment = 1 + 0.03 * (formClass - 78);
    return math.max(0, v * formAdjustment);
  }

  /// Approximate merchantable stem volume in cubic feet, outside bark, to a
  /// pulpwood top. [heightFeet] is merchantable height.
  static double cubicFeet({required double dbh, required double heightFeet}) {
    if (dbh < 4 || heightFeet <= 0) return 0;
    const formFactor = 0.42;
    return basalArea(dbh) * heightFeet * formFactor;
  }

  /// Approximate standard cords (128 ft³ stacked, about 85 ft³ of wood and
  /// bark) in a pulpwood tree.
  static double cords({required double dbh, required double heightFeet}) =>
      cubicFeet(dbh: dbh, heightFeet: heightFeet) / cubicFeetPerCord;

  static const double cubicFeetPerCord = 85;

  /// Board feet in a single log by a log rule, from small-end diameter inside
  /// bark (inches) and length (feet). Useful for checking log scale.
  static double logBoardFeet({
    required double smallEndDiameter,
    required double lengthFeet,
    LogRule rule = LogRule.doyle,
  }) {
    final d = smallEndDiameter;
    final l = lengthFeet;
    if (d <= 0 || l <= 0) return 0;
    switch (rule) {
      case LogRule.doyle:
        return math.max(0, math.pow((d - 4) / 4, 2) * l).toDouble();
      case LogRule.scribner:
        return math.max(0, (0.79 * d * d - 2 * d - 4) * l / 16);
      case LogRule.international:
        // Quarter-inch kerf, half-inch taper per 4-foot section.
        var total = 0.0;
        final sections = (l / 4).floor();
        for (var i = 0; i < sections; i++) {
          final di = d + 0.5 * i;
          total += 0.22 * di * di - 0.71 * di;
        }
        final remainder = l - sections * 4;
        if (remainder > 0) {
          final di = d + 0.5 * sections;
          total += (0.22 * di * di - 0.71 * di) * remainder / 4;
        }
        return math.max(0, total * 0.905);
    }
  }
}

/// Approximate conversion factors between weight and volume.
///
/// Mills in much of the South and East buy by weight, while cruises and
/// stumpage reports are often in board feet or cords. These factors are
/// regional rules of thumb for green wood; they are shown in the app as
/// estimates and only used when the cruise and the contract use different
/// units.
class Conversions {
  Conversions._();

  /// Green tons in one standard cord.
  static double tonsPerCord(Species species) {
    if (species.code == 'pine') return 2.65;
    return species.woodType == WoodType.softwood ? 2.4 : 2.9;
  }

  /// Green tons per thousand board feet for sawtimber, by log rule.
  ///
  /// Doyle under-scales small logs, so a thousand board feet Doyle weighs
  /// more than a thousand by Scribner or International.
  static double tonsPerMbf(Species species, VolumeUnit rule) {
    final hard = species.woodType == WoodType.hardwood;
    switch (rule) {
      case VolumeUnit.mbfDoyle:
        return hard ? 9.5 : 8.0;
      case VolumeUnit.mbfScribner:
        return hard ? 8.0 : 7.0;
      case VolumeUnit.mbfInternational:
        return hard ? 7.0 : 6.0;
      case VolumeUnit.ton:
      case VolumeUnit.cord:
        return 1;
    }
  }

  static double _toTons(double value, VolumeUnit unit, Species species) {
    switch (unit) {
      case VolumeUnit.ton:
        return value;
      case VolumeUnit.cord:
        return value * tonsPerCord(species);
      case VolumeUnit.mbfDoyle:
      case VolumeUnit.mbfScribner:
      case VolumeUnit.mbfInternational:
        return value * tonsPerMbf(species, unit);
    }
  }

  static double _fromTons(double tons, VolumeUnit unit, Species species) {
    switch (unit) {
      case VolumeUnit.ton:
        return tons;
      case VolumeUnit.cord:
        return tons / tonsPerCord(species);
      case VolumeUnit.mbfDoyle:
      case VolumeUnit.mbfScribner:
      case VolumeUnit.mbfInternational:
        return tons / tonsPerMbf(species, unit);
    }
  }

  /// Converts [value] from one unit to another for a species.
  ///
  /// Returns the value unchanged when the units match.
  static double convert(double value, VolumeUnit from, VolumeUnit to, Species species) {
    if (from == to) return value;
    return _fromTons(_toTons(value, from, species), to, species);
  }

  /// Whether converting between these units relies on a rule of thumb.
  static bool isApproximate(VolumeUnit from, VolumeUnit to) => from != to;
}
