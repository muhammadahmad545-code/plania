// Plania with made-up data in memory, for README screenshots (scripts/screenshots.sh).
// The released app starts at lib/main.dart, so nothing here is part of it.
import 'dart:async';

import 'package:basalt/basalt.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plania/app.dart';
import 'package:plania/logic/dates.dart';
import 'package:plania/logic/rules.dart';
import 'package:plania/providers.dart';
import 'package:plania/ui/expenses.dart';
import 'package:plania/ui/goals.dart';
import 'package:plania/ui/habits.dart';
import 'package:plania/ui/insights.dart';
import 'package:plania/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The screen to open comes from `adb shell am start … --es route <name>`; `<name>-dark` uses the dark theme.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final route = binding.platformDispatcher.defaultRouteName.replaceAll('/', '');
  final dark = route.endsWith('-dark');
  final screen = dark ? route.substring(0, route.length - 5) : route;

  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('onboarded', true);
  await prefs.setString('theme_mode', dark ? 'dark' : 'light');
  await prefs.setString('currency', 'Rs');
  await BasaltAppearanceController.load();
  final db = AppDatabase(NativeDatabase.memory());
  await _seed(LifeRepo(db));

  final container = ProviderContainer(
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      dbProvider.overrideWithValue(db),
      reminderSchedulerProvider.overrideWithValue(const NoReminders()),
    ],
  );
  runApp(UncontrolledProviderScope(container: container, child: const PlaniaApp()));

  // The tab bar starts on Home, so switch only once it is on screen.
  final shell = await _waitForShell();
  if (!shell.mounted) return;
  final tabs = container.read(tabControllerProvider);
  Widget? page;
  switch (screen) {
    case 'tasks':
      tabs.index = 1;
    case 'notes':
      tabs.index = 2;
    case 'calendar':
      tabs.index = 3;
    case 'habits':
      page = const HabitsPage();
    case 'expenses':
      page = const ExpensesPage();
    case 'goals':
      page = const GoalsPage();
    case 'insights':
      page = const InsightsPage();
  }
  final open = page;
  if (open != null) unawaited(Navigator.of(shell).push(MaterialPageRoute<void>(builder: (_) => open)));
}

Future<BuildContext> _waitForShell() async {
  while (true) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    BuildContext? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget is HomeShell) {
        found = e;
      } else {
        e.visitChildren(visit);
      }
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    final shell = found;
    if (shell != null) return shell;
  }
}

Future<void> _seed(LifeRepo repo) async {
  final now = DateTime.now();
  final today = dateOnly(now);
  DateTime at(int day, [int hour = 0, int minute = 0]) =>
      DateTime(today.year, today.month, today.day + day, hour, minute);

  Future<String> task(String title, {DateTime? due, int priority = 1, String? category, String repeat = 'none', DateTime? remind}) =>
      repo.saveTask(
        TasksCompanion(
          title: Value(title),
          dueDate: Value(due),
          priority: Value(priority),
          project: Value(category),
          recurrence: Value(repeat),
          isRecurring: Value(repeat != 'none'),
          reminderAt: Value(remind),
        ),
      );

  final slides = await task('Finish the demo slides', due: at(0, 15), priority: 3, category: 'Work', remind: at(0, 14));
  for (final s in ['Outline', 'Screenshots', 'Practise once']) {
    await repo.addSubtask(slides, s);
  }
  final subtasks = (await repo.allTasks()).where((t) => t.parentId == slides).toList();
  await repo.setTaskDone(subtasks.firstWhere((t) => t.title == 'Outline').id, true);
  await repo.setTaskDone(subtasks.firstWhere((t) => t.title == 'Screenshots').id, true);
  await task('Pay the electricity bill', due: at(0), priority: 2, category: 'Personal', repeat: 'monthly');
  await task('Buy milk and eggs', due: at(0), category: 'Grocery');
  await task('Review pull requests', due: at(1, 11), category: 'Work', repeat: 'weekdays', remind: at(1, 10, 50));
  await task('Maths assignment 4', due: at(2), priority: 2, category: 'School');
  await task('Call the dentist', due: at(4, 10), category: 'Personal');
  await task('Change the water filter', due: at(9), category: 'Personal', repeat: 'every:3:month');
  await task('Learn one new recipe');

  // A week of finished tasks for the insights.
  const done = [2, 3, 1, 4, 2, 3, 1];
  for (var d = 0; d < done.length; d++) {
    for (var i = 0; i < done[d]; i++) {
      final when = d == 0 ? now.subtract(const Duration(minutes: 40)) : at(-d, 10 + i * 2, 15);
      final id = await task(['Water the plants', 'Reply to the bank', 'Book the bus', 'Tidy the desk'][i], due: dateOnly(when));
      await repo.setTaskDone(id, true, now: when);
    }
  }

  Future<void> event(String title, DateTime start, DateTime end, {String? place, bool allDay = false}) => repo.saveEvent(
        CalendarEventsCompanion(
          title: Value(title),
          startTime: Value(start),
          endTime: Value(end),
          location: Value(place),
          isAllDay: Value(allDay),
        ),
      );
  await event('Team stand-up', at(0, 11), at(0, 11, 30), place: 'Online');
  await event('Lunch with Sara', at(0, 13, 30), at(0, 14, 30), place: 'Food Street');
  await event('Product demo', at(1, 16), at(1, 17));
  await event('Trip to Murree', at(5), at(7, 23, 59), allDay: true);
  await event('Dentist', at(-3, 10), at(-3, 11));
  await event('Cricket', at(-6, 17), at(-6, 19));
  await event('Cricket', at(8, 17), at(8, 19));

  // Habit name -> how many days back it was done, and days missed.
  for (final (name, length, missed) in [
    ('Read 20 pages', 23, {25, 26}),
    ('Walk 30 minutes', 12, {2, 9}),
    ('Drink 8 glasses of water', 9, <int>{}),
  ]) {
    final id = await repo.saveHabit(name: name);
    for (var d = name.startsWith('Walk') ? 1 : 0; d < length; d++) {
      if (!missed.contains(d)) await repo.setHabitDone(id, at(-d), true);
    }
  }

  Future<void> spend(String what, double amount, String category, DateTime day, {bool income = false}) =>
      repo.saveExpense(description: what, amount: amount, category: category, date: day, isIncome: income);
  for (var m = 5; m >= 0; m--) {
    final month = addMonths(today, -m);
    DateTime on(int day) => DateTime(month.year, month.month, day, 12);
    final entries = [
      ('Salary', 85000.0, 'Salary', 1, true),
      ('House rent', 22000.0, 'Bills', 2, false),
      ('Weekly groceries', 6400.0 + m * 310, 'Groceries', 4, false),
      ('Petrol', 3500.0 + m * 150, 'Transport', 6, false),
      ('Electricity bill', 4800.0 + m * 620, 'Bills', 9, false),
      ('Dinner with friends', 2650.0, 'Food', 12, false),
      ('Weekly groceries', 5900.0, 'Groceries', 15, false),
      ('Online course', 3200.0, 'Education', 16, false),
    ];
    for (final (what, amount, category, day, income) in entries) {
      if (!on(day).isAfter(now)) await spend(what, amount, category, on(day), income: income);
    }
  }
  for (final (category, limit) in [('Groceries', 15000.0), ('Food', 3000.0), ('Transport', 6000.0)]) {
    await repo.setBudget(category, addMonths(today, -5), limit);
  }

  await repo.saveGoal(
    title: 'Run a 10K',
    description: 'Feel fit before summer',
    targetDate: at(75),
    progress: 0,
    milestones: encodeMilestones(const [CheckItem('Run 3 km', done: true), CheckItem('Run 5 km', done: true), CheckItem('Run 8 km')]),
    completed: false,
  );
  await repo.saveGoal(title: 'Save for a laptop', targetDate: at(120), progress: 0.45, milestones: '', completed: false);
  await repo.saveNote(
    title: 'Packing list',
    content: 'For the Murree trip',
    checklist: encodeChecklist(const [CheckItem('Warm jacket', done: true), CheckItem('Charger'), CheckItem('Torch')]),
    pinned: true,
  );
  await repo.saveNote(title: 'App ideas', content: 'A weekly summary on Sunday evening', checklist: '', pinned: false);
  await repo.addFocusSession(plannedMinutes: 25, minutes: 25, completed: true, startedAt: now.subtract(const Duration(minutes: 70)), endedAt: now.subtract(const Duration(minutes: 45)));
}
