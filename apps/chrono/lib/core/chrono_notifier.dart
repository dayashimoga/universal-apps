import 'chrono_notifier_stub.dart'
    if (dart.library.js_interop) 'chrono_notifier_web.dart'
    if (dart.library.io) 'chrono_notifier_native.dart' as platform;

enum NotificationPermissionState { granted, denied, unsupported }

class ScheduledNotification {
  const ScheduledNotification({
    required this.id,
    required this.entryId,
    required this.key,
    required this.title,
    required this.body,
    required this.scheduledAt,
  });

  final int id;
  final String entryId;
  final String key;
  final String title;
  final String body;
  final DateTime scheduledAt;
}

abstract interface class ChronoNotifier {
  NotificationPermissionState get permissionState;
  Future<NotificationPermissionState> requestPermission();
  Future<void> schedule(ScheduledNotification notification);
  Future<void> cancel(int id);
  Future<void> cancelAllForEntry(String entryId);
  List<ScheduledNotification> get scheduled;
}

/// Pure in-memory notifier adapter used for deterministic unit tests and fallback runs.
class InMemoryChronoNotifier implements ChronoNotifier {
  InMemoryChronoNotifier({
    this.initialPermission = NotificationPermissionState.granted,
  }) : _permission = initialPermission;

  final NotificationPermissionState initialPermission;
  NotificationPermissionState _permission;
  final Map<int, ScheduledNotification> _scheduled = {};
  final List<int> canceledIds = [];

  @override
  NotificationPermissionState get permissionState => _permission;

  @override
  List<ScheduledNotification> get scheduled => List.unmodifiable(_scheduled.values);

  @override
  Future<NotificationPermissionState> requestPermission() async => _permission;

  void setPermissionForTest(NotificationPermissionState next) {
    _permission = next;
  }

  @override
  Future<void> schedule(ScheduledNotification notification) async {
    if (_permission != NotificationPermissionState.granted) return;
    _scheduled[notification.id] = notification;
  }

  @override
  Future<void> cancel(int id) async {
    _scheduled.remove(id);
    canceledIds.add(id);
  }

  @override
  Future<void> cancelAllForEntry(String entryId) async {
    final toRemove = _scheduled.entries
        .where((e) => e.value.entryId == entryId)
        .map((e) => e.key)
        .toList();
    for (final id in toRemove) {
      _scheduled.remove(id);
      canceledIds.add(id);
    }
  }
}

ChronoNotifier createDefaultChronoNotifier() => platform.createPlatformChronoNotifier();
