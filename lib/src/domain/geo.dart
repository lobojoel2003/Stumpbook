import 'dart:math' as math;

/// A WGS84 coordinate.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  factory GeoPoint.fromJson(List<dynamic> json) => GeoPoint((json[1] as num).toDouble(), (json[0] as num).toDouble());

  final double latitude;
  final double longitude;

  /// GeoJSON order: longitude, latitude.
  List<double> toJson() => [longitude, latitude];

  @override
  bool operator ==(Object other) => other is GeoPoint && other.latitude == latitude && other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

/// A latitude/longitude bounding box.
class GeoBounds {
  const GeoBounds(this.south, this.west, this.north, this.east);

  final double south;
  final double west;
  final double north;
  final double east;

  GeoPoint get center => GeoPoint((south + north) / 2, (west + east) / 2);

  double get width => east - west;
  double get height => north - south;
}

/// Geodesy on a sphere: accurate to well under one percent at stand scale.
class Geo {
  Geo._();

  static const double earthRadiusMeters = 6378137;
  static const double squareMetersPerAcre = 4046.8564224;
  static const double metersPerFoot = 0.3048;

  static double _rad(double deg) => deg * math.pi / 180;

  /// Area of a simple polygon in square meters.
  ///
  /// Uses the spherical-excess approximation from Chamberlain and Duquette,
  /// "Some algorithms for polygons on a sphere" (JPL, 2007). The ring does
  /// not need to be closed.
  static double areaSquareMeters(List<GeoPoint> ring) {
    if (ring.length < 3) return 0;
    var total = 0.0;
    for (var i = 0; i < ring.length; i++) {
      final p1 = ring[i];
      final p2 = ring[(i + 1) % ring.length];
      total +=
          (_rad(p2.longitude) - _rad(p1.longitude)) * (2 + math.sin(_rad(p1.latitude)) + math.sin(_rad(p2.latitude)));
    }
    return (total * earthRadiusMeters * earthRadiusMeters / 2).abs();
  }

  /// Area of a polygon in acres.
  static double areaAcres(List<GeoPoint> ring) => areaSquareMeters(ring) / squareMetersPerAcre;

  /// Great-circle distance in meters.
  static double distanceMeters(GeoPoint a, GeoPoint b) {
    final dLat = _rad(b.latitude - a.latitude);
    final dLon = _rad(b.longitude - a.longitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
  }

  /// Perimeter of a closed ring in meters.
  static double perimeterMeters(List<GeoPoint> ring) {
    if (ring.length < 2) return 0;
    var total = 0.0;
    for (var i = 0; i < ring.length; i++) {
      total += distanceMeters(ring[i], ring[(i + 1) % ring.length]);
    }
    return total;
  }

  static GeoBounds? bounds(Iterable<GeoPoint> points) {
    if (points.isEmpty) return null;
    var s = 90.0, n = -90.0, w = 180.0, e = -180.0;
    for (final p in points) {
      s = math.min(s, p.latitude);
      n = math.max(n, p.latitude);
      w = math.min(w, p.longitude);
      e = math.max(e, p.longitude);
    }
    return GeoBounds(s, w, n, e);
  }

  /// Area-weighted centroid of a ring (planar approximation, fine for a
  /// stand). Falls back to the vertex average for degenerate rings.
  static GeoPoint? centroid(List<GeoPoint> ring) {
    if (ring.isEmpty) return null;
    if (ring.length < 3) {
      final lat = ring.map((p) => p.latitude).reduce((a, b) => a + b);
      final lon = ring.map((p) => p.longitude).reduce((a, b) => a + b);
      return GeoPoint(lat / ring.length, lon / ring.length);
    }
    var a = 0.0, cx = 0.0, cy = 0.0;
    for (var i = 0; i < ring.length; i++) {
      final p = ring[i];
      final q = ring[(i + 1) % ring.length];
      final cross = p.longitude * q.latitude - q.longitude * p.latitude;
      a += cross;
      cx += (p.longitude + q.longitude) * cross;
      cy += (p.latitude + q.latitude) * cross;
    }
    if (a.abs() < 1e-15) {
      return centroid(ring.take(2).toList());
    }
    a /= 2;
    return GeoPoint(cy / (6 * a), cx / (6 * a));
  }

  /// Whether any two non-adjacent edges of the ring cross each other.
  ///
  /// A self-crossing boundary (a "bow tie") gives a wrong acreage, so the
  /// map editor warns about it.
  static bool isSelfIntersecting(List<GeoPoint> ring) {
    final n = ring.length;
    if (n < 4) return false;
    for (var i = 0; i < n; i++) {
      final a1 = ring[i];
      final a2 = ring[(i + 1) % n];
      for (var j = i + 1; j < n; j++) {
        if ((j - i).abs() <= 1 || (i == 0 && j == n - 1)) continue;
        final b1 = ring[j];
        final b2 = ring[(j + 1) % n];
        if (_segmentsCross(a1, a2, b1, b2)) return true;
      }
    }
    return false;
  }

  static double _orient(GeoPoint a, GeoPoint b, GeoPoint c) =>
      (b.longitude - a.longitude) * (c.latitude - a.latitude) - (b.latitude - a.latitude) * (c.longitude - a.longitude);

  static bool _segmentsCross(GeoPoint p1, GeoPoint p2, GeoPoint q1, GeoPoint q2) {
    final d1 = _orient(q1, q2, p1);
    final d2 = _orient(q1, q2, p2);
    final d3 = _orient(p1, p2, q1);
    final d4 = _orient(p1, p2, q2);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }
}
