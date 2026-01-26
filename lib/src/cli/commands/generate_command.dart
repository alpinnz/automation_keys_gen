import 'dart:io';

import '../../generate/errors_markdown_writer.dart';
import '../../generate/markdown_writer.dart';
import '../../scan/source_scanner.dart';

class GenerateCommand {
  Future<int> run() async {
    final scanner = SourceScanner();
    final result = await scanner.scan();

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
