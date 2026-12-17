import 'dart:convert';

import 'dates.dart';

// Pure helpers shared by the repository, the screens and the assistant. No Flutter imports,
// so everything here is unit-tested directly.

// ---------------------------------------------------------------------------
// Tasks
// ---------------------------------------------------------------------------

const List<String> kPriorityLabels = ['Low', 'Medium', 'High', 'Urgent'];

String priorityLabel(int p) => kPriorityLabels[p.clamp(0, kPriorityLabels.length - 1)];

/// Stored recurrence values ('none', 'daily', 'weekly', 'monthly' come from 1.x).
const List<String> kRecurrences = ['none', 'daily', 'weekdays', 'weekly', 'monthly', 'yearly'];

const List<String> kWeekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// A custom repeat: every [n] days/weeks/months ('every:2:week'), or chosen weekdays ('on:1,3,5',
/// Monday = 1). The simple values in [kRecurrences] stay as they were.
({int n, String unit})? parseEvery(String r) {
  final m = RegExp(r'^every:(\d{1,3}):(day|week|month)$').firstMatch(r);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  return n < 1 ? null : (n: n, unit: m.group(2)!);
}

List<int>? parseOnDays(String r) {
  if (!r.startsWith('on:')) return null;
  final days = r.substring(3).split(',').map(int.tryParse).whereType<int>().where((d) => d >= 1 && d <= 7).toSet().toList()..sort();
  return days.isEmpty ? null : days;
}

String everyValue(int n, String unit) => 'every:$n:$unit';
String onDaysValue(Iterable<int> days) => 'on:${(days.toSet().toList()..sort()).join(',')}';

/// True for any value Plania understands (simple or custom).
bool isValidRecurrence(String r) => kRecurrences.contains(r) || parseEvery(r) != null || parseOnDays(r) != null;

String recurrenceLabel(String r) {
  final every = parseEvery(r);
  if (every != null) {
    if (every.n == 1) return every.unit == 'day' ? 'Daily' : (every.unit == 'week' ? 'Weekly' : 'Monthly');
    return 'Every ${every.n} ${every.unit}s';
  }
  final on = parseOnDays(r);
  if (on != null) return on.length == 7 ? 'Daily' : 'On ${on.map((d) => kWeekdayShort[d - 1]).join(', ')}';
  return switch (r) {
    'daily' => 'Daily',
    'weekdays' => 'Weekdays',
    'weekly' => 'Weekly',
    'monthly' => 'Monthly',
    'yearly' => 'Yearly',
    _ => 'Never',
  };
}

/// [base] plus [months], clamped to the end of short months (Jan 31 -> Feb 28/29). [dayOfMonth]
/// is the day to aim for when [base] was itself clamped (Feb 28 -> Mar 31).
DateTime addMonthsClamped(DateTime base, int months, {int? dayOfMonth}) {
  final first = DateTime(base.year, base.month + months);
  final lastDay = DateTime(first.year, first.month + 1, 0).day;
  final wanted = dayOfMonth ?? base.day;
  final day = wanted > lastDay ? lastDay : wanted;
  return DateTime(first.year, first.month, day, base.hour, base.minute);
}

/// True for repeats that fall on a day of the month (monthly, yearly, every N months).
bool repeatsByMonth(String r) => r == 'monthly' || r == 'yearly' || parseEvery(r)?.unit == 'month';

/// Due date of the round after [due], skipping rounds whose day is already over, so finishing a
/// task that is a week late does not create another late one. [repeatDay] is the day of the month
/// the task was set up with, which keeps "the 31st" on the 31st after a short month.
DateTime nextRound(DateTime due, String recurrence, DateTime now, {int? repeatDay}) {
  final day = repeatDay ?? due.day;
  var d = nextDue(due, recurrence, repeatDay: day);
  while (daysBetween(now, d) < 0 && d.isAfter(due)) {
    final after = nextDue(d, recurrence, repeatDay: day);
    if (!after.isAfter(d)) break;
    d = after;
  }
  return d;
}

/// Next due date for a repeating task. Monthly/yearly clamp to the end of short months
/// (Jan 31 -> Feb 28/29).
DateTime nextDue(DateTime base, String recurrence, {int? repeatDay}) {
  final every = parseEvery(recurrence);
  if (every != null) {
    return switch (every.unit) {
      'day' => addDays(base, every.n),
      'week' => addDays(base, 7 * every.n),
      _ => addMonthsClamped(base, every.n, dayOfMonth: repeatDay),
    };
  }
  final on = parseOnDays(recurrence);
  if (on != null) {
    var d = addDays(base, 1);
    while (!on.contains(d.weekday)) {
      d = addDays(d, 1);
    }
    return d;
  }
  switch (recurrence) {
    case 'daily':
      return addDays(base, 1);
    case 'weekdays':
      var d = addDays(base, 1);
      while (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
        d = addDays(d, 1);
      }
      return d;
    case 'weekly':
      return addDays(base, 7);
    case 'monthly':
      return addMonthsClamped(base, 1, dayOfMonth: repeatDay);
    case 'yearly':
      return addMonthsClamped(base, 12, dayOfMonth: repeatDay);
    default:
      return base;
  }
}

enum DueBucket { overdue, today, upcoming, someday }

DueBucket dueBucket(DateTime? due, DateTime now) {
  if (due == null) return DueBucket.someday;
  final diff = daysBetween(now, due);
  if (diff < 0) return DueBucket.overdue;
  if (diff == 0) return DueBucket.today;
  return DueBucket.upcoming;
}

// ---------------------------------------------------------------------------
// Habits
// ---------------------------------------------------------------------------

/// Consecutive days ending today. If today is not done yet, the streak ending yesterday
/// still counts (it is not broken until the day is over).
int currentStreak(Set<String> days, DateTime today) {
  var d = dateOnly(today);
  if (!days.contains(dayKey(d))) d = addDays(d, -1);
  var n = 0;
  while (days.contains(dayKey(d))) {
    n++;
    d = addDays(d, -1);
  }
  return n;
}

int bestStreak(Set<String> days) {
  final sorted = days.map(parseDayKey).whereType<DateTime>().toList()..sort();
  var best = 0;
  var run = 0;
  DateTime? prev;
  for (final d in sorted) {
    run = (prev != null && daysBetween(prev, d) == 1) ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

// ---------------------------------------------------------------------------
// Checklists (notes) and milestones (goals)
// ---------------------------------------------------------------------------

class CheckItem {
  const CheckItem(this.text, {this.done = false});

  final String text;
  final bool done;

  CheckItem copyWith({String? text, bool? done}) => CheckItem(text ?? this.text, done: done ?? this.done);

  @override
  bool operator ==(Object other) => other is CheckItem && other.text == text && other.done == done;

  @override
  int get hashCode => Object.hash(text, done);
}

List<CheckItem> decodeChecklist(String raw) {
  if (raw.trim().isEmpty) return const [];
  try {
    final list = jsonDecode(raw);
    if (list is! List) return const [];
    return [
      for (final e in list)
        if (e is Map) CheckItem('${e['t'] ?? ''}', done: e['d'] == true),
    ];
  } catch (_) {
    return const [];
  }
}

String encodeChecklist(List<CheckItem> items) {
  final kept = items.where((i) => i.text.trim().isNotEmpty).toList();
  if (kept.isEmpty) return '';
  return jsonEncode([
    for (final i in kept) {'t': i.text.trim(), 'd': i.done},
  ]);
}

/// Goal milestones are stored '|'-separated (1.x format); done ones start with "[x] ".
List<CheckItem> decodeMilestones(String raw) {
  if (raw.trim().isEmpty) return const [];
  return [
    for (final part in raw.split('|'))
      if (part.trim().isNotEmpty)
        part.trim().startsWith('[x] ')
            ? CheckItem(part.trim().substring(4).trim(), done: true)
            : CheckItem(part.trim()),
  ];
}

String encodeMilestones(List<CheckItem> items) => items
    .where((i) => i.text.trim().isNotEmpty)
    .map((i) => '${i.done ? '[x] ' : ''}${i.text.trim().replaceAll('|', '/')}')
    .join('|');

/// Goal progress (0..1): milestone share when there are milestones, otherwise the manual value.
double goalProgress({required String milestones, required double manual, required bool completed}) {
  if (completed) return 1;
  final items = decodeMilestones(milestones);
  if (items.isEmpty) return manual.clamp(0.0, 1.0);
  return items.where((i) => i.done).length / items.length;
}

// ---------------------------------------------------------------------------
// Money
// ---------------------------------------------------------------------------

const List<String> kExpenseCategories = [
  'Food',
  'Groceries',
  'Transport',
  'Shopping',
  'Bills',
  'Health',
  'Entertainment',
  'Education',
  'Other',
];

const List<String> kIncomeCategories = ['Salary', 'Freelance', 'Gift', 'Other'];

/// Parses a user-typed amount ("1,250.50", " 12 "). A comma followed by one or two last digits is
/// the decimal sign, as many keyboards type it ("12,50", "1.250,50"). Returns null for invalid or
/// non-positive values.
double? parseAmount(String input) {
  var cleaned = input.trim().replaceAll(' ', '');
  if (RegExp(r'^[0-9.]*,[0-9]{1,2}$').hasMatch(cleaned)) {
    cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
  } else {
    cleaned = cleaned.replaceAll(',', '');
  }
  final v = double.tryParse(cleaned);
  if (v == null || v.isNaN || v.isInfinite || v <= 0) return null;
  return (v * 100).roundToDouble() / 100;
}

/// An amount as text for an input field: no decimals when it is a whole number.
String amountText(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

// ---------------------------------------------------------------------------
// Recurring expenses and income
// ---------------------------------------------------------------------------

/// How often a recurring entry repeats.
const List<String> kRecurringFrequencies = ['weekly', 'monthly'];

String frequencyLabel(String f) => f == 'weekly' ? 'Weekly' : 'Monthly';

/// The date of occurrence [index] (0 = the start date). Monthly entries keep their day of the
/// month and clamp to the end of short months, so the 31st becomes Feb 28 and then Mar 31 again.
DateTime recurringOccurrence(DateTime start, String frequency, int index) =>
    frequency == 'weekly' ? addDays(start, 7 * index) : addMonthsClamped(start, index);

/// Indexes from [nextIndex] whose day has come (on or before [now]'s day). Capped so a broken
/// start date can never post thousands of entries.
List<int> dueOccurrences(DateTime start, String frequency, int nextIndex, DateTime now, {int cap = 400}) {
  final today = dateOnly(now);
  final out = <int>[];
  for (var i = nextIndex < 0 ? 0 : nextIndex; out.length < cap; i++) {
    if (dateOnly(recurringOccurrence(start, frequency, i)).isAfter(today)) break;
    out.add(i);
  }
  return out;
}

/// The first index from [from] whose day is today or later (used when resuming a paused entry,
/// so the occurrences missed while paused are skipped instead of posted).
int firstOccurrenceFrom(DateTime start, String frequency, int from, DateTime now) {
  final today = dateOnly(now);
  var i = from < 0 ? 0 : from;
  while (dateOnly(recurringOccurrence(start, frequency, i)).isBefore(today) && i < from + 10000) {
    i++;
  }
  return i;
}

/// "Monthly on the 5th" / "Weekly on Monday".
String recurringScheduleLabel(DateTime start, String frequency) {
  if (frequency == 'weekly') {
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return 'Weekly on ${names[start.weekday - 1]}';
  }
  final d = start.day;
  final suffix = (d % 100 >= 11 && d % 100 <= 13) ? 'th' : switch (d % 10) { 1 => 'st', 2 => 'nd', 3 => 'rd', _ => 'th' };
  return d >= 29 ? 'Monthly on the $d$suffix (or the last day)' : 'Monthly on the $d$suffix';
}

// ---------------------------------------------------------------------------
// Task categories (stored in the task's `project` column)
// ---------------------------------------------------------------------------

const List<String> kTaskCategories = ['Personal', 'Work', 'Grocery', 'School', 'General'];
const String kDefaultCategory = 'General';

/// The category of a task: its `project` when that is one of [kTaskCategories], otherwise General
/// (null, and free-form 1.x project names).
String taskCategory(String? project) =>
    project != null && kTaskCategories.contains(project) ? project : kDefaultCategory;

// ---------------------------------------------------------------------------
// Notes to tasks
// ---------------------------------------------------------------------------

final RegExp _bullet = RegExp(r'^(?:[-*•·]\s+|\[\s?\]\s*|\d+[.)]\s+)');

/// Task titles from a note: every non-empty line of the text (list bullets removed), then every
/// unchecked checklist item. Duplicates are kept once, in order.
List<String> noteToTaskTitles(String content, String checklist) {
  final out = <String>[];
  void add(String raw) {
    var t = raw.trim();
    t = t.replaceFirst(_bullet, '').trim();
    if (t.isEmpty || out.contains(t)) return;
    out.add(t.length > 200 ? t.substring(0, 200) : t);
  }

  for (final line in content.split('\n')) {
    // Checked-off text lines ("[x] milk") are already done.
    if (RegExp(r'^\s*\[[xX]\]').hasMatch(line)) continue;
    add(line);
  }
  for (final item in decodeChecklist(checklist)) {
    if (!item.done) add(item.text);
  }
  return out;
}
