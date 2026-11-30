// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:io';
import 'dart:typed_data';

import 'keys.dart';

/// [InstallMark] in a file of the app's support directory.
class FileInstallMark implements InstallMark {
  FileInstallMark(this.file);

  final File file;

  @override
  Future<Uint8List?> read() async =>
      await file.exists() ? await file.readAsBytes() : null;

  @override
  Future<void> write(Uint8List value) async {
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    await part.writeAsBytes(value, flush: true);
    await part.rename(file.path);
  }
}
