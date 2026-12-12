import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_settings.dart';
import '../models/device_state.dart';
import '../models/user_session.dart';
import 'firebase_service.dart';
import 'push_notification_service.dart';
import '../utils/validators.dart';

/// Pesan kesalahan yang sudah siap ditampilkan ke pengguna.
class AuthFailure implements Exception {
  final String message;
  AuthFailure(this.message);
  @override
  String toString() => message;
}

/// Login, pendaftaran, dan profil pengguna lewat Firebase.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  FirebaseAuth get _auth => FirebaseAuth.instance;

  static String _msg(String id, String en) =>
      AppSettings.instance.isEnglish ? en : id;

  /// Firebase butuh email. Nomor HP atau username dijadikan email semu.
  static String toEmail(String identifier) {
    final s = identifier.trim();
    if (s.contains('@')) return s;
    return '${s.replaceAll(RegExp(r'[\s-]'), '').toLowerCase()}@sagatani.app';
  }

  /// Dipanggil sekali dari main(): perubahan pengaturan dan profil
  /// di aplikasi otomatis disimpan ke Firebase.
  void bindHooks() {
    AppSettings.onPersist = (values) {
      final u = _auth.currentUser;
      if (u == null) return;
      FirebaseService.db
          .ref('users/${u.uid}/pengaturan')
          .update(values)
          .catchError((_) {});
      if (values['notifikasi'] == false) {
        unawaited(PushNotificationService.instance.unregisterCurrentUser());
      } else if (values['notifikasi'] == true) {
        unawaited(PushNotificationService.instance.registerCurrentUser());
      }
    };
    UserSession.onProfileSaved = (name, email, phone, currentPassword) async {
      final u = _auth.currentUser;
      if (u == null) {
        throw AuthFailure(_msg('Sesi akun berakhir. Silakan masuk kembali.',
            'Your session ended. Please sign in again.'));
      }

      final nextEmail = email.trim();
      final authEmail = (u.email ?? '').trim();
      final isSyntheticEmail = authEmail.endsWith('@sagatani.app');
      final emailError =
          nextEmail.isEmpty ? null : Validators.loginId(nextEmail);
      if (emailError != null) throw AuthFailure(emailError);
      if (nextEmail.isEmpty && authEmail.isNotEmpty && !isSyntheticEmail) {
        throw AuthFailure(_msg(
          'Email login tidak dapat dikosongkan. Masukkan email aktif.',
          'The sign-in email cannot be empty. Enter an active email address.',
        ));
      }

      final emailChanged = nextEmail.isNotEmpty &&
          nextEmail.toLowerCase() != authEmail.toLowerCase();
      final usesPassword =
          u.providerData.any((p) => p.providerId == 'password');
      if (emailChanged) {
        try {
          if (usesPassword) {
            if (currentPassword == null || currentPassword.isEmpty) {
              throw AuthFailure(_msg(
                  'Masukkan sandi saat ini untuk mengganti email login.',
                  'Enter your current password to change the sign-in email.'));
            }
            await u.reauthenticateWithCredential(
              EmailAuthProvider.credential(
                email: authEmail,
                password: currentPassword,
              ),
            );
          } else {
            throw AuthFailure(_msg(
                'Metode verifikasi akun ini belum didukung untuk mengganti email.',
                'This account cannot verify an email change with its current sign-in method.'));
          }
        } on AuthFailure {
          rethrow;
        } on FirebaseAuthException catch (e) {
          throw _fromCode(e);
        }
      }

      final ref = FirebaseService.db.ref('users/${u.uid}');
      final oldProfile = {
        'nama': UserSession.instance.name,
        'kontak': UserSession.instance.email.isNotEmpty
            ? UserSession.instance.email
            : UserSession.instance.phone,
        'email': UserSession.instance.email,
        'telepon': UserSession.instance.phone,
      };
      final profileEmail =
          emailChanged ? UserSession.instance.email : nextEmail;
      try {
        await ref.update({
          'nama': name,
          'kontak': profileEmail.isNotEmpty ? profileEmail : phone,
          'email': profileEmail,
          'telepon': phone,
        }).timeout(const Duration(seconds: 8));
      } catch (e) {
        throw AuthFailure(_msg(
          'Gagal menyimpan profil ke Firebase. Periksa koneksi dan izin akun.',
          'Could not save the profile to Firebase. Check the connection and account permissions.',
        ));
      }

      if (emailChanged) {
        try {
          await u.verifyBeforeUpdateEmail(nextEmail);
        } on FirebaseAuthException catch (e) {
          try {
            await ref.update(oldProfile).timeout(const Duration(seconds: 8));
          } catch (_) {}
          throw _fromCode(e);
        }
        return true;
      }
      return false;
    };
  }

  bool get currentUserUsesPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ??
      false;

  AuthFailure _fromCode(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return AuthFailure(_msg('Email/username atau sandi salah.',
            'Wrong email/username or password.'));
      case 'email-already-in-use':
        return AuthFailure(_msg('Akun ini sudah terdaftar, silakan masuk.',
            'This account is already registered, please log in.'));
      case 'weak-password':
        return AuthFailure(
            _msg('Sandi terlalu lemah.', 'Password is too weak.'));
      case 'network-request-failed':
        return AuthFailure(
            _msg('Tidak ada koneksi internet.', 'No internet connection.'));
      case 'too-many-requests':
        return AuthFailure(_msg('Terlalu banyak percobaan, coba lagi nanti.',
            'Too many attempts, try again later.'));
      default:
        return AuthFailure(
            '${_msg('Gagal masuk', 'Sign-in failed')}: ${e.code}');
    }
  }

  Map<String, Object?> _settingsMap() {
    final s = AppSettings.instance;
    return {
      'notifikasi': s.notifications,
      'bahasa': s.isEnglish ? 'en' : 'id',
      'sensitivitas': const ['rendah', 'sedang', 'tinggi'][s.sensitivity],
      'temaGelap': s.isDark,
    };
  }

  Future<void> login(String identifier, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: toEmail(identifier),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _fromCode(e);
    }
    await _muatProfil();
  }

  /// Kirim tautan reset hanya ke alamat email yang benar-benar dapat dibuka.
  /// Username/nomor HP di aplikasi memakai email semu dan tidak bisa menerima email.
  Future<void> sendPasswordReset(String email) async {
    final address = email.trim();
    if (!address.contains('@') || address.endsWith('@sagatani.app')) {
      throw AuthFailure(_msg(
        'Pemulihan kata sandi memerlukan email aktif. Akun yang hanya memakai username/nomor HP belum memiliki email pemulihan.',
        'Password recovery requires an active email address. Accounts using only a username/phone number do not have a recovery email.',
      ));
    }
    try {
      await _auth.sendPasswordResetEmail(email: address);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-email') {
        throw AuthFailure(
            _msg('Format email tidak valid.', 'Invalid email format.'));
      }
      if (e.code == 'user-not-found') {
        throw AuthFailure(_msg('Email tersebut belum terdaftar.',
            'That email is not registered.'));
      }
      throw _fromCode(e);
    }
  }

  /// Verifikasi sandi lama ke Firebase sebelum mengganti sandi.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw AuthFailure(_msg(
          'Sesi akun tidak ditemukan. Silakan masuk kembali.',
          'Account session not found. Please sign in again.'));
    }
    final hasPassword =
        user.providerData.any((p) => p.providerId == 'password');
    if (!hasPassword) {
      throw AuthFailure(_msg(
        'Akun ini tidak menggunakan kata sandi email.',
        'This account does not use an email password.',
      ));
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw AuthFailure(
            _msg('Sandi lama tidak sesuai.', 'Current password is incorrect.'));
      }
      if (e.code == 'weak-password') {
        throw AuthFailure(
            _msg('Sandi baru terlalu lemah.', 'New password is too weak.'));
      }
      throw _fromCode(e);
    }
  }

  Future<void> register({
    required String name,
    required String contact,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: toEmail(contact),
        password: password,
      );
      await cred.user?.updateDisplayName(name.trim());
    } on FirebaseAuthException catch (e) {
      throw _fromCode(e);
    }

    final uid = _auth.currentUser!.uid;
    try {
      await FirebaseService.db.ref('users/$uid').set({
        'nama': name.trim(),
        'kontak': contact.trim(),
        'role': 'Pengguna',
        // Akun baru selalu dimulai dengan tema terang.
        'pengaturan': {..._settingsMap(), 'temaGelap': false},
      }).timeout(const Duration(seconds: 8));
    } catch (_) {}
    await _muatProfil();
  }

  /// Dipanggil saat aplikasi dibuka: true jika masih ada sesi login.
  Future<bool> restoreSession() async {
    if (_auth.currentUser == null) return false;
    try {
      await _muatProfil().timeout(const Duration(seconds: 10));
    } catch (_) {}
    return true;
  }

  /// Mengisi UserSession dan pengaturan dari profil di Firebase,
  /// lalu mulai membaca data perangkat.
  Future<void> _muatProfil() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return;
    var user = currentUser;
    try {
      await user.reload().timeout(const Duration(seconds: 8));
      user = _auth.currentUser ?? user;
    } catch (_) {}
    final ref = FirebaseService.db.ref('users/${user.uid}');

    Map<String, dynamic>? data;
    try {
      final snap = await ref.get().timeout(const Duration(seconds: 8));
      if (snap.exists && snap.value is Map) {
        data = Map<String, dynamic>.from(snap.value as Map);
      }
    } catch (_) {}

    final authEmail = (user.email ?? '').trim();
    final realAuthEmail = authEmail.endsWith('@sagatani.app') ? '' : authEmail;
    var email = (data?['email'] as String?)?.trim() ?? '';
    if (realAuthEmail.isNotEmpty &&
        realAuthEmail.toLowerCase() != email.toLowerCase()) {
      email = realAuthEmail;
      try {
        await ref.update({'email': email, 'kontak': email}).timeout(
            const Duration(seconds: 8));
      } catch (_) {}
    }
    final phone = (data?['telepon'] as String?)?.trim() ?? '';
    final kontak = email.isNotEmpty
        ? email
        : (data?['kontak'] as String?) ??
            (authEmail.endsWith('@sagatani.app')
                ? authEmail.split('@').first
                : phone);
    final nama = (data?['nama'] as String?) ??
        user.displayName ??
        (kontak.contains('@') ? kontak.split('@').first : kontak);

    UserSession.instance.loadProfile(
      name: nama,
      email: email,
      phone: phone.isNotEmpty || kontak.contains('@') ? phone : kontak,
      contact: kontak,
    );

    // Terapkan pengaturan tersimpan untuk akun aktif. Profil lama tanpa
    // pengaturan dimulai dengan nilai bawaan, termasuk tema terang.
    final p = data?['pengaturan'];
    if (p is Map) {
      AppSettings.instance.loadFrom(Map<String, dynamic>.from(p));
    } else {
      AppSettings.instance.loadFrom({});
    }

    if (data == null) {
      // Akun belum punya profil di database: buat profil awal.
      try {
        await ref.set({
          'nama': nama,
          'kontak': kontak,
          'email': email,
          'telepon': phone,
          'role': 'Pengguna',
          'pengaturan': _settingsMap(),
        }).timeout(const Duration(seconds: 8));
      } catch (_) {}
    }

    await DeviceState.instance.start();
    if (AppSettings.instance.notifications) {
      await PushNotificationService.instance.registerCurrentUser();
    }
  }

  Future<void> signOut() async {
    await PushNotificationService.instance.unregisterCurrentUser();
    await DeviceState.instance.stop();
    await _auth.signOut();
  }
}
