import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Reads text from a photo, on the device.
abstract class OcrService {
  /// Whether text recognition works on this platform.
  bool get isAvailable;

  /// Returns the text in the image, line by line, or null if it could not be
  /// read.
  Future<String?> recognize(String imagePath);

  Future<void> dispose();

  /// ML Kit on Android and iOS; nothing elsewhere.
  factory OcrService.platform() {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      return MlKitOcrService();
    }
    return const UnavailableOcrService();
  }
}

/// Google ML Kit text recognition. Runs fully on the phone: the photo never
/// leaves the device.
class MlKitOcrService implements OcrService {
  TextRecognizer? _recognizer;

  @override
  bool get isAvailable => true;

  @override
  Future<String?> recognize(String imagePath) async {
    final recognizer = _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
    final result = await recognizer.processImage(InputImage.fromFilePath(imagePath));
    // Rebuild the text in reading order: blocks top to bottom, and lines in
    // a block top to bottom, so labels stay next to their values.
    final lines = <(double, double, String)>[];
    for (final block in result.blocks) {
      for (final line in block.lines) {
        final box = line.boundingBox;
        lines.add((box.top, box.left, line.text));
      }
    }
    if (lines.isEmpty) return result.text.isEmpty ? null : result.text;
    lines.sort((a, b) {
      // Same row if the tops are within a few pixels.
      if ((a.$1 - b.$1).abs() < 12) return a.$2.compareTo(b.$2);
      return a.$1.compareTo(b.$1);
    });
    final out = StringBuffer();
    double? lastTop;
    for (final (top, _, text) in lines) {
      if (lastTop != null) {
        out.write((top - lastTop).abs() < 12 ? '  ' : '\n');
      }
      out.write(text);
      lastTop = top;
    }
    return out.toString();
  }

  @override
  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}

class UnavailableOcrService implements OcrService {
  const UnavailableOcrService();

  @override
  bool get isAvailable => false;

  @override
  Future<String?> recognize(String imagePath) async => null;

  @override
  Future<void> dispose() async {}
}
