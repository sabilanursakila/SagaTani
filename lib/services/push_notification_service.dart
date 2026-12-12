import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../models/app_settings.dart';
import 'firebase_service.dart';

/// Registers this app installation for account-scoped Firebase push alerts.
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  String? _registeredUid;
  String? _registeredToken;
  bool _refreshListenerReady = false;

  String _tokenKey(String token) =>
      base64Url.encode(utf8.encode(token)).replaceAll('=', '');

  DatabaseReference _tokenRef(String uid, String token) =>
      FirebaseService.db.ref('users/$uid/fcmTokens/${_tokenKey(token)}');

  Future<void> registerCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !AppSettings.instance.notifications) return;
    try {
      final permission = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;

      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) return;
      final uid = user.uid;
      if (_registeredUid != null &&
          _registeredToken != null &&
          (_registeredUid != uid || _registeredToken != token)) {
        await _tokenRef(_registeredUid!, _registeredToken!).remove();
      }
      await _saveToken(uid, token);
      _registeredUid = uid;
      _registeredToken = token;

      if (!_refreshListenerReady) {
        _refreshListenerReady = true;
        _messaging.onTokenRefresh.listen((freshToken) async {
          final activeUser = FirebaseAuth.instance.currentUser;
          if (activeUser == null || !AppSettings.instance.notifications) return;
          final oldToken = _registeredToken;
          final oldUid = _registeredUid;
          if (oldToken != null && oldUid == activeUser.uid) {
            await _tokenRef(oldUid!, oldToken).remove();
          }
          await _saveToken(activeUser.uid, freshToken);
          _registeredUid = activeUser.uid;
          _registeredToken = freshToken;
        });
      }
    } catch (e) {
      // Push setup must not prevent sign-in if Firebase Messaging is unavailable.
      // ignore: avoid_print
      print('Push notification registration failed: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    await _tokenRef(uid, token).set({
      'token': token,
      'updatedAt': ServerValue.timestamp,
    });
  }

  Future<void> unregisterCurrentUser() async {
    final uid = _registeredUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final token = _registeredToken ?? await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _tokenRef(uid, token).remove();
      }
    } catch (e) {
      // ignore: avoid_print
      print('Push notification token cleanup failed: $e');
    }
    _registeredUid = null;
    _registeredToken = null;
  }
}
