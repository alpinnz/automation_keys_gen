# automation_keys_gen example

Pub.dev: https://pub.dev/packages/automation_keys_gen  
Repository: https://github.com/alpinnz/automation_keys_gen

A small Flutter app demonstrating:
- `AutomationKeyHelper` on every page
- multiple modules/features/screens
- `appNameOverride`
- `@AutomationKeyDescription` for documentation

## Run

```sh
cd example
flutter run
```

## Validate / generate (from package root)

```sh
make validate
make generate
```

Generated outputs (in the project root you run the command from):
- `automation_keys.gen.md`
- `automation_keys_errors.gen.md` (only when validation fails)
