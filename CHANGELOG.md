# Changelog

The main changes in each version of Plania, newest first. Signed APKs are on the [releases page](https://github.com/muhammadahmad545-code/plania/releases).

## 2.5.1

- **Amounts with a decimal comma:** `12,50` is saved as 12.50. Before, it became 1,250.
- **Repeating tasks:**
  - the next round brings its subtasks along, unticked;
  - snoozing a reminder no longer moves the reminders of later rounds;
  - a task on the 31st goes back to the 31st after a short month;
  - finishing a late task skips the rounds you already missed instead of creating another late one.
- **Nothing typed is lost:** leaving a form with unsaved changes asks first, a note is saved even if Android closes the app while you write it, and a subtask you typed but did not add is kept.
- **More private:** Plania's data is now left out of Android's cloud backup. Moving to a new phone by cable or Wi-Fi still brings it along on Android 12 and newer. With the app lock on, the recent-apps picture is hidden and screen readers cannot read behind the lock.
- **Calendar:** an event that ends at midnight no longer shows on the next day, and events over several days show their dates.
- **Reminders still waiting in the notification shade** stay there when you open the app.
- **The home-screen widget** stays right for seven days without opening Plania, instead of two.
- Opening Plania from the recent apps no longer repeats an old tile or shortcut tap.
- The phone's own bars match the app theme.

## 2.5

- **Repeat a task any way you like:** besides daily, weekdays, weekly, monthly and yearly, *Custom…* sets every N days, weeks or months (every 2 weeks, every 3 days…) or chosen weekdays (Mon, Wed, Fri).
- **Focus for any length:** step the timer a minute or five at a time instead of only 15, 25, 45 or 60 minutes; sessions of an hour or more count down as 1:30:00.
- **Urdu reads right to left:** task titles and notes, notes, and journal entries switch to right-to-left as soon as you type in Urdu, even with English words mixed in.
- **Snooze for an hour** straight from a task reminder, next to Snooze 10 min.
- **Undo messages leave by themselves** after 5 seconds and can be swiped away left or right.

## 2.4

- **Updates keep going in the background:** after you tap Update you can leave the app or let the phone sleep; the download continues (with progress in the notification shade) and the app shows **Install update** when you come back. A notification says when it is ready.
- **Simpler Updates section:** *Check for updates* shows your version and the app's size, with a proper Check button. The update card shows short release notes before you download and a clear Ready to install step.

## 2.3

- **Appearance, your way:** Settings → Appearance. Theme (system, light, dark), 12 accent colours or any colour from the picker, background tone (neutral, warm, cool, tinted, pure black), font (Inter, Manrope, Space Grotesk, Lora or the system font), text size and bold text, density, corner shape, depth (flat, soft shadows or glass), navigation bar style and animations.
- **Live preview:** the screen redraws itself with your choices before you press Apply; Reset to default is one tap away. Custom colours are adjusted just enough to stay readable in both themes.

## 2.2

Everything TaskNote did now lives in Plania:

- **Task categories**: Personal, Work, Grocery, School and General. Pick one in the task editor;
  the Tasks tab shows each category with its open count and filters by it, together with a
  filter box. Rows show their category.
- **Reminder buttons**: reminders have **Mark done** (completes the task, schedules the next round of
  a repeating one, clears the notification) and **Snooze 10 min**. Both work without opening the
  app; an old notification for a task that is already done changes nothing. Tapping the reminder
  opens the task.
- **Swipe on a task**: right to complete, left to delete. Both have Undo; an undone delete comes back
  with its subtasks and reminder.
- **Notes**: Share sends the title, text and checklist to any app. Turn into tasks makes an open task
  from every line (and every unchecked checklist item), after confirming the count.
- **Task insights** (chart icon on Tasks, or More): done today, the streak of days with at least one
  task done, this week's completion rate, overdue tasks, the last 7 days as bars, and open tasks
  by category. Completed tasks from before 2.2 are counted from their last change. Completion
  history is in backups; older backups rebuild it on import.

## 2.1

- **New logo**: an open planner with spiral rings, a check mark and a bookmark ribbon.
- **Today widget** for the home screen: tasks due today with the first three titles, habits done out
  of the total, and the next event. It updates as soon as you change something in the app, and on its
  own at midnight and when an event ends. While the app lock is on it shows counts and times only.
- **New task tile** in Quick Settings: opens the task editor from anywhere.
- **Launcher shortcuts** (long-press the icon): New task, New note, Start focus.
- **Recurring expenses and income**: mark an entry as repeating weekly or monthly (rent, salary,
  subscriptions). Each occurrence is added on its day, and missed ones are caught up when you open
  Plania, never twice. Expenses > Recurring lists them; tap one to pause, resume or delete it.
- **Encrypted backups**: Export backup asks for a passphrase (or skip it). The file is encrypted
  with AES-256-GCM, with the key derived by PBKDF2-HMAC-SHA256 (210,000 rounds, random salt). Import
  recognises an encrypted file and asks for the passphrase; a wrong one changes nothing. Plain
  backups from 2.0 still import.

## 2.0

- Renamed from **LifeOS** to **Plania** (2.0.1) and rebuilt for one person on one phone: no accounts.
- **Upgrading from 1.x:** 1.x was `com.example.lifeos_ai` with local accounts; 2.0 is `dev.basalt.lifeos`. The database migration keeps all rows, gives them to the one local user, rebuilds habit history from the old streak counters and drops the old accounts table.
