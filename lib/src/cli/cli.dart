import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;

import '../runtime/automation_keys_config.dart';
import 'commands/generate_command.dart';
import 'commands/validate_command.dart';

Future<int> runAutomationKeysCli(List<String> args) async {
  final parser = ArgParser()
    ..addOption('root', help: 'Project root containing pubspec.yaml (defaults to current working directory).')
    ..addFlag('verbose', abbr: 'v', help: 'Print extra diagnostics (e.g., skipped files).', negatable: false)
    ..addCommand('validate')
    ..addCommand('generate')
    ..addFlag('help', abbr: 'h', negatable: false);

  final results = parser.parse(args);

  if (results['help'] == true || results.command == null) {
    stdout.writeln('automation_keys_gen');
    stdout.writeln('');
    stdout.writeln('Commands:');
    stdout.writeln('  validate   Validate automation key constraints');
    stdout.writeln('  generate   Generate markdown documentation');
    stdout.writeln('');
    stdout.writeln('Options:');
    stdout.writeln('  --root     Project root containing pubspec.yaml');
    stdout.writeln('');
    stdout.writeln('Usage: dart run automation_keys_gen <command> [--root <path>]');
    return 0;
  }

  final root = results['root'] as String?;
  String? rootPath;
  if (root != null && root.trim().isNotEmpty) {
    rootPath = p.normalize(p.absolute(root));
    Directory.current = Directory(rootPath);
  }

  await AutomationKeysConfig.instance.loadFromPubspec(projectRoot: rootPath);

  final verbose = results['verbose'] == true;

  switch (results.command!.name) {
    case 'validate':
      return ValidateCommand(verbose).run();
    case 'generate':
      return GenerateCommand(verbose).run();
    default:
      stderr.writeln('Unknown command: ${results.command!.name}');
      return 64;
  }
}
