import 'package:flutter/widgets.dart';

import '../runtime/automation_keys_config.dart';
import '../runtime/automation_keys_registry.dart';

/// The single supported way to generate automation keys.
///
/// ## Contract
/// - Mixin-only architecture.
/// - Do not use `Key('...')` / `ValueKey('...')` directly in UI code.
/// - All keys must be created via this mixin.
/// - `pageKey` must be used on every page/screen root widget.
///
/// ## Naming
/// Keys follow the canonical pattern:
/// `{app}_{module}_{feature}_{screen?}_{type}_{name}`
///
/// ## App name
/// Resolution order:
/// 1) [appNameOverride] (page-level override)
/// 2) `automation_keys.app_name` from `pubspec.yaml`
/// 3) fallback: `app`
///
/// ## Documentation
/// Use [AutomationKeyDescription] to attach a human-readable description.
/// The CLI validator can enforce descriptions so `automation_keys.gen.md`
/// stays complete and easy to audit.
mixin AutomationKeyHelper {
  /// Optional page-level override.
  ///
  /// Useful for multi-app / white-label scenarios.
  String? get appNameOverride => null;

  /// Resolved app name.
  ///
  /// Resolution order:
  /// 1) [appNameOverride]
  /// 2) [AutomationKeysConfig.instance.appName]
  /// 3) Fallback: `app`
  String get appName => appNameOverride ?? AutomationKeysConfig.instance.appName ?? 'app';

  /// Required PRD/business context.
  ///
  /// Must be lower_snake_case.
  String get moduleName;

  /// Required PRD/business context.
  ///
  /// Must be lower_snake_case.
  String get featureName;

  /// Optional PRD variant.
  ///
  /// Must be lower_snake_case when provided.
  String? get screenName;

  /// The page key for the current screen.
  ///
  /// Every page **must** use this as its widget [Key].
  /// Pattern:
  /// `{app}_{module}_{feature}_{screen?}`
  Key get pageKey {
    final parts = <String>[
      _safeName(appName),
      _safeName(moduleName),
      _safeName(featureName),
      if (screenName != null && screenName!.trim().isNotEmpty) _safeName(screenName!),
    ];

    final keyString = parts.join('_');

    AutomationKeysRegistry.instance.register(
      key: keyString,
      type: 'page',
      widgetClass: runtimeType.toString(),
    );

    return ValueKey<String>(keyString);
  }

  // Widget keys
  Key inputKey(String name) => _register(type: 'input', name: name, widgetClass: runtimeType.toString());
  Key buttonKey(String name) => _register(type: 'button', name: name, widgetClass: runtimeType.toString());
  Key textKey(String name) => _register(type: 'text', name: name, widgetClass: runtimeType.toString());
  Key iconKey(String name) => _register(type: 'icon', name: name, widgetClass: runtimeType.toString());
  Key imageKey(String name) => _register(type: 'image', name: name, widgetClass: runtimeType.toString());
  Key checkboxKey(String name) => _register(type: 'checkbox', name: name, widgetClass: runtimeType.toString());
  Key radioKey(String name) => _register(type: 'radio', name: name, widgetClass: runtimeType.toString());
  Key toggleKey(String name) => _register(type: 'toggle', name: name, widgetClass: runtimeType.toString());
  Key dropdownKey(String name) => _register(type: 'dropdown', name: name, widgetClass: runtimeType.toString());
  Key containerKey(String name) => _register(type: 'container', name: name, widgetClass: runtimeType.toString());
  Key bannerKey(String name) => _register(type: 'banner', name: name, widgetClass: runtimeType.toString());
  Key errorStateKey(String name) => _register(type: 'error_state', name: name, widgetClass: runtimeType.toString());
  Key formKey(String name) => _register(type: 'form', name: name, widgetClass: runtimeType.toString());
  Key linkKey(String name) => _register(type: 'link', name: name, widgetClass: runtimeType.toString());
  Key fabKey(String name) => _register(type: 'fab', name: name, widgetClass: runtimeType.toString());

  // Lists
  Key listItemKey(String stableId) => _register(type: 'list_item', name: stableId, widgetClass: runtimeType.toString());
  Key listCardKey(String stableId) => _register(type: 'list_card', name: stableId, widgetClass: runtimeType.toString());

  // Overlays
  Key dialogKey(String name) => _register(type: 'dialog', name: name, widgetClass: runtimeType.toString());
  Key bottomSheetKey(String name) => _register(type: 'bottom_sheet', name: name, widgetClass: runtimeType.toString());

  /// Creates a fully-qualified automation key string.
  ///
  /// Canonical pattern:
  /// `{app}_{module}_{feature}_{screen?}_{type}_{name}`
  @protected
  String buildAutomationKey({
    required String type,
    required String name,
  }) {
    final parts = <String>[
      _safeName(appName),
      _safeName(moduleName),
      _safeName(featureName),
      if (screenName != null && screenName!.trim().isNotEmpty) _safeName(screenName!),
      _safeName(type),
      _safeName(name),
    ];

    return parts.join('_');
  }

  Key _register({
    required String type,
    required String name,
    required String widgetClass,
  }) {
    final keyString = buildAutomationKey(type: type, name: name);

    // Register with best-effort runtime metadata.
    AutomationKeysRegistry.instance.register(
      key: keyString,
      type: type,
      widgetClass: widgetClass,
    );

    return ValueKey<String>(keyString);
  }

  String _safeName(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]+'), '_').replaceAll(RegExp(r'_+'), '_');
}
