import 'dart:typed_data';

import 'file_saver_stub.dart'
    if (dart.library.html) 'file_saver_web_impl.dart'
    if (dart.library.io) 'file_saver_io_impl.dart';

/// Saves a generated file. Returns true if it was saved, false if the user
/// cancelled the "Save as" screen.
typedef _SaveFn =
    Future<bool> Function(Uint8List bytes, String filename, String mimeType);

final _SaveFn _delegate = createFileSaver();

/// Cross-platform helper for saving generated files: the browser downloads
/// them; phones open the system "Save as" screen (Downloads by default).
class FileSaver {
  const FileSaver._();

  static Future<bool> saveBytes(
    Uint8List bytes,
    String filename,
    String mimeType,
  ) {
    return _delegate(bytes, filename, mimeType);
  }
}
