## 0.1.2

- Scanner now scans **only** the current project's `lib/` directory (recursive).
  - Ensures nested folders under `lib/**` are included.
  - Avoids scanning unrelated folders (e.g., nested packages/monorepos).
- Reports now use normalized (POSIX-style) relative paths for stable output across Windows/macOS/Linux.
- Added tests covering recursive scanning under `lib/`.

## 0.1.1

- Updated dependency constraints to support `analyzer >=8.2.0 <10.0.0` (compatibility with modern builders like `go_router_builder`).
- Updated analyzer AST API usage to remove deprecated members.

## 0.1.0

- Enforced a single, consistent key system via `AutomationKeyHelper`.
- Validation rules:
  - blocks direct `Key(...)` / `ValueKey(...)` usage
  - validates snake_case naming
  - requires descriptions via `@AutomationKeyDescription(...)` (declarations) or widget-level doc directive `/// @AutomationKeyDescription: ...`
- CLI:
  - `validate`
  - `generate` (outputs `automation_keys.gen.md` and `automation_keys_errors.gen.md` on failure)

## 0.0.1

- Initial release.
