import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../components/thread/thread.dart';
import '../constants/notification_types.dart';
import '../constants/shared_preference_keys.dart';
import '../navigation/routes.dart';
import '../services/app_analytics.dart';
import '../services/notification_policy.dart';
import '../services/notification_service.dart';

/// "10 PM" on the hour, "10:30 PM" otherwise. 24-hour locales keep ":00".
String formatMinutes(BuildContext context, int minutes) {
  final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
  final text = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    alwaysUse24HourFormat: use24,
  );
  return minutes % 60 == 0 && !use24 ? text.replaceFirst(':00', '') : text;
}

class SettingsNotificationScreen extends StatefulWidget {
  static const kRouteName = Routes.notifications;
  const SettingsNotificationScreen({super.key});

  @override
  State<SettingsNotificationScreen> createState() =>
      _SettingsNotificationState();
}

class _SettingsNotificationState extends State<SettingsNotificationScreen> {
  final Map<String, bool> _values = {
    kNotificationEnabled: true,
    for (final t in kNotificationTypes) t.prefKey: true,
  };
  SharedPreferences? _prefs;
  bool _quietEnabled = true;
  int _quietStart = NotificationService.defaultQuietStart;
  int _quietEnd = NotificationService.defaultQuietEnd;
  int _dailyMinutes = DailyQuoteTime.defaultMinutes;
  bool _calmNote = false;
  List<String> _paused = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final quiet = await NotificationService.quietHours();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      // Unset keys follow the install's defaults: all on for existing
      // installs, only Quote of the day for new ones.
      for (final key in _values.keys.toList()) {
        _values[key] = NotificationService.isEnabled(prefs, key);
      }
      _quietEnabled = quiet.enabled;
      _quietStart = quiet.start;
      _quietEnd = quiet.end;
      _dailyMinutes = DailyQuoteTime.minutes(prefs);
      _calmNote = CalmMigration.showNote(prefs);
      _paused = PushBackoff.pausedKinds(prefs);
    });
  }

  /// A change made here is the user's own: the backoff and migration notes
  /// have done their job.
  Future<void> _userTookOver(SharedPreferences prefs) async {
    if (_calmNote || _paused.isNotEmpty) {
      setState(() {
        _calmNote = false;
        _paused = const [];
      });
    }
    await CalmMigration.dismissNote(prefs);
    if (PushBackoff.isApplied(prefs)) await PushBackoff.clear(prefs);
  }

  Future<void> _restorePaused() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    final paused = _paused;
    setState(() {
      for (final k in paused) {
        _values[k] = true;
      }
      _paused = const [];
    });
    await PushBackoff.restore(prefs, NotificationService());
    unawaited(NotifProfile.report());
  }

  Future<void> _dismissCalmNote() async {
    setState(() => _calmNote = false);
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await CalmMigration.dismissNote(prefs);
  }

  Future<void> _pickDailyTime() async {
    final previous = _dailyMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: previous ~/ 60, minute: previous % 60),
      helpText: 'Quote of the day arrives at',
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    if (minutes == previous) return;
    if (mounted) setState(() => _dailyMinutes = minutes);
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await prefs.setInt(kDailyQuoteMinutesKey, minutes);
    logAppEvent('notification_time_changed', {
      'kind': NotificationKind.qotdLocal,
      'minutes': minutes,
      'previous': previous,
    });
    await NotificationService().syncDailyQuote();
  }

  /// "Every day at 8 AM, your time", or the end of quiet hours when
  /// they swallow the chosen time.
  String _dailyDescription(BuildContext context) {
    final effective = DailyQuoteTime.effectiveMinutes(
      _dailyMinutes,
      quietEnabled: _quietEnabled,
      quietStart: _quietStart,
      quietEnd: _quietEnd,
    );
    final at = formatMinutes(context, effective);
    return effective == _dailyMinutes
        ? 'Every day at $at, your time \u00b7 Change'
        : 'At $at, when quiet hours end \u00b7 Change';
  }

  /// Same semantics as before: the master switch flips every preference and
  /// (un)subscribes every topic; a single row (un)subscribes its own topic.
  Future<void> _set(String key, bool value) async {
    final service = NotificationService();
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    await _userTookOver(prefs);
    if (key == kNotificationEnabled) {
      setState(() => _values.updateAll((_, _) => value));
      for (final k in _values.keys) {
        await prefs.setBool(k, value);
      }
      try {
        value
            ? await service.subscribeToAllTopic()
            : await service.unsubscribeFromAllTopic();
      } catch (_) {}
      unawaited(NotifProfile.report());
      return;
    }
    setState(() => _values[key] = value);
    // Offline or FCM not ready: the next launch re-subscribes enabled ones.
    await service.setKinds(prefs, {key: value});
    unawaited(NotifProfile.report());
  }

  Future<void> _editQuietHours() async {
    await showQSheet(
      context,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          Future<void> pick(bool start) async {
            final current = start ? _quietStart : _quietEnd;
            final picked = await showTimePicker(
              context: sheet,
              initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
            );
            if (picked == null) return;
            final minutes = picked.hour * 60 + picked.minute;
            setState(() => start ? _quietStart = minutes : _quietEnd = minutes);
            setSheet(() {});
            await _prefs?.setInt(
              start ? kQuietHoursStartKey : kQuietHoursEndKey,
              minutes,
            );
            // The daily quote moves out of the new window.
            unawaited(NotificationService().syncDailyQuote());
          }

          return QSheetFrame(
            title: 'Quiet hours',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'We won’t show notifications on this device during these hours.',
                  style: sheet.qt.body,
                ),
                const SizedBox(height: 12),
                GroupedList(
                  color: sheet.q.bg,
                  children: [
                    GroupedRow(
                      title: 'Quiet hours',
                      trailing: QToggle(
                        value: _quietEnabled,
                        semanticLabel: 'Quiet hours',
                        onChanged: (v) {
                          setState(() => _quietEnabled = v);
                          setSheet(() {});
                          unawaited(
                            _prefs
                                ?.setBool(kQuietHoursEnabledKey, v)
                                .then(
                                  (_) => NotificationService().syncDailyQuote(),
                                ),
                          );
                        },
                      ),
                    ),
                    GroupedRow(
                      title: 'From',
                      trailing: Text(
                        formatMinutes(sheet, _quietStart),
                        style: sheet.qt.rowTitle.copyWith(
                          color: sheet.q.accInk,
                        ),
                      ),
                      onTap: () => pick(true),
                    ),
                    GroupedRow(
                      title: 'To',
                      trailing: Text(
                        formatMinutes(sheet, _quietEnd),
                        style: sheet.qt.rowTitle.copyWith(
                          color: sheet.q.accInk,
                        ),
                      ),
                      onTap: () => pick(false),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Done',
                  onPressed: () => Navigator.of(sheet).pop(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final master = _values[kNotificationEnabled] ?? true;
    final quiet = _quietEnabled
        ? 'Quiet hours ${formatMinutes(context, _quietStart)} – ${formatMinutes(context, _quietEnd)}'
        : 'Quiet hours off';
    return ThreadPage(
      section: JournalSection.reminders,
      title: 'Notifications',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Master switch: a large row on the page, no card.
          Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 0, 18),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    hint: 'Edit quiet hours',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _editQuietHours,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'All notifications',
                            style: context.qt.sectionTitle,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$quiet \u203a',
                            style: context.qt.meta.copyWith(color: t.accInk),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                QToggle(
                  value: master,
                  large: true,
                  semanticLabel: 'All notifications',
                  onChanged: (v) => _set(kNotificationEnabled, v),
                ),
              ],
            ),
          ),
          if (_paused.isNotEmpty)
            _Note(
              text:
                  'Paused: recent notifications went unopened, so you now '
                  'get just Quote of the day.',
              action: 'Turn them back on',
              onAction: _restorePaused,
            )
          else if (_calmNote)
            _Note(
              text:
                  'We trimmed notifications to one quote a day. Turn on '
                  'more below.',
              action: 'OK',
              onAction: _dismissCalmNote,
            ),
          for (final group in NotificationGroup.values) ...[
            const SizedBox(height: 18),
            SectionOverline(group.label),
            IgnorePointer(
              ignoring: !master,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: master ? 1 : 0.5,
                child: GroupedList(
                  children: [
                    for (final type in notificationTypesIn(group))
                      GroupedRow(
                        title: type.title,
                        description: type.prefKey == kNotificationQuoteOfTheDay
                            ? _dailyDescription(context)
                            : type.schedule,
                        onTap: type.prefKey == kNotificationQuoteOfTheDay
                            ? _pickDailyTime
                            : null,
                        isNew: type.isNew,
                        trailing: QToggle(
                          value: _values[type.prefKey] ?? true,
                          semanticLabel: type.title,
                          onChanged: (v) => _set(type.prefKey, v),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          GroupedList(
            children: [
              GroupedRow(
                title: 'See past messages',
                description: 'Everything we’ve sent you',
                chevron: true,
                onTap: () => context.push(Routes.pastMessages),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The one-line note above the toggles: why something changed, and the one
/// action that undoes or acknowledges it.
class _Note extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onAction;

  const _Note({
    required this.text,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: QCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: context.qt.meta.copyWith(color: context.q.mute),
              ),
            ),
            QTextButton(label: action, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}
