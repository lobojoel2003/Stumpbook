import 'dart:convert';

import 'repository.dart';

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Whole-database backups as JSON.
///
/// Stumpbook keeps everything on the phone. A backup is the only copy that
/// leaves it, and only when the owner shares it. Ticket photos are not
/// included; their file names are, so a backup restored on the same phone
/// still finds them.
class Backup {
  Backup._();

  static const format = 'stumpbook-backup';
  static const formatVersion = 1;

  static String encode(List<SaleBundle> bundles, {String appVersion = '', DateTime? at}) {
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'format_version': formatVersion,
      'app_version': appVersion,
      'exported_at': (at ?? DateTime.now()).toIso8601String(),
      'sales': [for (final b in bundles) b.toJson()],
    });
  }

  static List<SaleBundle> decode(String json) {
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      throw const BackupException('This is not a Stumpbook backup file.');
    }
    if (data is! Map || data['format'] != format) {
      throw const BackupException('This is not a Stumpbook backup file.');
    }
    final version = (data['format_version'] as num?)?.toInt() ?? 0;
    if (version > formatVersion) {
      throw const BackupException(
        'This backup was made by a newer version of Stumpbook. Update the app to restore it.',
      );
    }
    try {
      return [for (final s in data['sales'] as List) SaleBundle.fromJson(Map<String, dynamic>.from(s as Map))];
    } catch (e) {
      throw BackupException('The backup file is damaged ($e).');
    }
  }

  /// Restores sales, replacing any with the same id. Returns how many.
  static Future<int> restore(Repository repo, String json) async {
    final bundles = decode(json);
    for (final b in bundles) {
      await repo.writeBundle(b);
    }
    return bundles.length;
  }
}
