import 'package:flutter_test/flutter_test.dart';
import 'package:stumpbook/src/domain/catalog.dart';
import 'package:stumpbook/src/domain/volume.dart';

void main() {
  group('TreeVolume.boardFeet (Mesavage–Girard FC78)', () {
    // A 12-inch, one-log tree has a top inside-bark diameter of about 9.4
    // inches at form class 78. The tree equations should agree with the
    // log rules applied to that log.
    test('agrees with the log rules for a one-log tree', () {
      final top = 12 * 0.78;
      for (final rule in LogRule.values) {
        final tree = TreeVolume.boardFeet(dbh: 12, logs: 1, rule: rule);
        final log = TreeVolume.logBoardFeet(smallEndDiameter: top, lengthFeet: 16, rule: rule);
        expect(tree, closeTo(log, 3), reason: rule.label);
      }
    });

    test('ranks Doyle < Scribner < International for small sawtimber', () {
      final d = TreeVolume.boardFeet(dbh: 16, logs: 2, rule: LogRule.doyle);
      final s = TreeVolume.boardFeet(dbh: 16, logs: 2, rule: LogRule.scribner);
      final i = TreeVolume.boardFeet(dbh: 16, logs: 2, rule: LogRule.international);
      expect(d, lessThan(s));
      expect(s, lessThan(i));
      expect(d, closeTo(114, 2));
      expect(i, closeTo(177, 2));
    });

    test('grows with diameter and height', () {
      double v(double dbh, double logs) => TreeVolume.boardFeet(dbh: dbh, logs: logs, rule: LogRule.doyle);
      expect(v(18, 2), greaterThan(v(16, 2)));
      expect(v(16, 3), greaterThan(v(16, 2)));
      expect(v(24, 4), greaterThan(v(20, 4)));
    });

    test('adjusts 3% per form-class point', () {
      final fc78 = TreeVolume.boardFeet(dbh: 20, logs: 3, formClass: 78);
      final fc80 = TreeVolume.boardFeet(dbh: 20, logs: 3, formClass: 80);
      expect(fc80 / fc78, closeTo(1.06, 1e-9));
    });

    test('returns zero below sawtimber size or with no logs', () {
      expect(TreeVolume.boardFeet(dbh: 6, logs: 2), 0);
      expect(TreeVolume.boardFeet(dbh: 14, logs: 0), 0);
    });
  });

  group('TreeVolume.logBoardFeet', () {
    test('Doyle 16-foot log at 12 inches is 64 board feet', () {
      expect(TreeVolume.logBoardFeet(smallEndDiameter: 12, lengthFeet: 16), 64);
    });

    test('Scribner formula', () {
      // (0.79·144 − 24 − 4) × 16/16
      expect(
        TreeVolume.logBoardFeet(smallEndDiameter: 12, lengthFeet: 16, rule: LogRule.scribner),
        closeTo(85.76, 0.01),
      );
    });

    test('International ¼ handles partial sections', () {
      final full = TreeVolume.logBoardFeet(smallEndDiameter: 12, lengthFeet: 16, rule: LogRule.international);
      final partial = TreeVolume.logBoardFeet(smallEndDiameter: 12, lengthFeet: 14, rule: LogRule.international);
      expect(full, closeTo(97, 1));
      expect(partial, lessThan(full));
      expect(partial, greaterThan(full * 0.8));
    });
  });

  group('cubic volume and cords', () {
    test('basal area of a 10-inch tree', () {
      expect(TreeVolume.basalArea(10), closeTo(0.5454, 1e-4));
    });

    test('cords are cubic feet over 85', () {
      final cuft = TreeVolume.cubicFeet(dbh: 10, heightFeet: 48);
      expect(TreeVolume.cords(dbh: 10, heightFeet: 48), closeTo(cuft / 85, 1e-12));
      expect(cuft, closeTo(11, 0.5));
    });
  });

  group('Conversions', () {
    final pine = SpeciesCatalog.byCode('pine');
    final oak = SpeciesCatalog.byCode('red_oak');

    test('same unit is unchanged', () {
      expect(Conversions.convert(12.5, VolumeUnit.ton, VolumeUnit.ton, pine), 12.5);
    });

    test('cords to tons for pine', () {
      expect(Conversions.convert(10, VolumeUnit.cord, VolumeUnit.ton, pine), closeTo(26.5, 1e-9));
    });

    test('round trips through tons', () {
      final tons = Conversions.convert(3, VolumeUnit.mbfDoyle, VolumeUnit.ton, oak);
      final back = Conversions.convert(tons, VolumeUnit.ton, VolumeUnit.mbfDoyle, oak);
      expect(back, closeTo(3, 1e-9));
    });

    test('a thousand Doyle weighs more than a thousand International', () {
      expect(
        Conversions.tonsPerMbf(oak, VolumeUnit.mbfDoyle),
        greaterThan(Conversions.tonsPerMbf(oak, VolumeUnit.mbfInternational)),
      );
    });
  });
}
