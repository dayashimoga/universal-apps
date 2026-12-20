import 'dart:async';
import 'dart:js_interop';
import 'chrono_notifier.dart';

@JS('Notification')
external _WebNotificationCtor? get _notificationCtor;

extension type _WebNotificationCtor(JSObject _) implements JSObject {
  external JSString get permission;
  external JSPromise<JSString> requestPermission();
}

@JS('Notification')
extension type _WebNotification._(JSObject _) implements JSObject {
  external factory _WebNotification(JSString title, _WebNotificationOptions options);
}

extension type _WebNotificationOptions._(JSObject _) implements JSObject {
  external factory _WebNotificationOptions({JSString body, JSString tag});
}

ChronoNotifier createPlatformChronoNotifier() => WebChronoNotifier();

/// Web Notifications API adapter backed by `dart:js_interop`.
class WebChronoNotifier implements ChronoNotifier {
  final Map<int, ScheduledNotification> _scheduled = {};
  final Map<int, Timer> _timers = {};

  @override
  List<ScheduledNotification> get scheduled => List.unmodifiable(_scheduled.values);

  @override
  NotificationPermissionState get permissionState {
    final ctor = _notificationCtor;
    if (ctor == null) return NotificationPermissionState.unsupported;
    try {
      final raw = ctor.permission.toDart;
      if (raw == 'granted') return NotificationPermissionState.granted;
      return NotificationPermissionState.denied;
    } catch (_) {
      return NotificationPermissionState.unsupported;
    }
  }

  @override
  Future<NotificationPermissionState> requestPermission() async {
    final ctor = _notificationCtor;
    if (ctor == null) return NotificationPermissionState.unsupported;
    try {
      final res = (await ctor.requestPermission().toDart).toDart;
      return res == 'granted'
          ? NotificationPermissionState.granted
          : NotificationPermissionState.denied;
    } catch (_) {
      return NotificationPermissionState.unsupported;
    }
  }

  @override
  Future<void> schedule(ScheduledNotification notification) async {
    await cancel(notification.id);
    if (permissionState != NotificationPermissionState.granted) return;
    _scheduled[notification.id] = notification;
    final delay = notification.scheduledAt.difference(DateTime.now());
    final wait = delay.isNegative ? Duration.zero : delay;
    if (wait.inDays > 14) return;
    _timers[notification.id] = Timer(wait, () {
      _timers.remove(notification.id);
      _scheduled.remove(notification.id);
      try {
        _WebNotification(
          notification.title.toJS,
          _WebNotificationOptions(
            body: notification.body.toJS,
            tag: notification.key.toJS,
          ),
        );
      } catch (_) {}
    });
  }

  @override
  Future<void> cancel(int id) async {
    _timers.remove(id)?.cancel();
    _scheduled.remove(id);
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
