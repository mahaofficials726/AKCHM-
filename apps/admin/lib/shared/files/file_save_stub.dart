import 'dart:typed_data';

/// Non-web fallback (unit tests): nothing to save to.
void saveBytesImpl(Uint8List bytes, String filename, String? mimeType) {
  throw UnsupportedError('Saving files is only available in the browser.');
}
