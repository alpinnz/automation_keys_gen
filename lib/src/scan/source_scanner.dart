import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;

import '../model/scanned_key.dart';
import '../runtime/automation_keys_config.dart';

/// Scans the workspace `lib/` folder for:
/// - hardcoded Key('...') / ValueKey('...') usage
/// - automation key usage via AutomationKeyHelper's methods (inputKey, buttonKey, etc)
///
/// This scanner is used by both `validate` and `generate`.
class SourceScanner {
  Future<ScanResult> scan() async {
    final projectRoot = _findProjectRoot(Directory.current);

    // Only scan this project's lib/ (recursive).
    final libDir = Directory(p.join(projectRoot, 'lib'));
    if (!libDir.existsSync()) {
      return const ScanResult(keys: [], errors: ['No lib/ directory found.'], totalFiles: 0, skippedFiles: []);
    }

    final dartFiles = libDir
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    final errors = <String>[];
    final keys = <ScannedKey>[];
    final skippedFiles = <SkippedFile>[];
    final seenKeys = <String, List<ScannedKey>>{};

    for (final file in dartFiles) {
      // Store file paths relative to the project root for stable output.
      final relFilePath = p.relative(file.path, from: projectRoot);
      final normalizedRelPath = _normalizeForReport(relFilePath);

      // Exclude generated files (but still report them as skipped for transparency).
      if (file.path.endsWith('.gen.dart')) {
        skippedFiles.add(SkippedFile(filePath: normalizedRelPath, reason: 'excluded: .gen.dart'));
        continue;
      }

      String content;
      try {
        content = await file.readAsString();
      } catch (e) {
        skippedFiles.add(SkippedFile(filePath: normalizedRelPath, reason: 'unreadable: $e'));
        continue;
      }

      final lines = content.split(RegExp(r'\r?\n'));

      final parsed = parseString(content: content, path: file.path, throwIfDiagnostics: false);
      final unit = parsed.unit;
      final lineInfo = parsed.lineInfo;

      // If analyzer produced diagnostics, keep scanning but record it so users can see why
      // some files might not produce keys.
      final diagnostics = parsed.errors;
      if (diagnostics.isNotEmpty) {
        final first = diagnostics.first;
        skippedFiles.add(
          SkippedFile(
            filePath: normalizedRelPath,
            reason: 'analyzer diagnostics: ${first.message} (file still scanned)'.trim(),
          ),
        );
      }

      final visitor = _ScanVisitor(filePath: normalizedRelPath, lineInfo: lineInfo, sourceLines: lines);
      unit.accept(visitor);

      errors.addAll(visitor.errors);

      for (final k in visitor.keys) {
        (seenKeys[k.key] ??= []).add(k);
        keys.add(k);
      }
    }

    // Duplicate keys must fail validation (even if same file/line).
    for (final entry in seenKeys.entries) {
      if (entry.value.length <= 1) continue;
      final bullets = entry.value.map((e) => '  - ${e.filePath}:${e.line}').join('\n');
      errors.add('Duplicate key `${entry.key}`\n$bullets');
    }

    return ScanResult(
      keys: keys..sort((a, b) => a.key.compareTo(b.key)),
      errors: errors,
      totalFiles: dartFiles.length,
      skippedFiles: skippedFiles,
    );
  }

  static String _findProjectRoot(Directory start) {
    var dir = start;
    while (true) {
      if (File(p.join(dir.path, 'pubspec.yaml')).existsSync()) {
        return dir.path;
      }
      final parent = dir.parent;
      if (parent.path == dir.path) return start.path;
      dir = parent;
    }
  }

  static String _normalizeForReport(String filePath) {
    // Keep markdown/report stable across OS by using forward slashes.
    final normalized = p.normalize(filePath);
    return p.posix.normalize(normalized.replaceAll('\\', '/'));
  }
}

class _ScanVisitor extends RecursiveAstVisitor<void> {
  final String filePath;
  final LineInfo lineInfo;
  final List<String> sourceLines;

  final List<String> errors = [];
  final List<ScannedKey> keys = [];

  _ScanVisitor({required this.filePath, required this.lineInfo, required this.sourceLines});

  static const int _maxDescriptionLength = 160;

  String? _readAutomationKeyDocAnnotation(AstNode node) {
    AstNode? cur = node;
    while (cur != null) {
      // Support annotating variables/fields/getters/classes.
      if (cur is VariableDeclarationStatement) {
        final fromMeta = _parseAutomationKeyDocFromMetadata(cur.variables.metadata);
        if (fromMeta != null) return fromMeta;
      }
      if (cur is FieldDeclaration) {
        final fromMeta = _parseAutomationKeyDocFromMetadata(cur.metadata);
        if (fromMeta != null) return fromMeta;
      }
      if (cur is MethodDeclaration) {
        final fromMeta = _parseAutomationKeyDocFromMetadata(cur.metadata);
        if (fromMeta != null) return fromMeta;
      }
      if (cur is ClassDeclaration) {
        final fromMeta = _parseAutomationKeyDocFromMetadata(cur.metadata);
        if (fromMeta != null) return fromMeta;
      }

      cur = cur.parent;
    }

    // Fallback: allow a compact doc-comment directive directly above the key usage.
    // Format: `/// @AutomationKeyDescription: <description>`
    final loc = lineInfo.getLocation(node.offset);
    return _readInlineDescriptionCommentAboveLine(loc.lineNumber);
  }

  String? _readInlineDescriptionCommentAboveLine(int lineNumberOneBased) {
    // lineNumberOneBased is 1-based; sourceLines is 0-based
    final i = lineNumberOneBased - 2; // previous line
    if (i < 0 || i >= sourceLines.length) return null;

    final line = sourceLines[i].trimLeft();
    if (!line.startsWith('///')) return null;

    final content = line.substring(3).trimLeft();

    // Enforced format:
    //   `/// @AutomationKeyDescription: <description>`
    const requiredPrefix = '@automationkeydescription:';
    if (!content.toLowerCase().startsWith(requiredPrefix)) return null;

    final desc = content.substring(requiredPrefix.length).trim();
    if (desc.isEmpty) return null;
    if (desc.contains('|') || desc.contains('\n') || desc.contains('\r')) return null;
    if (desc.length > _maxDescriptionLength) return null;

    return desc;
  }

  String? _parseAutomationKeyDocFromMetadata(NodeList<Annotation>? metadata) {
    if (metadata == null || metadata.isEmpty) return null;

    for (final a in metadata) {
      final name = a.name.name;
      if (name != 'AutomationKeyDescription') continue;

      final args = a.arguments?.arguments;
      if (args == null || args.isEmpty) return null;

      final first = args.first;
      if (first is! StringLiteral || first.stringValue == null) return null;

      final v = first.stringValue!;
      final trimmed = v.trim();
      if (trimmed.isEmpty) return null;

      // Linter rules for stability + markdown safety.
      if (trimmed.contains('\n') || trimmed.contains('\r')) {
        return null;
      }
      if (trimmed.contains('|')) {
        return null;
      }
      if (trimmed.length > _maxDescriptionLength) {
        return null;
      }

      return trimmed;
    }

    return null;
  }

  static const _helperMethodsToType = {
    'inputKey': 'input',
    'buttonKey': 'button',
    'textKey': 'text',
    'iconKey': 'icon',
    'imageKey': 'image',
    'checkboxKey': 'checkbox',
    'radioKey': 'radio',
    'toggleKey': 'toggle',
    'dropdownKey': 'dropdown',
    'containerKey': 'container',
    'bannerKey': 'banner',
    'errorStateKey': 'error_state',
    'formKey': 'form',
    'linkKey': 'link',
    'fabKey': 'fab',
    'listItemKey': 'list_item',
    'listCardKey': 'list_card',
    'dialogKey': 'dialog',
    'bottomSheetKey': 'bottom_sheet',
  };

  static final RegExp _snakeCase = RegExp(r'^[a-z][a-z0-9_]*$');

  static bool _isSnakeCase(String value) => _snakeCase.hasMatch(value);

  static String _validateSnakeCase({required String kind, required String value, required String filePath, required int line, required List<String> errors}) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      errors.add('Invalid $kind (empty) at $filePath:$line');
      return trimmed;
    }
    if (!_isSnakeCase(trimmed)) {
      errors.add('Invalid $kind `$value` (must be lowercase snake_case) at $filePath:$line');
    }
    return trimmed;
  }

  static void _validateStableListId({required String methodName, required String id, required String filePath, required int line, required List<String> errors}) {
    // Heuristics: prevent obvious non-stable IDs.
    // - pure numbers ("0", "1", ...)
    // - common index-like tokens
    final v = id.trim().toLowerCase();
    if (RegExp(r'^\d+$').hasMatch(v)) {
      errors.add('Invalid $methodName(`$id`) (must be a stable business id, not an index) at $filePath:$line');
      return;
    }
    if (v == 'index' || v.endsWith('_index') || v.startsWith('index_') || v.contains('index')) {
      errors.add('Invalid $methodName(`$id`) (looks like an index; must be stable business id) at $filePath:$line');
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    super.visitInstanceCreationExpression(node);

    final typeName = node.constructorName.type.name.lexeme;
    if (typeName == 'Key' || typeName == 'ValueKey') {
      final loc = lineInfo.getLocation(node.offset);
      final firstArg = node.argumentList.arguments.firstOrNull;

      // Contract: no direct Key/ValueKey usage is allowed at all.
      if (firstArg is StringLiteral && firstArg.stringValue != null) {
        errors.add('Hardcoded $typeName(\'${firstArg.stringValue}\') at $filePath:${loc.lineNumber}');
      } else {
        errors.add('Direct $typeName(...) usage is forbidden. Use AutomationKeyHelper only. at $filePath:${loc.lineNumber}');
      }
    }
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final className = node.name.lexeme;

    final module = _readGetterStringLiteral(node, 'moduleName');
    final feature = _readGetterStringLiteral(node, 'featureName');

    // screenName can be dynamic (e.g. switch on enum). Collect all potential literals.
    final screenVariants = _readGetterStringLiteralVariants(node, 'screenName');

    final mixesAutomationHelper = node.withClause?.mixinTypes.any((t) => t.name.lexeme == 'AutomationKeyHelper') ?? false;
    if (mixesAutomationHelper) {
      if (module == null || module.trim().isEmpty) {
        errors.add('Missing moduleName override in $className ($filePath)');
      }
      if (feature == null || feature.trim().isEmpty) {
        errors.add('Missing featureName override in $className ($filePath)');
      }

      // Validate naming when present.
      final classLoc = lineInfo.getLocation(node.offset);
      if (module != null) {
        _validateSnakeCase(kind: 'moduleName', value: module, filePath: filePath, line: classLoc.lineNumber, errors: errors);
      }
      if (feature != null) {
        _validateSnakeCase(kind: 'featureName', value: feature, filePath: filePath, line: classLoc.lineNumber, errors: errors);
      }

      // If screenName has explicit variants, validate each. Otherwise ignore here (validated when emitting keys).
      if (screenVariants != null && screenVariants.isNotEmpty) {
        for (final v in screenVariants) {
          if (v.trim().isEmpty) continue;
          _validateSnakeCase(kind: 'screenName', value: v, filePath: filePath, line: classLoc.lineNumber, errors: errors);
        }
      }
    }

    _withContext(
      className: className,
      moduleName: module,
      featureName: feature,
      screenNames: screenVariants,
      action: () => super.visitClassDeclaration(node),
    );
  }

  String? _currentClassName;
  String? _currentModule;
  String? _currentFeature;

  // Instead of a single screen string, support multiple variants (or null when unknown).
  List<String>? _currentScreens;

  void _withContext({
    required String className,
    required String? moduleName,
    required String? featureName,
    required List<String>? screenNames,
    required void Function() action,
  }) {
    final prevClass = _currentClassName;
    final prevModule = _currentModule;
    final prevFeature = _currentFeature;
    final prevScreens = _currentScreens;

    _currentClassName = className;
    _currentModule = moduleName;
    _currentFeature = featureName;
    _currentScreens = screenNames;

    try {
      action();
    } finally {
      _currentClassName = prevClass;
      _currentModule = prevModule;
      _currentFeature = prevFeature;
      _currentScreens = prevScreens;
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);

    final methodName = node.methodName.name;
    final type = _helperMethodsToType[methodName];
    if (type == null) return;

    final firstArg = node.argumentList.arguments.firstOrNull;
    final loc = lineInfo.getLocation(node.offset);
    final description = _readAutomationKeyDocAnnotation(node);
    if (description == null) {
      errors.add('Missing @AutomationKeyDescription for $methodName(...) at $filePath:${loc.lineNumber}');
    }

    if (firstArg is! StringLiteral || firstArg.stringValue == null) {
      errors.add('Invalid $methodName(...) (name must be a string literal) at $filePath:${loc.lineNumber}');
      return;
    }

    final rawName = firstArg.stringValue!;
    final name = _validateSnakeCase(kind: '$methodName name', value: rawName, filePath: filePath, line: loc.lineNumber, errors: errors);
    if (name.isEmpty) {
      errors.add('Invalid $methodName(\'\') at $filePath:${loc.lineNumber}');
      return;
    }

    if (methodName == 'listItemKey' || methodName == 'listCardKey') {
      _validateStableListId(methodName: methodName, id: name, filePath: filePath, line: loc.lineNumber, errors: errors);
    }

    final module = _currentModule;
    final feature = _currentFeature;

    if (module == null || feature == null) {
      return;
    }

    // If screen variants are known, emit 1 key per variant so docs match runtime.
    final screens = _currentScreens;
    final screensToEmit = (screens == null || screens.isEmpty) ? <String?>[null] : screens.map((e) => e.trim().isEmpty ? null : e).toList();

    for (final screen in screensToEmit) {
      final key = _buildKey(
        appName: AutomationKeysConfig.instance.appName ?? 'app',
        module: module,
        feature: feature,
        screen: screen,
        type: type,
        name: name,
      );

      final widgetClass = _inferAssignedType(node) ?? '';

      keys.add(
        ScannedKey(
          key: key,
          type: type,
          widgetClass: widgetClass,
          filePath: _ScanVisitor._normalizeForReport(filePath),
          line: loc.lineNumber,
          description: description,
        ),
      );
    }
  }

  String? _readClassLevelDescription(AstNode node) {
    AstNode? cur = node;
    while (cur != null) {
      if (cur is ClassDeclaration) {
        return _parseAutomationKeyDocFromMetadata(cur.metadata);
      }
      cur = cur.parent;
    }
    return null;
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    super.visitSimpleIdentifier(node);

    // Detect pageKey usage `key: pageKey`.
    if (node.name != 'pageKey') return;

    final parent = node.parent;
    if (parent is! NamedExpression) return;
    if (parent.name.label.name != 'key') return;

    final module = _currentModule;
    final feature = _currentFeature;
    if (module == null || feature == null) return;

    final loc = lineInfo.getLocation(node.offset);

    // For pageKey we allow (and prefer) class-level annotation.
    final description = _readClassLevelDescription(node);
    if (description == null) {
      errors.add('Missing @AutomationKeyDescription for pageKey at $filePath:${loc.lineNumber}');
    }

    // Validate module/feature naming in the exact spot where we emit page keys.
    final m = _validateSnakeCase(kind: 'moduleName', value: module, filePath: filePath, line: loc.lineNumber, errors: errors);
    final f = _validateSnakeCase(kind: 'featureName', value: feature, filePath: filePath, line: loc.lineNumber, errors: errors);

    final screens = _currentScreens;
    final screensToEmit = (screens == null || screens.isEmpty) ? <String?>[null] : screens.map((e) => e.trim().isEmpty ? null : e).toList();

    for (final rawScreen in screensToEmit) {
      final s = rawScreen == null ? null : _validateSnakeCase(kind: 'screenName', value: rawScreen, filePath: filePath, line: loc.lineNumber, errors: errors);

      final key = _buildPageKey(
        appName: AutomationKeysConfig.instance.appName ?? 'app',
        module: m,
        feature: f,
        screen: s,
      );

      keys.add(
        ScannedKey(
          key: key,
          type: 'page',
          widgetClass: _currentClassName ?? '',
          filePath: _ScanVisitor._normalizeForReport(filePath),
          line: loc.lineNumber,
          description: description,
        ),
      );
    }
  }

  static String _buildPageKey({required String appName, required String module, required String feature, required String? screen}) {
    // IMPORTANT: do not auto-sanitize. Validation must fail if inputs are invalid.
    final parts = <String>[
      appName.trim().isEmpty ? 'app' : appName.trim(),
      module.trim(),
      feature.trim(),
      if (screen != null && screen.trim().isNotEmpty) screen.trim(),
    ];
    return parts.join('_');
  }

  static String _buildKey({required String appName, required String module, required String feature, required String? screen, required String type, required String name}) {
    // IMPORTANT: do not auto-sanitize. Validation must fail if inputs are invalid.
    final parts = <String>[
      appName.trim().isEmpty ? 'app' : appName.trim(),
      module.trim(),
      feature.trim(),
      if (screen != null && screen.trim().isNotEmpty) screen.trim(),
      type.trim(),
      name.trim(),
    ];
    return parts.join('_');
  }

  static String? _readGetterStringLiteral(ClassDeclaration node, String getterName) {
    for (final member in node.members) {
      if (member is! MethodDeclaration) continue;
      if (!member.isGetter) continue;
      if (member.name.lexeme != getterName) continue;

      final body = member.body;
      if (body is ExpressionFunctionBody) {
        final expr = body.expression;
        if (expr is StringLiteral && expr.stringValue != null) return expr.stringValue;
      }
      if (body is BlockFunctionBody) {
        for (final stmt in body.block.statements) {
          if (stmt is ReturnStatement) {
            final expr = stmt.expression;
            if (expr is StringLiteral && expr.stringValue != null) return expr.stringValue;
          }
        }
      }
    }
    return null;
  }

  static List<String>? _readGetterStringLiteralVariants(ClassDeclaration node, String getterName) {
    final out = <String>{};

    for (final member in node.members) {
      if (member is! MethodDeclaration) continue;
      if (!member.isGetter) continue;
      if (member.name.lexeme != getterName) continue;

      void addFromExpr(Expression? expr) {
        if (expr is StringLiteral && expr.stringValue != null) {
          out.add(expr.stringValue!);
        }
        if (expr is SwitchExpression) {
          for (final c in expr.cases) {
            final body = c.expression;
            if (body is StringLiteral && body.stringValue != null) {
              out.add(body.stringValue!);
            }
          }
        }
      }

      final body = member.body;
      if (body is ExpressionFunctionBody) {
        addFromExpr(body.expression);
      } else if (body is BlockFunctionBody) {
        for (final stmt in body.block.statements) {
          if (stmt is ReturnStatement) {
            addFromExpr(stmt.expression);
          }
        }
      }
    }

    if (out.isEmpty) return null;
    final list = out.toList()..sort();
    return list;
  }

  static String? _inferAssignedType(AstNode node) {
    AstNode? cur = node;
    while (cur != null) {
      if (cur is VariableDeclarationList) {
        final type = cur.type;
        return type?.toSource();
      }
      cur = cur.parent;
    }
    return null;
  }

  static String _normalizeForReport(String filePath) {
    // Keep markdown/report stable across OS by using forward slashes.
    final normalized = p.normalize(filePath);
    return p.posix.normalize(normalized.replaceAll('\\', '/'));
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
