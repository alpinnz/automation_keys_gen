import 'dart:io';

import '../../generate/errors_markdown_writer.dart';
import '../../generate/markdown_writer.dart';
import '../../scan/source_scanner.dart';

class GenerateCommand {
  final bool verbose;

  GenerateCommand([this.verbose = false]);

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
      // Write audit-friendly error report.
      await ErrorsMarkdownWriter().write(errors: result.errors);

      for (final e in result.errors) {
        stderr.writeln(e);
      }
      return 1;
    }

    // If previously generated error report exists, remove it to avoid confusion.
    final staleErrors = File('automation_keys_errors.gen.md');
    if (staleErrors.existsSync()) {
      staleErrors.deleteSync();
    }

    await MarkdownWriter().write(result);

    stdout.writeln('Generated (${result.keys.length} keys)');
    return 0;
  }
}
