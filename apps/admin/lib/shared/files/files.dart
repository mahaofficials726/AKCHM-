import 'dart:typed_data';

import 'package:dmst_core/dmst_core.dart';
import 'package:file_picker/file_picker.dart';

import 'file_save_stub.dart' if (dart.library.js_interop) 'file_save_web.dart';

/// Saves [bytes] through the browser's download flow.
void saveBytes(Uint8List bytes, String filename, {String? mimeType}) =>
    saveBytesImpl(bytes, filename, mimeType);

/// Saves the result of `ApiClient.download` (report exports).
///
/// ```dart
/// final file = await ref.read(apiClientProvider).download(
///   '/admin/reports/members/export', query: {'format': 'xlsx'});
/// saveDownloadedFile(file);
/// ```
void saveDownloadedFile(DownloadedFile file) =>
    saveBytesImpl(file.bytes, file.filename, file.contentType);

/// A file chosen by the user, ready for `ApiClient.upload`.
class PickedUpload {
  /// Creates a picked file.
  const PickedUpload({required this.bytes, required this.name, this.mimeType});

  /// File content.
  final Uint8List bytes;

  /// Original file name.
  final String name;

  /// MIME type guessed from the extension (null when unknown).
  final String? mimeType;

  /// Size in bytes.
  int get size => bytes.length;
}

/// Image types the backend accepts for `/admin/uploads`.
const List<String> imageUploadExtensions = <String>[
  'png',
  'jpg',
  'jpeg',
  'webp',
  'ico',
];

const Map<String, String> _mimeByExtension = <String, String>{
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'webp': 'image/webp',
  'ico': 'image/x-icon',
  'csv': 'text/csv',
  'json': 'application/json',
  'pdf': 'application/pdf',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
};

/// MIME type for a file name, from its extension.
String? mimeTypeForName(String name) {
  final int dot = name.lastIndexOf('.');
  if (dot < 0) return null;
  return _mimeByExtension[name.substring(dot + 1).toLowerCase()];
}

/// Opens the browser file dialog. Returns null when the user cancels.
///
/// ```dart
/// final file = await pickFile(allowedExtensions: imageUploadExtensions);
/// if (file == null) return;
/// final res = await api.upload('/admin/uploads',
///     bytes: file.bytes, filename: file.name, mimeType: file.mimeType,
///     query: {'purpose': 'logo'});
/// ```
Future<PickedUpload?> pickFile({List<String>? allowedExtensions}) async {
  final FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: allowedExtensions == null ? FileType.any : FileType.custom,
    allowedExtensions: allowedExtensions,
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final PlatformFile f = result.files.first;
  final Uint8List? bytes = f.bytes;
  if (bytes == null) return null;
  return PickedUpload(
    bytes: bytes,
    name: f.name,
    mimeType: mimeTypeForName(f.name),
  );
}
