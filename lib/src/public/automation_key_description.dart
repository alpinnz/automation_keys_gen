/// Optional metadata annotation used to enrich generated documentation.
///
/// This does **not** generate keys and does not change runtime behavior.
/// It is only used by the CLI scanner to populate the `Description` column in
/// `automation_keys.gen.md`.
///
/// Best practices:
/// - Keep it short and specific (one sentence).
/// - Keep it on a single line.
/// - Avoid using the `|` character (it breaks Markdown tables).
///
/// Example:
/// ```dart
/// @AutomationKeyDescription('Submit button for the profile settings form.')
/// final submitKey = buttonKey('submit');
/// ```
class AutomationKeyDescription {
  final String value;
  const AutomationKeyDescription(this.value);
}
