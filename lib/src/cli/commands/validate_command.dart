import 'dart:io';

import '../../scan/source_scanner.dart';

class ValidateCommand {
  final bool verbose;

  ValidateCommand([this.verbose = false]);

  Future<int> run() async {
    final scanner = SourceScanner();
    final result = await scanner.scan();

    if (verbose && result.skippedFiles.isNotEmpty) {
      stdout.writeln('Scan notes (${result.skippedFiles.length}):');
      for (final s in result.skippedFiles) {
        stdout.writeln('- ${s.filePath}: ${s.reason}');
      }
    }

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
