import 'package:basalt/basalt.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../logic/rules.dart';

/// Icon-only button with a label that TalkBack (and the UI tests) can find.
class IconAction extends StatelessWidget {
  const IconAction({super.key, required this.icon, required this.label, required this.onPressed, this.color, this.size});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: Icon(icon, color: color, size: size),
      ),
    );
  }
}

/// Round check used for tasks, habits and checklist items.
class CheckCircle extends StatelessWidget {
  const CheckCircle({super.key, required this.done, required this.onTap, required this.label, this.color});

  final bool done;
  final VoidCallback? onTap;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.basalt;
    final c = color ?? p.accent;
    return Semantics(
      container: true,
      button: true,
      checked: done,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? c : Colors.transparent,
                border: Border.all(color: done ? c : p.textFaint, width: 1.8),
              ),
              child: done ? Icon(Icons.check_rounded, size: 16, color: p.onAccent) : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// A pushed screen in the same style as the tab pages: back arrow, large title, padded list.
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.headerActions = const [],
    required this.children,
    this.floating,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> headerActions;
  final List<Widget> children;
  final Widget? floating;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(actions: actions),
      floatingActionButton: floating,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, 96),
        children: [
          BHeader(title: title, subtitle: subtitle, actions: headerActions),
          ...children,
        ],
      ),
    );
  }
}

/// Form screen: app bar with a title and a primary action, scrollable fields. Going back with
/// unsaved changes asks first.
class EditorScaffold extends StatefulWidget {
  const EditorScaffold({
    super.key,
    required this.title,
    required this.children,
    this.onSave,
    this.saveLabel = 'Save',
    this.actions = const [],
    required this.values,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;
  final String saveLabel;
  final List<Widget> actions;

  /// What the form holds right now. Compared with what it held when it opened.
  final List<Object?> Function() values;

  @override
  State<EditorScaffold> createState() => _EditorScaffoldState();
}

class _EditorScaffoldState extends State<EditorScaffold> {
  late final List<Object?> _opened;

  @override
  void initState() {
    super.initState();
    _opened = widget.values();
  }

  Future<void> _leave() async {
    if (!listEquals(_opened, widget.values())) {
      final ok = await bConfirm(
        context,
        title: 'Discard changes?',
        message: 'What you changed here has not been saved.',
        confirmLabel: 'Discard',
        danger: true,
      );
      if (!ok || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            ...widget.actions,
            if (widget.onSave != null)
              Padding(
                padding: const EdgeInsets.only(right: Gap.sm),
                child: TextButton(onPressed: widget.onSave, child: Text(widget.saveLabel)),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxxl),
            children: widget.children,
          ),
        ),
      ),
    );
  }
}

/// Small label above a form control.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.basalt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.lg, Gap.xs, Gap.sm),
      child: Text(text.toUpperCase(), style: BasaltType.overline.copyWith(color: p.textFaint)),
    );
  }
}

/// Horizontal wrap of chips.
class ChipWrap extends StatelessWidget {
  const ChipWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: children);
}

/// A tappable field-like row that opens a picker (date, time, ...).
class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.icon, required this.label, required this.onTap, this.onClear});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.basalt;
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md), side: BorderSide(color: p.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: p.textMuted),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(label, style: BasaltType.body.copyWith(color: p.text)),
                ),
              ),
              if (onClear != null) IconAction(icon: Icons.close_rounded, label: 'Clear $label', onPressed: onClear, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Switch row in a card.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, this.subtitle, required this.value, required this.onChanged, this.icon});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return BListRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: Switch(value: value, onChanged: onChanged),
    );
  }
}

Future<DateTime?> pickDate(BuildContext context, DateTime? initial) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: DateTime(now.year - 20),
    lastDate: DateTime(now.year + 20),
  );
}

Future<TimeOfDay?> pickTime(BuildContext context, TimeOfDay? initial) =>
    showTimePicker(context: context, initialTime: initial ?? const TimeOfDay(hour: 9, minute: 0));

/// Bottom sheet with a title, content and keyboard-aware padding.
Future<T?> showFormSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final p = ctx.basalt;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.xl - 4, 0, Gap.xl - 4, Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: BasaltType.title.copyWith(color: p.text)),
              const SizedBox(height: Gap.lg),
              builder(ctx),
            ],
          ),
        ),
      );
    },
  );
}

/// Primary floating "New ..." button.
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        heroTag: label,
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded),
        label: Text(label),
      );
}

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: (_) => page));

/// Right to left for text that starts with Urdu or Arabic letters, so Urdu notes and tasks read
/// from the right even when they contain English words or numbers.
TextDirection textDirectionFor(String text) {
  for (final r in text.runes) {
    if ((r >= 0x0600 && r <= 0x06FF) || (r >= 0x0750 && r <= 0x077F) || (r >= 0xFB50 && r <= 0xFEFF)) return TextDirection.rtl;
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) return TextDirection.ltr;
  }
  return TextDirection.ltr;
}

/// A custom repeat: every N days, weeks or months, or on chosen weekdays. Returns the stored value.
Future<String?> pickCustomRepeat(BuildContext context, String current) {
  final every = parseEvery(current);
  final on = parseOnDays(current);
  var byDays = on != null;
  var n = every?.n ?? 2;
  var unit = every?.unit ?? 'week';
  final days = <int>{...?on};
  return showFormSheet<String>(
    context,
    title: 'Custom repeat',
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final p = ctx.basalt;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ChipWrap(children: [
              BChip(label: 'Every few days, weeks or months', selected: !byDays, onTap: () => set(() => byDays = false)),
              BChip(label: 'On chosen days', selected: byDays, onTap: () => set(() => byDays = true)),
            ]),
            const SizedBox(height: Gap.md),
            if (!byDays) ...[
              Row(children: [
                IconButton(tooltip: 'Less', onPressed: n > 1 ? () => set(() => n--) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
                Expanded(child: Text('Every $n', textAlign: TextAlign.center, style: BasaltType.heading.copyWith(color: p.text))),
                IconButton(tooltip: 'More', onPressed: n < 99 ? () => set(() => n++) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
              ]),
              ChipWrap(children: [
                for (final u in const ['day', 'week', 'month'])
                  BChip(label: n == 1 ? u : '${u}s', selected: unit == u, onTap: () => set(() => unit = u)),
              ]),
            ] else
              ChipWrap(children: [
                for (var d = 1; d <= 7; d++)
                  BChip(
                    label: kWeekdayShort[d - 1],
                    selected: days.contains(d),
                    onTap: () => set(() => days.contains(d) ? days.remove(d) : days.add(d)),
                  ),
              ]),
            const SizedBox(height: Gap.lg),
            BButton(
              label: 'Use this repeat',
              expand: true,
              onPressed: byDays && days.isEmpty ? null : () => Navigator.pop(ctx, byDays ? onDaysValue(days) : everyValue(n, unit)),
            ),
          ],
        );
      },
    ),
  );
}
