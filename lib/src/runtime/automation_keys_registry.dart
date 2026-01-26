import 'dart:convert';

/// Runtime-only registry populated exclusively by [AutomationKeyHelper].
class AutomationKeysRegistry {
  AutomationKeysRegistry._();

  static final AutomationKeysRegistry instance = AutomationKeysRegistry._();

  final Map<String, AutomationKeyRecord> _recordsByKey = {};

  Iterable<AutomationKeyRecord> get records => _recordsByKey.values;

  void clear() => _recordsByKey.clear();

  void register({
    required String key,
    required String type,
    required String widgetClass,
    String? filePath,
    int? line,
  }) {
    _recordsByKey.putIfAbsent(
      key,
      () => AutomationKeyRecord(
        key: key,
        type: type,
        widgetClass: widgetClass,
        filePath: filePath,
        line: line,
      ),
    );
  }

  String toJsonSnapshot() {
    final list = records.toList()..sort((a, b) => a.key.compareTo(b.key));
    return jsonEncode(list.map((e) => e.toJson()).toList());
  }
}

class AutomationKeyRecord {
  final String key;
  final String type;
  final String widgetClass;
  final String? filePath;
  final int? line;

  const AutomationKeyRecord({
    required this.key,
    required this.type,
    required this.widgetClass,
    this.filePath,
    this.line,
  });

  Map<String, Object?> toJson() => {
        'key': key,
        'type': type,
        'widgetClass': widgetClass,
        'filePath': filePath,
        'line': line,
      };
}
