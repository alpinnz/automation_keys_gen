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
