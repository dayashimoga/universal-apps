import 'chrono_notifier.dart';

ChronoNotifier createPlatformChronoNotifier() =>
    InMemoryChronoNotifier(initialPermission: NotificationPermissionState.unsupported);
