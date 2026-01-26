.PHONY: all get analyze test validate generate generate-example publish-dry-run clean-docs

all: analyze test validate generate

get:
	flutter pub get

analyze:
	flutter analyze

test:
	flutter test

validate:
	dart run automation_keys_gen validate

generate:
	dart run automation_keys_gen generate

generate-example:
	dart run automation_keys_gen generate --root example

publish-dry-run:
	dart pub publish --dry-run

clean-docs:
	rm -f automation_keys.gen.md automation_keys_errors.gen.md
