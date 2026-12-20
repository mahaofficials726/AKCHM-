import 'dart:typed_data';

/// Result of [ApiClient.download]: file bytes plus the name the server chose.
class DownloadedFile {
  /// Creates a downloaded file.
  const DownloadedFile({
    required this.bytes,
    required this.filename,
    this.contentType,
  });

  /// File content.
  final Uint8List bytes;

  /// File name from `Content-Disposition` (or the supplied fallback).
  final String filename;

  /// `Content-Type` header, when present.
  final String? contentType;

  /// Extracts the file name from a `Content-Disposition` header value.
  ///
  /// Supports `filename="a.csv"`, `filename=a.csv` and RFC 5987
  /// `filename*=UTF-8''a%20b.csv` (preferred when both are present).
  static String? filenameFromContentDisposition(String? header) {
    if (header == null || header.isEmpty) return null;
    final RegExpMatch? star = RegExp(
      r"filename\*\s*=\s*(?:UTF-8|utf-8)?''([^;]+)",
    ).firstMatch(header);
    if (star != null) {
      final String raw = star.group(1)!.trim();
      try {
        return Uri.decodeComponent(raw);
      } on ArgumentError {
        return raw;
      }
    }
    final RegExpMatch? quoted =
        RegExp(r'filename\s*=\s*"([^"]*)"').firstMatch(header);
    if (quoted != null) return quoted.group(1);
    final RegExpMatch? bare =
        RegExp(r'filename\s*=\s*([^;]+)').firstMatch(header);
    return bare?.group(1)?.trim();
  }
}
