import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class BackupFiles {
  Future<File> _local(String name) async =>
      File('${(await getApplicationSupportDirectory()).path}/$name');

  Future<bool> hasRecovery() async =>
      (await _local('recovery.mywallet')).exists();
  Future<Uint8List> recovery() async =>
      (await _local('recovery.mywallet')).readAsBytes();

  Future<void> saveRecovery(Uint8List bytes) async {
    final dest = await _local('recovery.mywallet');
    final tmp = File('${dest.path}.tmp');
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(dest.path);
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  Future<DateTime?> lastSaved() async {
    final file = await _local('last-backup.txt');
    return await file.exists()
        ? DateTime.tryParse(await file.readAsString())
        : null;
  }

  Future<bool> save(String name, Uint8List bytes, DateTime created) async {
    final path = await FilePicker.platform.saveFile(
      fileName: name,
      bytes: bytes,
    );
    if (path == null) return false;
    await (await _local(
      'last-backup.txt',
    )).writeAsString(created.toIso8601String());
    return true;
  }

  Future<void> share(String name, Uint8List bytes, Rect origin) async {
    final folder = await (await getTemporaryDirectory()).createTemp(
      'wallet_share',
    );
    try {
      final file = await File(
        '${folder.path}/$name',
      ).writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      await folder.delete(recursive: true);
    }
  }

  Future<Uint8List?> pick() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null) return null;
    final file = result.files.single;
    if (file.bytes == null) {
      throw const FormatException('Cannot read this file.');
    }
    return file.bytes;
  }
}
