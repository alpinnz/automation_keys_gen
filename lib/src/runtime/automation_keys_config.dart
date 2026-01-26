import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// Internal-only configuration holder.
///
/// - Holds nullable values.
/// - Performs no fallback logic.
/// - Loaded once via [loadFromPubspec] (CLI) or lazily at runtime.
class AutomationKeysConfig {
  AutomationKeysConfig._();

  static final AutomationKeysConfig instance = AutomationKeysConfig._();

  String? appName;

  /// Loads configuration from `pubspec.yaml`.
  ///
  /// If [projectRoot] is provided, it must be a directory path that contains
  /// `pubspec.yaml`.
  Future<void> loadFromPubspec({String? projectRoot}) async {
    final root = projectRoot ?? _findProjectRoot(Directory.current);
    if (root == null) return;

    final pubspecFile = File(p.join(root, 'pubspec.yaml'));
    if (!await pubspecFile.exists()) return;

    final content = await pubspecFile.readAsString();
    final doc = loadYaml(content);

    if (doc is! YamlMap) return;

    // Preferred (new) namespace.
    YamlMap? block = doc['automation_keys_gen'] is YamlMap ? (doc['automation_keys_gen'] as YamlMap) : null;

    // Backwards compatible namespace (old).
    block ??= doc['automation_keys'] is YamlMap ? (doc['automation_keys'] as YamlMap) : null;

    if (block == null) return;

    final value = block['app_name'];
    if (value is! String) return;

    final trimmed = value.trim();
    if (_isValidAppName(trimmed)) {
      appName = trimmed;
    } else {
      // invalid => keep null (fallback handled by mixin)
      appName = null;
    }
  }

  static bool _isValidAppName(String value) {
    if (value.isEmpty) return false;
    if (value != value.toLowerCase()) return false;
    return RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(value);
  }

  static String? _findProjectRoot(Directory start) {
    var dir = start;
    while (true) {
      final pubspec = File(p.join(dir.path, 'pubspec.yaml'));
      if (pubspec.existsSync()) return dir.path;
      final parent = dir.parent;
      if (parent.path == dir.path) return null;
      dir = parent;
    }
  }
}
