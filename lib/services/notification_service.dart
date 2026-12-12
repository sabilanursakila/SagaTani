import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notifikasi lokal untuk aktivitas baru yang diterima dari Realtime Database.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _channel = AndroidNotificationChannel(
    'saga_tani_activity',
    'Aktivitas perangkat',
    description: 'Pemberitahuan saat perangkat mencatat aktivitas baru.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> initialize() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(_channel);
    _ready = true;
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> showActivity({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_ready) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'saga_tani_activity',
          'Aktivitas perangkat',
          channelDescription: 'Pemberitahuan saat perangkat mencatat aktivitas baru.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
