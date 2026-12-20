import 'package:chrono/core/chrono_notifier.dart';
import 'package:chrono/core/date_math.dart';
import 'package:chrono/core/reminder_queue.dart';
import 'package:chrono/data/chrono_repository.dart';
import 'package:chrono/data/chrono_storage_contract.dart';
import 'package:chrono/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ChronoReminderEngine schedules, updates, completes, and cancels OS notifications on CRUD',
      () async {
    final notifier = InMemoryChronoNotifier(
      initialPermission: NotificationPermissionState.granted,
    );
    final repo = ChronoRepository(
      storage: InMemoryChronoStorage(),
      notifier: notifier,
      seedDefaultsIfEmpty: false,
    );

    final entry = repo.addEntry(
      title: 'Orbital Launch Review',
      date: CivilDate(DateTime.now().year + 1, 1, 15),
      kind: EntryKind.event,
      hour: 10,
      minute: 30,
      reminderMinutes: 15,
      location: 'Room 4B',
    );
    await Future<void>.delayed(Duration.zero);
    expect(notifier.scheduled, hasLength(1));
    expect(notifier.scheduled.first.title, 'Orbital Launch Review');
    final firstId = notifier.scheduled.first.id;

    repo.updateEntry(entry.copyWith(title: 'Updated Launch Review'));
    await Future<void>.delayed(Duration.zero);
    expect(notifier.canceledIds, contains(firstId));
    expect(notifier.scheduled, hasLength(1));
    expect(notifier.scheduled.first.title, 'Updated Launch Review');

    repo.toggleTaskCompleted(entry.id);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.scheduled, isEmpty);

    repo.toggleTaskCompleted(entry.id);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.scheduled, hasLength(1));

    repo.deleteEntry(entry.id);
    await Future<void>.delayed(Duration.zero);
    expect(notifier.scheduled, isEmpty);
    expect(
      ChronoReminderEngine.notificationIdForKey('a@b@15'),
      equals(ChronoReminderEngine.notificationIdForKey('a@b@15')),
    );
  });

  testWidgets('Settings surfaces permission states and zero RenderFlex overflows across 3 viewports',
      (tester) async {
    final sizes = [
      const Size(1440, 900),
      const Size(800, 600),
      const Size(390, 844),
    ];

    for (final state in NotificationPermissionState.values) {
      final notifier = InMemoryChronoNotifier(initialPermission: state);
      final repo = ChronoRepository(
        storage: InMemoryChronoStorage(),
        notifier: notifier,
      );

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChronoApp(
            key: ValueKey('${state.name}-${size.width.toInt()}'),
            repository: repo,
          ),
        );
        await tester.pumpAndSettle();

        final plannerBtn = find.text('Planner & Studio').first;
        await tester.tap(plannerBtn);
        await tester.pumpAndSettle();

        expect(find.text('Permission: ${state.name}'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
