import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'chrono_notifier.dart';

ChronoNotifier createPlatformChronoNotifier() => NativeChronoNotifier();

/// Native OS notification adapter wrapping `flutter_local_notifications`.
class NativeChronoNotifier implements ChronoNotifier {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final Map<int, ScheduledNotification> _scheduled = {};
  NotificationPermissionState _permission = NotificationPermissionState.unsupported;
  bool _initialized = false;

  @override
  NotificationPermissionState get permissionState => _permission;

  @override
  List<ScheduledNotification> get scheduled => List.unmodifiable(_scheduled.values);

  Future<bool> _ensureInit() async {
    if (_initialized) return true;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        linux: LinuxInitializationSettings(defaultActionName: 'Open Chrono'),
      );
      await _plugin.initialize(settings: settings);
      _initialized = true;
      _permission = NotificationPermissionState.denied;
      return true;
    } catch (_) {
      _permission = NotificationPermissionState.unsupported;
      return false;
    }
  }

  @override
  Future<NotificationPermissionState> requestPermission() async {
    final ok = await _ensureInit();
    if (!ok) return NotificationPermissionState.unsupported;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission() ?? true;
      _permission = granted
          ? NotificationPermissionState.granted
          : NotificationPermissionState.denied;
    } catch (_) {
      _permission = NotificationPermissionState.unsupported;
    }
    return _permission;
  }

  @override
  Future<void> schedule(ScheduledNotification notification) async {
    final ok = await _ensureInit();
    if (!ok || _permission != NotificationPermissionState.granted) return;
    _scheduled[notification.id] = notification;
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'chrono_reminders',
          'Chrono Reminders',
          channelDescription: 'Event reminders scheduled by Chrono',
          importance: Importance.defaultImportance,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        linux: LinuxNotificationDetails(),
      );
      await _plugin.show(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        notificationDetails: details,
        payload: notification.key,
      );
    } catch (_) {}
  }

  @override
  Future<void> cancel(int id) async {
    _scheduled.remove(id);
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  @override
  Future<void> cancelAllForEntry(String entryId) async {
    final ids = _scheduled.entries
        .where((e) => e.value.entryId == entryId)
        .map((e) => e.key)
        .toList();
    for (final id in ids) {
      await cancel(id);
    }
  }
}
