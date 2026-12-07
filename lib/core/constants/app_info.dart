/// App version shown in the UI (L2).
///
/// Flutter passes the pubspec `version` as FLUTTER_BUILD_NAME on recent
/// versions; if it is not available we fall back to [_fallbackVersion].
/// Keep the fallback equal to the version in pubspec.yaml.
class AppInfo {
  AppInfo._();

  static const String _fallbackVersion = '1.0.6';

  static const String version = String.fromEnvironment(
    'FLUTTER_BUILD_NAME',
    defaultValue: _fallbackVersion,
  );
}
