/// Build-time configuration. Values come from `--dart-define` so no secrets or
/// environment-specific URLs are hard-coded into the source.
///
/// Example:
///   flutter run --dart-define=API_BASE_URL=https://api.yourjournal.app
class Env {
  const Env._();

  /// Base URL of the optional sync backend. Empty => cloud features disabled (pure
  /// offline mode), which is the safe default.
  static const String apiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static bool get cloudEnabled => apiBaseUrl.isNotEmpty;

  static const Duration apiTimeout = Duration(seconds: 20);
}
