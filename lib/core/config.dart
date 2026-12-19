import 'package:firebase_core/firebase_core.dart';

class WasselConfig {
  static const apiUrl = String.fromEnvironment('WASSEL_API_URL');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const bucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static const values = [apiUrl, projectId, apiKey, appId, senderId, bucket];

  static bool get declared => values.any((value) => value.isNotEmpty);
  static bool get configured => values.every((value) => value.isNotEmpty);

  static Future<void> initialize() => Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket: bucket,
    ),
  );
}
