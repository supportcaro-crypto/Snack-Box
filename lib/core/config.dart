import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class WasselConfig {
  static const apiUrl = String.fromEnvironment('WASSEL_API_URL');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const bucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const googleWebClientId = String.fromEnvironment(
    'FIREBASE_GOOGLE_WEB_CLIENT_ID',
  );

  static const requiredValues = [apiUrl, projectId, apiKey, appId, senderId];
  static bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get googleSignInEnabled =>
      android && googleWebClientId.isNotEmpty;

  static bool get configured =>
      requiredValues.every((value) => value.isNotEmpty);

  static Future<void> initialize() => Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket: bucket.isEmpty ? null : bucket,
    ),
  );
}
