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

class ScanResult {
  final List<ScannedKey> keys;
  final List<String> errors;

  const ScanResult({required this.keys, required this.errors});
}
