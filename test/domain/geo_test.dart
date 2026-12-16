import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/domain/geo.dart';

/// A square of [side] meters centered on [lat], [lon].
List<GeoPoint> square(double lat, double lon, double side) {
  const r = Geo.earthRadiusMeters;
  final dLat = side / r * 180 / math.pi;
  final dLon = side / (r * math.cos(lat * math.pi / 180)) * 180 / math.pi;
  return [
    GeoPoint(lat - dLat / 2, lon - dLon / 2),
    GeoPoint(lat - dLat / 2, lon + dLon / 2),
    GeoPoint(lat + dLat / 2, lon + dLon / 2),
    GeoPoint(lat + dLat / 2, lon - dLon / 2),
  ];
}

void main() {
  group('Geo.areaAcres', () {
    test('a quarter-mile square is 40 acres', () {
      // 1/4 mile = 402.336 m; 40 acres = 161,874 m².
      final ring = square(40.8, -77.86, 402.336);
      expect(Geo.areaAcres(ring), closeTo(40, 0.2));
    });

    test('winding direction does not matter', () {
      final ring = square(33.5, -86.8, 300);
      expect(Geo.areaSquareMeters(ring.reversed.toList()), closeTo(Geo.areaSquareMeters(ring), 1e-6));
    });

    test('fewer than three points has no area', () {
      expect(Geo.areaAcres(const [GeoPoint(1, 1), GeoPoint(2, 2)]), 0);
    });

    test('closed rings give the same area as open ones', () {
      final ring = square(45, -93, 500);
      final closed = [...ring, ring.first];
      expect(Geo.areaSquareMeters(closed), closeTo(Geo.areaSquareMeters(ring), 1e-6));
    });
  });

  test('distance of one degree of latitude', () {
    final d = Geo.distanceMeters(const GeoPoint(40, -80), const GeoPoint(41, -80));
    expect(d, closeTo(111319, 50));
  });

  test('perimeter of a square', () {
    final ring = square(40, -80, 1000);
    expect(Geo.perimeterMeters(ring), closeTo(4000, 5));
  });

  test('centroid of a square is its center', () {
    final ring = square(40, -80, 1000);
    final c = Geo.centroid(ring)!;
    expect(c.latitude, closeTo(40, 1e-6));
    expect(c.longitude, closeTo(-80, 1e-6));
  });

  test('bounds', () {
    final b = Geo.bounds(const [GeoPoint(1, 2), GeoPoint(-1, 5), GeoPoint(0, 3)])!;
    expect(b.south, -1);
    expect(b.north, 1);
    expect(b.west, 2);
    expect(b.east, 5);
    expect(Geo.bounds(const []), isNull);
  });

  test('detects a bow-tie boundary', () {
    const bowTie = [GeoPoint(0, 0), GeoPoint(1, 1), GeoPoint(0, 1), GeoPoint(1, 0)];
    expect(Geo.isSelfIntersecting(bowTie), isTrue);
    expect(Geo.isSelfIntersecting(square(10, 10, 100)), isFalse);
  });

  test('GeoPoint JSON uses longitude first', () {
    const p = GeoPoint(40.5, -77.25);
    expect(p.toJson(), [-77.25, 40.5]);
    expect(GeoPoint.fromJson(p.toJson()), p);
  });
}
