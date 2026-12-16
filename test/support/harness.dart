import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stumpbook/src/app.dart';
import 'package:stumpbook/src/data/repository.dart';
import 'package:stumpbook/src/data/sample_sale.dart';
import 'package:stumpbook/src/data/table_store.dart';
import 'package:stumpbook/src/domain/geo.dart';
import 'package:stumpbook/src/services/device_services.dart';
import 'package:stumpbook/src/services/ocr_service.dart';
import 'package:stumpbook/src/services/pdf/pdf_theme.dart';
import 'package:stumpbook/src/state/app_state.dart';

/// The date every test and screenshot runs as of.
final testToday = DateTime(2026, 12, 16, 9);

/// A device that never touches the platform.
class FakeDevice extends DeviceServices {
  FakeDevice({this.location = const GeoPoint(32.6812, -84.5236)});

  GeoPoint location;
  final shared = <String>[];
  String? nextPhoto;
  (String, String)? nextFile;

  @override
  Future<GeoPoint> currentLocation() async => location;

  @override
  Future<String?> captureTicketPhoto({required bool fromCamera}) async => nextPhoto;

  @override
  Future<void> deletePhoto(String? path) async {}

  @override
  Future<(String, String)?> pickTextFile({List<String> extensions = const ['csv', 'txt']}) async => nextFile;

  @override
  Future<void> shareFile(List<int> bytes, String fileName, {String? mimeType, String? subject}) async {
    shared.add(fileName);
  }
}

/// OCR that returns canned text.
class FakeOcr implements OcrService {
  FakeOcr([this.text]);
  String? text;

  @override
  bool get isAvailable => text != null;

  @override
  Future<String?> recognize(String imagePath) async => text;

  @override
  Future<void> dispose() async {}
}

ByteData _file(String path) => ByteData.sublistView(File(path).readAsBytesSync());

PdfFonts testPdfFonts() => PdfFonts(
  regular: _file('assets/fonts/Inter-Regular.ttf'),
  medium: _file('assets/fonts/Inter-Medium.ttf'),
  bold: _file('assets/fonts/Inter-Bold.ttf'),
  display: _file('assets/fonts/Fraunces-SemiBold.ttf'),
);

class Harness {
  Harness._(this.state, this.services, this.device, this.ocr);

  final AppState state;
  final AppServices services;
  final FakeDevice device;
  final FakeOcr ocr;

  static Future<Harness> create({bool withSample = false}) async {
    final repo = Repository(MemoryTableStore());
    if (withSample) await repo.writeBundle(SampleSale.build(now: testToday));
    final state = AppState(repo, clock: () => testToday);
    await state.load();
    final device = FakeDevice();
    final ocr = FakeOcr();
    final services = AppServices(
      device: device,
      ocr: ocr,
      loadFonts: () async => testPdfFonts(),
      appVersion: '1.0.0 (1)',
      mapsSupported: false,
    );
    return Harness._(state, services, device, ocr);
  }

  Widget app({Widget? home, ThemeMode themeMode = ThemeMode.light}) =>
      StumpbookApp(state: state, services: services, home: home, themeMode: themeMode);

  SaleBundle get sample => state.bundle(SampleSale.saleId)!;
}

/// Loads the app's fonts and Material icons so screenshots show real text.
Future<void> loadRealFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(Future.value(_file(f)));
    }
    await loader.load();
  }

  await family('Inter', [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
  ]);
  await family('Fraunces', ['assets/fonts/Fraunces-SemiBold.ttf', 'assets/fonts/Fraunces-Bold.ttf']);
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final icons = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) await family('MaterialIcons', [icons.path]);
  final roboto = File('$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
  if (roboto.existsSync()) await family('Roboto', [roboto.path]);
}
