import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'config.dart';

typedef Json = Map<String, dynamic>;

class Entry {
  const Entry(this.id, this.data);
  final String id;
  final Json data;

  String value(String key, [String fallback = '']) =>
      data[key]?.toString() ?? fallback;
  double number(String key) => double.tryParse(value(key)) ?? 0;
  bool enabled(String key) => data[key] != false;
  DateTime? date(String key) {
    final value = data[key];
    return switch (value) {
      Timestamp time => time.toDate(),
      int time when time > 0 => DateTime.fromMillisecondsSinceEpoch(time),
      _ => null,
    };
  }
}

class AccountRequired implements Exception {}

class WasselException implements Exception {
  const WasselException(this.message);
  final String message;
  @override
  String toString() => message;
}

class WasselData {
  WasselData(String apiUrl) : origin = Uri.parse(apiUrl) {
    if (origin.scheme != 'https' ||
        !origin.hasAuthority ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        (origin.path.isNotEmpty && origin.path != '/')) {
      throw const WasselException('أدخل عنوان HTTPS لخادم وصّل');
    }
  }

  final Uri origin;
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  final client = http.Client();
  Future<void>? _googleInitialization;
  Future<void> _deviceOperation = Future.value();
  String? _notificationToken;
  bool _signingOut = false;

  bool get supportsAndroidPush => WasselConfig.android;

  Future<void> registerNotificationDevice(String token) {
    final uid = auth.currentUser?.uid;
    if (uid == null || _signingOut) return Future.value();
    final operation = _deviceOperation.then((_) async {
      if (auth.currentUser?.uid != uid ||
          _signingOut ||
          _notificationToken == token) {
        return;
      }
      await call('PUT', 'notifications/device', {'token': token});
      _notificationToken = token;
    });
    _deviceOperation = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }

  Future<void> _detachNotifications() async {
    await _deviceOperation.timeout(
      const Duration(seconds: 4),
      onTimeout: () {},
    );
    final token = _notificationToken;
    _notificationToken = null;
    if (token == null) return;
    await Future.wait([
      call('DELETE', 'notifications/device', {'token': token}),
      // The server addresses devices by FCM registration token.
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.deleteToken(),
    ]).timeout(const Duration(seconds: 4));
  }

  bool get usesUsernamePassword {
    final user = auth.currentUser;
    return user != null &&
        user.email?.endsWith('@snackbox.app') == true &&
        user.providerData.any((provider) => provider.providerId == 'password');
  }

  static String email(String username) =>
      '${username.trim().toLowerCase()}@snackbox.app';

  Future<void> _initializeGoogle() => _googleInitialization ??= GoogleSignIn
      .instance
      .initialize(serverClientId: WasselConfig.googleWebClientId);

  Future<void> signInWithGoogle() async {
    try {
      await _initializeGoogle();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const WasselException('تعذر تأكيد تسجيل الدخول مع Google');
      }
      await auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return;
      throw const WasselException('تعذر تسجيل الدخول باستخدام Google');
    }
  }

  Future<void> signOut() async {
    final clearGoogleSession =
        WasselConfig.googleSignInEnabled &&
        (auth.currentUser?.providerData.any(
              (provider) => provider.providerId == 'google.com',
            ) ??
            false);
    if (_signingOut) return;
    _signingOut = true;
    try {
      try {
        await _detachNotifications();
      } catch (_) {
        // A transport error should still let the user leave the account.
      }
      await auth.signOut();
      if (clearGoogleSession) {
        await _initializeGoogle();
        await GoogleSignIn.instance.signOut();
      }
    } finally {
      _signingOut = false;
    }
  }

  Future<Json> call(String method, String path, [Json? body]) async {
    final token = await auth.currentUser?.getIdToken();
    if (token == null) throw AccountRequired();
    final request = http.Request(method, origin.resolve('/api/$path'))
      ..headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 35));
    final Json result;
    try {
      result = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    } catch (_) {
      throw const WasselException('الخادم غير متاح حاليًا، حاول مجددًا');
    }
    if (response.statusCode >= 400) {
      throw WasselException(result['error']?.toString() ?? 'تعذر تنفيذ الطلب');
    }
    return result;
  }

  Entry? _entry(DocumentSnapshot<Json> doc) {
    final fields = doc.data();
    return fields == null ? null : Entry(doc.id, fields);
  }

  Stream<Entry?> profile(String uid) =>
      db.collection('users').doc(uid).snapshots().map(_entry);
  Stream<Entry?> setting(String name) =>
      db.collection('settings').doc(name).snapshots().map(_entry);
  Stream<List<Entry>> rows(Query<Json> query) => query.snapshots().map(
    (snapshot) =>
        snapshot.docs.map((doc) => Entry(doc.id, doc.data())).toList(),
  );
  Stream<List<Entry>> products() => rows(db.collection('products')).map(
    (items) =>
        items..sort((a, b) => a.value('name').compareTo(b.value('name'))),
  );

  Stream<List<Entry>> orders(Entry user) {
    final orders = db.collection('orders');
    final query = switch (user.value('role')) {
      'admin' => orders,
      'driver' => orders.where('driverId', isEqualTo: user.id),
      _ => orders.where('userId', isEqualTo: user.id),
    };
    return rows(query).map(
      (items) => items
        ..sort(
          (a, b) => (b.date('createdAt') ?? DateTime.now()).compareTo(
            a.date('createdAt') ?? DateTime.now(),
          ),
        ),
    );
  }

  Stream<List<Entry>> drivers() =>
      rows(db.collection('users').where('role', isEqualTo: 'driver'));
  Stream<List<Entry>> chats() =>
      rows(db.collection('supportChats').orderBy('lastAt', descending: true));
  Stream<List<Entry>> messages(String uid) => rows(
    db
        .collection('supportChats')
        .doc(uid)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(200),
  );

  void close() => client.close();
}
