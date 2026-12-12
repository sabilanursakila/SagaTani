import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../services/firebase_service.dart';
import '../utils/l10n.dart';
import 'activity_store.dart';
import 'sound_settings.dart';

/// Kondisi perangkat secara real-time (devices/R-001) + perintah ke perangkat.
///
/// Alat (ESP32) menulis: status, sensor, logs.
/// Aplikasi menulis    : control (mode, suara, putar manual, jadwal).
class DeviceState extends ChangeNotifier {
  DeviceState._();
  static final DeviceState instance = DeviceState._();

  /// Urutan sama dengan nomor file /mp3/000X.mp3 dan daftar di layar suara.
  static const soundIds = [
    'elang',
    'burung_hantu',
    'rubah',
    'ular',
    'anjing',
  ];

  static const soundNames = [
    'Suara Elang',
    'Suara Burung Hantu',
    'Suara Rubah',
    'Suara Ular',
    'Suara Anjing',
  ];

  static const _months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'mei',
    'jun',
    'jul',
    'agu',
    'sep',
    'okt',
    'nov',
    'des',
  ];

  /// Alat mengirim heartbeat tiap 10 detik; lewat 45 detik dianggap offline.
  static const onlineTimeoutMs = 45000;

  String deviceId = '';

  /// null = baik. 'belum_terhubung' = akun belum menjadi anggota perangkat.
  String? error;
  String? _lastControlError;
  int _controlErrorRevision = 0;

  String? get lastControlError => _lastControlError;
  int get controlErrorRevision => _controlErrorRevision;

  Map<String, dynamic> _d = {};
  int _offset = 0; // selisih jam HP dengan jam server Firebase (ms)
  StreamSubscription<DatabaseEvent>? _sub;
  StreamSubscription<DatabaseEvent>? _offsetSub;
  Timer? _tick;

  // ---------- Pembacaan ----------

  Map<String, dynamic> _sec(String k) {
    final v = _d[k];
    return v is Map<String, dynamic> ? v : <String, dynamic>{};
  }

  int? _int(Object? v) => v is num ? v.toInt() : null;

  bool get hasData => _d.isNotEmpty;

  bool get online {
    final last = _int(_sec('status')['lastSeen']) ?? 0;
    if (last <= 0) return false;
    final now = DateTime.now().millisecondsSinceEpoch + _offset;
    return now - last < onlineTimeoutMs;
  }

  bool get sensorAktif => online && _sec('sensor')['aktif'] == true;
  bool? get sensorAktifTersimpan {
    final value = _sec('sensor')['aktif'];
    return value is bool ? value : null;
  }

  bool? _sensorBool(String key) {
    final value = _sec('sensor')[key];
    return value is bool ? value : null;
  }

  String _sensorStateText(String key) {
    final value = _sensorBool(key);
    if (value == null) return 'Belum ada data';
    return value ? 'Gerakan' : 'Tenang';
  }

  String get pirText => _sensorStateText('pir');
  String get pir1Text => _sensorStateText('pir1');
  String get pir2Text => _sensorStateText('pir2');

  String get ldrText {
    final value = _int(_sec('sensor')['ldr']);
    return value == null ? 'Belum ada data' : value.toString();
  }

  String get cahayaText {
    final value = _sec('sensor')['cahaya'];
    return value is String ? value : 'Belum ada data';
  }

  String get dataSensorTerakhirText {
    final timestamp = _int(_sec('sensor')['updatedAt']);
    if (timestamp == null || timestamp <= 0) return 'Belum ada data';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  bool get suaraBerjalan => online && _sec('status')['suaraBerjalan'] == true;
  int? get baterai => _int(_sec('status')['baterai']);
  String get bateraiText => baterai == null ? '-' : '$baterai%';
  String get bateraiLabel => baterai == null ? '-' : '$baterai %';

  // ---- Kontrol (devices/R-001/control) ----
  String get mode => (_sec('control')['mode'] ?? 'otomatis').toString();
  bool get isManual => mode == 'manual';

  /// true = alat memilih suara sendiri (Fuzzy + MAB), tampil sebagai "Mode Acak".
  bool get adaptif => _sec('control')['adaptif'] != false;
  bool get acak => _sec('control')['acak'] == true;
  bool get soundRandom => mode == 'otomatis' || adaptif || acak;
  String get soundId => (_sec('control')['soundId'] ?? 'elang').toString();
  String get soundIdManual =>
      (_sec('control')['soundIdManual'] ?? soundId).toString();
  bool get putarManual => _sec('control')['putarManual'] == true;
  int get volume => _int(_sec('control')['volume']) ?? 0;

  String? _manualTime(String key) {
    final value = _sec('control')[key];
    if (value is! String ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value)) {
      return null;
    }
    return value;
  }

  String? get jadwalManualMulai => _manualTime('jadwalManualMulai');
  String? get jadwalManualSelesai => _manualTime('jadwalManualSelesai');

  DateTime? _manualDate(String key) {
    final value = _sec('control')[key];
    if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return null;
    }
    final date = DateTime.tryParse(value);
    if (date == null || date.toIso8601String().substring(0, 10) != value) {
      return null;
    }
    return DateTime(date.year, date.month, date.day);
  }

  DateTime? get jadwalManualTanggalMulai =>
      _manualDate('jadwalManualTanggalMulai');
  DateTime? get jadwalManualTanggalSelesai =>
      _manualDate('jadwalManualTanggalSelesai');

  /// Indeks untuk layar Pemilihan Suara: -1 = Mode Acak.
  int get soundIndex {
    if (soundRandom) return SoundSettings.randomMode;
    final i = soundIds.indexOf(soundIdManual);
    return i < 0 ? 0 : i;
  }

  // ---------- Teks siap tampil (Detail Perangkat) ----------

  String get suaraText {
    if (adaptif) {
      final items = ActivityStore.instance.items;
      return items.isEmpty ? 'Mode Acak' : 'Mode Acak (${items.first.sound})';
    }
    final i = soundIds.indexOf(soundId);
    return i < 0 ? soundId : soundNames[i];
  }

  /// Mode otomatis: volume ditentukan logika fuzzy di alat (status/volumeAktif).
  String get volumeText {
    final va = _int(_sec('status')['volumeAktif']);
    final v = (!isManual && va != null) ? va : volume;
    return 'Volume $v%';
  }

  String get operasiText {
    final ms = _int(_sec('status')['waktuOperasiTerakhir']);
    if (ms == null || ms <= 0) return '-';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.day} ${_months[d.month - 1]} ${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  // ---------- Siklus hidup ----------

  /// Mulai mendengarkan data perangkat. Dipanggil setelah login.
  /// Akun hanya bisa membaca jika sudah menjadi anggota perangkat
  /// (pemilik, atau sudah bergabung lewat gabung()).
  Future<void> start() async {
    await stop();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    // Pilihan suara dari pengguna dikirim ke perangkat.
    SoundSettings.onUserSelect = setSoundIndex;

    final db = FirebaseService.db;
    deviceId = '';
    try {
      final links = await db.ref('users/$uid/devices').get();
      final value = links.value;
      if (value is Map) {
        for (final entry in value.entries) {
          if (entry.value == true) {
            deviceId = entry.key.toString();
            break;
          }
        }
      }
    } catch (e) {
      error = 'izin';
      debugPrint('DeviceState: gagal membaca daftar perangkat ($e)');
      notifyListeners();
      return;
    }
    if (deviceId.isEmpty) {
      error = 'belum_terhubung';
      notifyListeners();
      return;
    }

    _offsetSub = db.ref('.info/serverTimeOffset').onValue.listen((e) {
      final v = e.snapshot.value;
      if (v is num) _offset = v.toInt();
    });
    _sub = db.ref('devices/$deviceId').onValue.listen(
      _onData,
      onError: (Object e) {
        error = (e is FirebaseException && e.code == 'permission-denied')
            ? 'belum_terhubung'
            : 'izin';
        debugPrint('DeviceState: gagal membaca data ($e)');
        notifyListeners();
      },
    );
    // Riwayat kejadian (logs/R-001).
    ActivityStore.instance.start(deviceId);
    // Hitung ulang status online meskipun tidak ada data baru.
    _tick =
        Timer.periodic(const Duration(seconds: 5), (_) => notifyListeners());
  }

  /// Menghubungkan akun ke perangkat memakai ID rahasia perangkat.
  /// Mengembalikan null jika berhasil, atau kode error.
  Future<String?> gabung(String idPerangkat) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'belum_login';
    final id = idPerangkat.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{1,40}$').hasMatch(id)) return 'kode_salah';
    try {
      final db = FirebaseService.db;
      await db
          .ref('devices/$id/members/$uid')
          .set(id)
          .timeout(const Duration(seconds: 8));
      await db
          .ref('users/$uid/devices/$id')
          .set(true)
          .timeout(const Duration(seconds: 8));
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied' ? 'kode_salah' : e.code;
    } catch (_) {
      return 'gagal';
    }
    await start();
    return null;
  }

  /// Melepas tautan perangkat hanya dari akun yang sedang login.
  Future<String?> hapusPerangkat() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final id = deviceId;
    if (uid == null) return 'belum_login';
    if (id.isEmpty) return 'belum_terhubung';
    try {
      final db = FirebaseService.db;
      await db.ref('devices/$id/members/$uid').remove().timeout(
            const Duration(seconds: 8),
          );
      await db.ref('users/$uid/devices/$id').remove().timeout(
            const Duration(seconds: 8),
          );
      await stop();
      deviceId = '';
      error = 'belum_terhubung';
      notifyListeners();
      return null;
    } on FirebaseException catch (e) {
      return e.code;
    } catch (_) {
      return 'gagal';
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await _offsetSub?.cancel();
    _offsetSub = null;
    _tick?.cancel();
    _tick = null;
    await ActivityStore.instance.stop();
    _d = {};
    error = null;
    notifyListeners();
  }

  void _onData(DatabaseEvent event) {
    final v = event.snapshot.value;
    _d = v is Map ? _deep(v) : <String, dynamic>{};
    error = null;
    // Samakan pilihan di layar Pemilihan Suara dengan isi Firebase.
    if (_d.isNotEmpty) SoundSettings.instance.applyRemote(soundIndex);
    debugPrint('DeviceState: data diterima (online=$online)');
    notifyListeners();
  }

  static Map<String, dynamic> _deep(Map m) => m.map<String, dynamic>(
        (k, v) => MapEntry(k.toString(), v is Map ? _deep(v) : v),
      );

  // ---------- Perintah ke perangkat ----------

  String _controlFailureMessage(Object error) {
    if (error is StateError && error.message == 'device_not_linked') {
      return L.t('Hubungkan perangkat terlebih dahulu sebelum mengirim perintah.');
    }
    if (error is FirebaseException && error.code == 'permission-denied') {
      return L.t(
        'Firebase menolak perintah. Periksa aturan akses dan tautan perangkat.',
      );
    }
    if (error is TimeoutException ||
        (error is FirebaseException &&
            const {'unavailable', 'network-error', 'disconnected'}
                .contains(error.code))) {
      return L.t('Firebase belum mengonfirmasi perintah. Periksa koneksi.');
    }
    return L.t('Perintah gagal dikirim ke Firebase. Coba lagi.');
  }

  void _reportControlFailure(Object cause) {
    _lastControlError = _controlFailureMessage(cause);
    _controlErrorRevision++;
    notifyListeners();
  }

  Future<void> _updateControl(Map<String, Object?> values) async {
    if (deviceId.isEmpty) {
      _reportControlFailure(StateError('device_not_linked'));
      return;
    }
    _lastControlError = null;
    try {
      await FirebaseService.db
          .ref('devices/$deviceId/control')
          .update(values)
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('Gagal mengirim perintah: $e');
      _reportControlFailure(e);
      return;
    }

    // Terapkan ke UI hanya setelah Firebase menerima penulisan.
    final c = Map<String, dynamic>.from(_sec('control'))..addAll(values);
    _d = {..._d, 'control': c};
    notifyListeners();
  }

  /// m: 'otomatis' atau 'manual'.
  Future<void> setMode(String m) {
    if (m == 'otomatis') {
      return _updateControl({
        'mode': 'otomatis',
        'adaptif': false,
        'acak': true,
        'putarManual': false,
      });
    }
    return _updateControl({
      'mode': 'manual',
      'adaptif': false,
      'acak': false,
      'soundId': soundIdManual,
    });
  }

  /// index -1 = Mode Acak (alat memilih sendiri). Selain itu suara tetap.
  Future<void> setSoundIndex(int index) async {
    if (index == SoundSettings.randomMode) {
      await _updateControl({'adaptif': false, 'acak': true});
      if (_lastControlError != null) {
        SoundSettings.instance.applyRemote(soundIndex);
      }
      return;
    }
    if (index < 0 || index >= soundIds.length) return;
    final selectedSound = soundIds[index];
    if (mode == 'manual') {
      await _updateControl({
        'soundIdManual': selectedSound,
        'soundId': selectedSound,
        'adaptif': false,
        'acak': false,
      });
    } else {
      await _updateControl({'soundIdManual': selectedSound});
    }
    if (_lastControlError != null) {
      SoundSettings.instance.applyRemote(soundIndex);
    }
  }

  Future<void> setPutarManual(bool on) => _updateControl({'putarManual': on});

  Future<void> setJadwalManual({
    required String tanggalMulai,
    required String mulai,
    required String tanggalSelesai,
    required String selesai,
  }) =>
      _updateControl({
        'jadwalManualTanggalMulai': tanggalMulai,
        'jadwalManualMulai': mulai,
        'jadwalManualTanggalSelesai': tanggalSelesai,
        'jadwalManualSelesai': selesai,
      });
}
