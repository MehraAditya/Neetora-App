/// Website and API address. Always the bare domain (www redirects).
/// A local server can be used instead: `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000`
/// (10.0.2.2 is the PC as seen from the Android emulator; on a phone over USB use
/// `adb reverse tcp:3000 tcp:3000` and http://localhost:3000).
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://neetora.com');

/// The version shown on the Profile screen. Keep it equal to `version:` in pubspec.yaml (the part
/// before the +): test/app_version_test.dart fails when the two differ.
const appVersion = '1.0.1';

/// Question figures ([image:id]) load from the same endpoint the website uses.
String? imageUrlFor(String id) => apiBaseUrl.isEmpty ? null : '$apiBaseUrl/api/images/$id';

/// The server sends image addresses relative to the site (`/api/images/<id>`).
String? absoluteUrl(String? url) => url == null || url.isEmpty ? null : (url.startsWith('/') ? '$apiBaseUrl$url' : url);
