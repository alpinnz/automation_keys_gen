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

  test('SourceScanner scans dart files even when not imported (no reachability requirement)', () async {
    final temp = await Directory.systemTemp.createTemp('ak_scan_unreachable_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('name: x\n');

    final libDir = Directory(p.join(temp.path, 'lib'))..createSync(recursive: true);

    // A.dart is never imported by anything, but scanner should still report it.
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
    expect(result.totalFiles, 1);
  });

  test('SourceScanner records excluded .gen.dart files as skipped (transparent docs)', () async {
    final temp = await Directory.systemTemp.createTemp('ak_scan_gen_exclude_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('name: x\n');

    final libDir = Directory(p.join(temp.path, 'lib'))..createSync(recursive: true);
    await File(p.join(libDir.path, 'a.gen.dart')).writeAsString('// generated\n');

    final prev = Directory.current;
    Directory.current = temp;
    addTearDown(() => Directory.current = prev);

    final result = await SourceScanner().scan();
    expect(result.totalFiles, 1);
    expect(result.skippedFiles.length, 1);
    expect(result.skippedFiles.first.filePath, 'lib/a.gen.dart');
    expect(result.skippedFiles.first.reason, contains('excluded'));
  });

  test('SourceScanner emits screenName variants when screenName getter uses switch expression', () async {
    final temp = await Directory.systemTemp.createTemp('ak_scan_screen_variants_');
    addTearDown(() => temp.deleteSync(recursive: true));

    await File(p.join(temp.path, 'pubspec.yaml')).writeAsString('''
name: x
automation_keys_gen:
  app_name: core
''');

    final libDir = Directory(p.join(temp.path, 'lib'))..createSync(recursive: true);

    await File(p.join(libDir.path, 'm.dart')).writeAsString('''
import 'package:automation_keys_gen/automation_keys_gen.dart';
import 'package:flutter/widgets.dart';

enum T { a, b }

@AutomationKeyDescription('Test modal with screen variants')
class M extends StatelessWidget with AutomationKeyHelper {
  const M({super.key, required this.t});

  final T t;

  @override
  String get moduleName => 'auth';

  @override
  String get featureName => 'verification';

  @override
  String? get screenName {
    return switch (t) {
      T.a => 'issue_a',
      T.b => 'issue_b',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          /// @AutomationKeyDescription: root
          key: pageKey,
        ),
        /// @AutomationKeyDescription: primary
        Text('x', key: textKey('message')),
      ],
    );
  }
}
''');

    final prev = Directory.current;
    Directory.current = temp;
    addTearDown(() => Directory.current = prev);

    final config = AutomationKeysConfig.instance;
    config.appName = null;
    await config.loadFromPubspec(projectRoot: temp.path);

    final result = await SourceScanner().scan();
    expect(result.errors, isEmpty);

    final keys = result.keys.map((k) => k.key).toSet();

    // One pageKey per screen variant
    expect(keys, contains('core_auth_verification_issue_a'));
    expect(keys, contains('core_auth_verification_issue_b'));

    // One widget key per screen variant
    expect(keys, contains('core_auth_verification_issue_a_text_message'));
    expect(keys, contains('core_auth_verification_issue_b_text_message'));
  });
}
