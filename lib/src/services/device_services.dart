import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/geo.dart';

/// Thrown with a message the owner can act on.
class DeviceException implements Exception {
  const DeviceException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Camera, files, location and sharing.
///
/// Kept behind one class so screens can be tested with a fake.
class DeviceServices {
  const DeviceServices();

  /// Takes a photo (or picks one) and copies it into the app's own folder.
  Future<String?> captureTicketPhoto({required bool fromCamera}) async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 2400,
      imageQuality: 85,
    );
    if (image == null) return null;
    final dir = await ticketPhotoDirectory();
    final name =
        'ticket_${DateTime.now().millisecondsSinceEpoch}${p.extension(image.path).isEmpty ? '.jpg' : p.extension(image.path)}';
    final dest = p.join(dir.path, name);
    await File(image.path).copy(dest);
    return dest;
  }

  Future<Directory> ticketPhotoDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'tickets'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> deletePhoto(String? path) async {
    if (path == null) return;
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  /// The phone's position, asking for permission if needed.
  Future<GeoPoint> currentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const DeviceException('Location is turned off. Turn it on in your phone\'s settings.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const DeviceException('Stumpbook needs location permission to place plots and walk boundaries.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const DeviceException('Location permission is blocked. Allow it for Stumpbook in your phone\'s settings.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 30)),
    );
    return GeoPoint(pos.latitude, pos.longitude);
  }

  /// Lets the owner choose a text file; returns its contents.
  Future<(String name, String content)?> pickTextFile({List<String> extensions = const ['csv', 'txt']}) async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: extensions);
    if (files.isEmpty) return null;
    final file = files.first;
    final bytes = await file.xFile.readAsBytes();
    return (file.name, _decode(bytes));
  }

  static String _decode(List<int> bytes) {
    try {
      return const Utf8Codec().decode(bytes);
    } on FormatException {
      return const Latin1Codec().decode(bytes);
    }
  }

  /// Writes [bytes] to a temporary file and opens the share sheet.
  Future<void> shareFile(List<int> bytes, String fileName, {String? mimeType, String? subject}) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: subject,
      ),
    );
  }
}
