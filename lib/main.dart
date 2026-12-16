// Stumpbook — a timber sale guide and load-ticket checker for woodland owners.
// Copyright (C) 2026 Joel Stain Lobo
//
// This program is free software: you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by the Free
// Software Foundation, either version 3 of the License, or (at your option)
// any later version. See LICENSE.

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'src/app.dart';
import 'src/data/repository.dart';
import 'src/data/table_store.dart';
import 'src/services/device_services.dart';
import 'src/services/exports.dart';
import 'src/services/ocr_service.dart';
import 'src/state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SqliteTableStore.open(p.join(await getDatabasesPath(), 'stumpbook.db'));
  final info = await PackageInfo.fromPlatform();
  final state = AppState(Repository(store));
  final services = AppServices(
    device: const DeviceServices(),
    ocr: OcrService.platform(),
    loadFonts: loadPdfFonts,
    appVersion: '${info.version} (${info.buildNumber})',
    mapsSupported: Platform.isAndroid || Platform.isIOS,
  );
  runApp(StumpbookApp(state: state, services: services));
  await state.load();
}
