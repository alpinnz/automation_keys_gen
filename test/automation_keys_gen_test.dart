import 'dart:io';

import 'package:automation_keys_gen/src/runtime/automation_keys_config.dart';
import 'package:automation_keys_gen/src/scan/source_scanner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('AutomationKeysConfig loads valid app_name from pubspec (automation_keys_gen)', () async {
    final temp = await Directory.systemTemp.createTemp('ak_cfg_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('''
name: x
automation_keys_gen:
  app_name: core_app
''');

    final config = AutomationKeysConfig.instance;
    config.appName = null;
    await config.loadFromPubspec(projectRoot: temp.path);

    expect(config.appName, 'core_app');
  });

  test('AutomationKeysConfig loads valid app_name from pubspec (legacy automation_keys)', () async {
    final temp = await Directory.systemTemp.createTemp('ak_cfg_legacy_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('''
name: x
automation_keys:
  app_name: legacy_app
''');

    final config = AutomationKeysConfig.instance;
    config.appName = null;
    await config.loadFromPubspec(projectRoot: temp.path);

    expect(config.appName, 'legacy_app');
  });

  test('AutomationKeysConfig ignores invalid app_name', () async {
    final temp = await Directory.systemTemp.createTemp('ak_cfg_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('''
name: x
automation_keys_gen:
  app_name: Core-App
''');

    final config = AutomationKeysConfig.instance;
    config.appName = null;
    await config.loadFromPubspec(projectRoot: temp.path);

    expect(config.appName, isNull);
  });

  test('SourceScanner reports hardcoded Key(\'x\')', () async {
    final temp = await Directory.systemTemp.createTemp('ak_scan_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('name: x\n');
    final libDir = Directory(p.join(temp.path, 'lib'))..createSync();

    await File(p.join(libDir.path, 'a.dart')).writeAsString('''
import 'package:flutter/widgets.dart';

class A {
  final Key k = const Key('hard');
}
''');

    final prev = Directory.current;
    Directory.current = temp;
    addTearDown(() => Directory.current = prev);

    final result = await SourceScanner().scan();
    expect(result.errors.join('\n'), contains('Hardcoded Key'));
  });

  test('SourceScanner scans nested folders inside lib (recursive)', () async {
    final temp = await Directory.systemTemp.createTemp('ak_scan_nested_lib_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('name: x\n');

    // Create a nested lib structure: lib/features/a/a.dart
    final nestedLibDir = Directory(p.join(temp.path, 'lib', 'features', 'a'))..createSync(recursive: true);

    await File(p.join(nestedLibDir.path, 'a.dart')).writeAsString('''
import 'package:flutter/widgets.dart';

class A {
  final Key k = const Key('hard');
}
''');

    final prev = Directory.current;
    Directory.current = temp;
    addTearDown(() => Directory.current = prev);

    final result = await SourceScanner().scan();
    expect(result.errors.join('\n'), contains('Hardcoded Key'));
  });
}
