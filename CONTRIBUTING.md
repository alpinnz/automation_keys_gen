# Contributing to automation_keys_gen

Thanks for your interest in contributing!

This repository is a Flutter/Dart package that enforces a consistent automation key system and provides a CLI to validate and generate documentation.

---

## Code of Conduct

Be respectful and constructive. If you’re unsure, open a discussion or draft PR first.

---

## Development setup

### Requirements

- Flutter SDK (includes Dart)
- Dart >= the version in `pubspec.yaml`

### Install dependencies

```sh
make get
```

---

## Repository workflow (Makefile-first)

We use Makefile targets for consistency across local dev and CI:

```sh
make analyze
make test
make validate
make generate
make publish-dry-run
```

Generated docs are written as:
- `automation_keys.gen.md` (success)
- `automation_keys_errors.gen.md` (when validation fails)

> Note: `*.gen.md` is intentionally ignored (git + pub). You can generate locally and attach the files to PRs if needed.

---

## Key system rules (core contract)

### 1) Pages must use the mixin

Each page/screen must:
- mix in `AutomationKeyHelper`
- provide `moduleName` and `featureName`
- use `pageKey` on the page root widget

### 2) Canonical key format

```text
{app}_{module}_{feature}_{screen?}_{type}_{name}
```

### 3) No direct `Key(...)` usage

Do not use `Key('...')` / `ValueKey('...')` directly. The validator will fail.

### 4) Reusable widgets must be key-agnostic

Reusable widgets should not generate keys. Pass the key down from the page:

```dart
ReusableInput(automationKey: inputKey('email'));
```

---

## Description rules (required)

Descriptions are required for documentation to stay audit-friendly.

### A) Page-level (`pageKey`) description

Put the description on the page class:

```dart
@AutomationKeyDescription('Catalog list screen.')
class CatalogListPage extends StatelessWidget with AutomationKeyHelper {
  // ...
}
```

### B) Widget-level inline description

Dart annotations can’t be attached to widget expressions. If you want the description next to the widget, use **this exact** doc directive:

```dart
/// @AutomationKeyDescription: Page title in the AppBar.
title: Text('Catalog', key: textKey('page_title')),
```

**Rule:** the `/// @AutomationKeyDescription: ...` line must be immediately above the line that calls `...Key('...')`.

---

## Tests

Run unit tests:

```sh
make test
```

---

## Making changes

### Preferred PR structure

1. Keep commits small and focused.
2. Include tests for behavior changes.
3. Run all checks before requesting review:

```sh
make analyze
make test
make validate
make generate
make publish-dry-run
```

### Updating CLI behavior

If you change how keys are scanned/validated/generated, make sure to:
- update `README.md`
- update `CHANGELOG.md`
- add/adjust tests

---

## Release checklist (maintainers)

1. Update version in `pubspec.yaml`
2. Update `CHANGELOG.md`
3. Ensure everything is green:

```sh
make get
make analyze
make test
make validate
make generate
make publish-dry-run
```

4. Publish:

```sh
dart pub publish
```
