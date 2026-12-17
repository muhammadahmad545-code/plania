import 'package:basalt/basalt.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' hide Table, Column;
import 'package:flutter_test/flutter_test.dart';
import 'package:plania/app.dart';
import 'package:plania/data/database.dart';
import 'package:plania/data/repo.dart';
import 'package:plania/logic/assistant.dart';
import 'package:plania/logic/dates.dart';
import 'package:plania/logic/rules.dart';
import 'package:plania/ui/common.dart';

void main() {
  group('amounts', () {
    test('a decimal comma is not a thousands comma', () {
      expect(parseAmount('12,50'), 12.5);
      expect(parseAmount('12,5'), 12.5);
      expect(parseAmount('1.250,50'), 1250.5);
      expect(parseAmount('1,250'), 1250);
      expect(parseAmount('1,250.50'), 1250.5);
      expect(parseAmount('1,234,567'), 1234567);
    });

    test('amount fields keep their decimals', () {
      expect(amountText(100), '100');
      expect(amountText(12.5), '12.50');
    });
  });

  group('events', () {
    test('an event that ends at midnight is not on the next day', () {
      final start = DateTime(2026, 12, 17, 22);
      final end = DateTime(2026, 12, 18);
      expect(touchesDay(start, end, DateTime(2026, 12, 17)), isTrue);
      expect(touchesDay(start, end, DateTime(2026, 12, 18)), isFalse);
      expect(touchesDay(start, DateTime(2026, 12, 18, 1), DateTime(2026, 12, 18)), isTrue);
      expect(touchesDay(end, end, DateTime(2026, 12, 18)), isTrue);
    });
  });

  test('the assistant does not read "latest" as "late"', () {
    expect(Assistant.topicFor('my latest notes'), AssistantTopic.notes);
    expect(Assistant.topicFor('am I late with anything?'), AssistantTopic.overdue);
  });

  group('repeating tasks', () {
    late AppDatabase db;
    late LifeRepo repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = LifeRepo(db);
    });
    tearDown(() => db.close());

    Future<TaskRow> openTask() async =>
        (await repo.allTasks()).singleWhere((t) => !t.isCompleted && t.parentId == null);

    test('the 31st comes back after a short month', () async {
      final id = await repo.saveTask(
        TasksCompanion(title: const Value('Pay rent'), dueDate: Value(DateTime(2026, 1, 31)), recurrence: const Value('monthly')),
      );
      await repo.setTaskDone(id, true, now: DateTime(2026, 1, 31, 10));
      final feb = await openTask();
      expect(feb.dueDate, DateTime(2026, 2, 28));
      await repo.setTaskDone(feb.id, true, now: DateTime(2026, 2, 28, 10));
      expect((await openTask()).dueDate, DateTime(2026, 3, 31));
    });

    test('rounds that were missed are skipped', () {
      final now = DateTime(2026, 12, 17, 10);
      expect(nextRound(DateTime(2026, 12, 10), 'daily', now), DateTime(2026, 12, 17));
      expect(nextRound(DateTime(2026, 12, 1), 'weekly', now), DateTime(2026, 12, 22));
      expect(nextRound(DateTime(2026, 12, 20), 'weekly', now), DateTime(2026, 12, 27));
    });

    test('a snooze does not move later reminders', () async {
      final at = DateTime(2026, 12, 17, 9);
      final id = await repo.saveTask(
        TasksCompanion(title: const Value('Stretch'), dueDate: Value(at), reminderAt: Value(at), recurrence: const Value('daily')),
      );
      await repo.snoozeFromReminder(id, at, by: const Duration(hours: 1));
      await repo.snoozeFromReminder(id, DateTime(2026, 12, 17, 10), by: const Duration(hours: 1));
      expect((await repo.task(id))!.reminderAt, DateTime(2026, 12, 17, 11));
      await repo.setTaskDone(id, true, now: DateTime(2026, 12, 17, 11, 5));
      final next = await openTask();
      expect(next.reminderAt, DateTime(2026, 12, 18, 9));
      expect(next.snoozedFrom, isNull);
    });

    test('the next round has the subtasks, unticked; undo removes it once', () async {
      final now = DateTime(2026, 12, 17, 10);
      final id = await repo.saveTask(
        TasksCompanion(title: const Value('Clean'), dueDate: Value(DateTime(2026, 12, 17)), recurrence: const Value('weekly')),
      );
      await repo.addSubtask(id, 'Kitchen');
      final sub = (await repo.allTasks()).singleWhere((t) => t.parentId == id);
      await repo.setTaskDone(sub.id, true, now: now);
      await repo.setTaskDone(id, true, now: now);
      final next = await openTask();
      final copy = (await repo.allTasks()).singleWhere((t) => t.parentId == next.id);
      expect(copy.title, 'Kitchen');
      expect(copy.isCompleted, isFalse);

      await repo.setTaskDone(id, false, now: now);
      expect((await repo.allTasks()).map((t) => t.id).toSet(), {id, sub.id});
    });

    test('a next round that was edited survives undo and is not doubled', () async {
      final now = DateTime(2026, 12, 17, 10);
      final id = await repo.saveTask(
        TasksCompanion(title: const Value('Clean'), dueDate: Value(DateTime(2026, 12, 17)), recurrence: const Value('weekly')),
      );
      await repo.setTaskDone(id, true, now: now);
      final next = await openTask();
      await repo.saveTask(const TasksCompanion(description: Value('Windows too')), id: next.id);
      await repo.setTaskDone(id, false, now: now);
      await repo.setTaskDone(id, true, now: now);
      expect((await openTask()).description, 'Windows too');
    });
  });

  testWidgets('leaving a form with changes asks first', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    Widget form() => EditorScaffold(
          title: 'New entry',
          onSave: () {},
          values: () => [text.text],
          children: [TextField(controller: text)],
        );
    await tester.pumpWidget(
      MaterialApp(
        theme: basaltTheme(Brightness.light, kAccent),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => push(context, form()), child: const Text('Open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    // Nothing typed: Back just leaves.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('New entry'), findsNothing);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A long day');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('New entry'), findsNothing);
  });
}
