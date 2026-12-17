import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/database.dart';
import '../data/repo.dart';
import '../logic/reminder_actions.dart';
import 'quick_access.dart';
import 'reminder_actions_handler.dart';

/// Local notifications for task reminders and the focus timer.
///
/// Reminders use exact alarms when the system allows them (USE_EXACT_ALARM on Android 13+,
/// SCHEDULE_EXACT_ALARM on 12) and fall back to inexact ones otherwise. The plugin's boot
/// receiver restores them after a reboot or an app update.
class Reminders implements ReminderScheduler {
  Reminders._();

  static final Reminders instance = Reminders._();

  static const int focusNotificationId = 1;

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _taskDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'lifeos_reminders',
      'Task reminders',
      channelDescription: 'Reminders you set on tasks',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_lifeos',
      // Handled in the background (see reminder_actions_handler.dart) without opening the app.
      actions: [
        AndroidNotificationAction(kActionMarkDone, 'Mark done'),
        AndroidNotificationAction(kActionSnooze, 'Snooze 10 min'),
        AndroidNotificationAction(kActionSnoozeHour, '1 hour'),
      ],
    ),
  );

  static const _focusDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'lifeos_focus',
      'Focus timer',
      channelDescription: 'Tells you when a focus session ends',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_lifeos',
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// [foreground] is true in the app's main isolate, which also handles taps on a reminder
  /// (open the task) and registers the background handler for its action buttons.
  Future<void> init({bool foreground = false}) async {
    if (_ready) return;
    try {
      tz_data.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_lifeos')),
        onDidReceiveNotificationResponse: foreground ? _onTap : null,
        onDidReceiveBackgroundNotificationResponse: foreground ? onReminderAction : null,
      );
      _ready = true;
    } catch (e) {
      debugPrint('notifications init failed: $e');
    }
  }

  static void _onTap(NotificationResponse r) {
    final id = taskIdFromPayload(r.payload);
    if (id != null && r.actionId == null) QuickAccess.dispatch('task:$id');
  }

  bool _launchHandled = false;

  /// The task whose reminder was tapped to start the app, once.
  Future<String?> launchTaskId() async {
    if (_launchHandled) return null;
    _launchHandled = true;
    await init();
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      final r = details.notificationResponse;
      if (r == null || r.actionId != null) return null;
      return taskIdFromPayload(r.payload);
    } catch (_) {
      return null;
    }
  }

  /// Asks for POST_NOTIFICATIONS (Android 13+). Returns whether notifications are allowed.
  Future<bool> ensurePermission() async {
    await init();
    try {
      final android = _android;
      if (android == null) return false;
      if (await android.areNotificationsEnabled() ?? false) return true;
      return await android.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> notificationsAllowed() async {
    await init();
    try {
      return await _android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> exactAlarmsAllowed() async {
    await init();
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Stable notification id for a task (String.hashCode is not stable across runs).
  static int idForTask(String taskId) {
    var h = 0x811c9dc5;
    for (final c in 'task:$taskId'.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0x7fffffff;
    }
    // Keep clear of the fixed ids below 100.
    return h < 100 ? h + 100 : h;
  }

  Future<void> _schedule(int id, String title, String body, DateTime when, NotificationDetails details, {String? payload}) async {
    await init();
    if (!_ready || !when.isAfter(DateTime.now())) return;
    final at = tz.TZDateTime.from(when, tz.UTC);
    final exact = await exactAlarmsAllowed();
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: at,
        notificationDetails: details,
        payload: payload,
        androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on PlatformException catch (e) {
      if (!exact) rethrow;
      debugPrint('exact alarm refused ($e), using an inexact one');
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: at,
        notificationDetails: details,
        payload: payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> _cancel(int id) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('cancel notification failed: $e');
    }
  }

  @override
  Future<void> syncTask(TaskRow task) async {
    final id = idForTask(task.id);
    await _cancel(id);
    final at = task.reminderAt;
    if (task.isCompleted || at == null || !at.isAfter(DateTime.now())) return;
    try {
      await _schedule(id, task.title, _taskBody(task), at, _taskDetails, payload: reminderPayload(task.id));
    } catch (e) {
      debugPrint('schedule reminder failed: $e');
    }
  }

  String _taskBody(TaskRow t) {
    final notes = t.description?.trim() ?? '';
    return notes.isEmpty ? 'Task reminder' : notes;
  }

  @override
  Future<void> cancelTask(String taskId) => _cancel(idForTask(taskId));

  /// Re-registers every pending task reminder (after start-up and after a backup import). Open
  /// tasks whose reminder already fired are left alone, so a notification still waiting to be
  /// read stays there.
  Future<void> syncAll(List<TaskRow> tasks) async {
    for (final t in tasks) {
      final at = t.reminderAt;
      if (at != null && (t.isCompleted || at.isAfter(DateTime.now()))) await syncTask(t);
    }
  }

  Future<void> scheduleFocusEnd(DateTime when, int minutes) async {
    try {
      await _schedule(focusNotificationId, 'Focus session complete', '$minutes minutes done. Time for a break.', when, _focusDetails);
    } catch (e) {
      debugPrint('schedule focus alarm failed: $e');
    }
  }

  Future<void> cancelFocusEnd() => _cancel(focusNotificationId);

  Future<void> showTest() async {
    await init();
    if (!_ready) return;
    await _plugin.show(
      id: 2,
      title: 'Reminders are on',
      body: 'Task reminders will appear like this, with Mark done and Snooze.',
      notificationDetails: _taskDetails,
    );
  }
}
