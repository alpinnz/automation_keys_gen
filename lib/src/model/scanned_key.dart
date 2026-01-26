class ScannedKey {
  final String key;
  final String type;
  final String widgetClass;
  final String filePath;
  final int line;
  final String? description;

  const ScannedKey({
    required this.key,
    required this.type,
    required this.widgetClass,
    required this.filePath,
    required this.line,
    this.description,
  });
}

class SkippedFile {
  final String filePath;
  final String reason;

  const SkippedFile({required this.filePath, required this.reason});
}

class ScanResult {
  final List<ScannedKey> keys;
  final List<String> errors;

  /// Total number of dart files discovered under lib/.
  final int totalFiles;

  /// Files that were discovered but not scanned (excluded/unreadable/parse issues).
  final List<SkippedFile> skippedFiles;

  const ScanResult({
    required this.keys,
    required this.errors,
    this.totalFiles = 0,
    this.skippedFiles = const [],
  });
}
