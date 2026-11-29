import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Phones: the system "Save as" screen, so the user picks where the file goes
/// (it used to open the share sheet, which can't save to Downloads).
Future<bool> Function(Uint8List, String, String) createFileSaver() {
  return (Uint8List bytes, String filename, String mimeType) async {
    final saved = await FilePicker.saveFile(
      fileName: filename,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: 'Save your data',
    );
    return saved != null;
  };
}
