import 'dart:io';

import '../../scan/source_scanner.dart';

class ValidateCommand {
  Future<int> run() async {
    final scanner = SourceScanner();
    final result = await scanner.scan();

    if (result.errors.isNotEmpty) {
      for (final e in result.errors) {
        stderr.writeln(e);
      }
      return 1;
    }

    stdout.writeln('OK (${result.keys.length} keys)');
    return 0;
  }
}
