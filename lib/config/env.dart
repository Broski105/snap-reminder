import 'package:flutter/foundation.dart' show kIsWeb;

/// Values injected at build time with `--dart-define-from-file=.env`.
/// Nothing secret is written in the source code.
class Env {
  static const firebaseApiKeyAndroid =
      String.fromEnvironment('FIREBASE_API_KEY_ANDROID');
  static const firebaseApiKeyWeb = String.fromEnvironment('FIREBASE_API_KEY_WEB');

  /// Each platform uses its own key, restricted to that platform in Google Cloud.
  static String get firebaseApiKey => kIsWeb ? firebaseApiKeyWeb : firebaseApiKeyAndroid;
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const firebaseAuthDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const firebaseAppIdAndroid =
      String.fromEnvironment('FIREBASE_APP_ID_ANDROID');
  static const firebaseAppIdWeb = String.fromEnvironment('FIREBASE_APP_ID_WEB');
  static const googleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const packsBaseUrl = String.fromEnvironment(
    'PACKS_BASE_URL',
    defaultValue: 'https://broski105.github.io/snap-reminder/packs',
  );

  /// True when the build received a Firebase configuration.
  static bool get hasFirebase =>
      firebaseApiKey.isNotEmpty && firebaseProjectId.isNotEmpty;
}
