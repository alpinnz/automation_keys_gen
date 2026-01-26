import 'dart:io';

import 'package:automation_keys_gen/src/cli/cli.dart';

Future<void> main(List<String> args) async {
  final code = await runAutomationKeysCli(args);
  exit(code);
}
