import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../services/user_reports.dart';
import '../../theme/app_theme.dart';
import '../feedback_sheet.dart' show kReportThanks;
import 'q_controls.dart';
import 'q_pills.dart';
import 'q_sheet.dart';
import 'thread_message.dart';

Future<void> showReportSheet(BuildContext context, ThreadMessage message) =>
    showReportSheetFor(context, ReportTarget.message(message));

/// The report sheet for anything [target] describes (a line, a series
/// entry…).
Future<void> showReportSheetFor(BuildContext context, ReportTarget target) {
  final screen = currentScreen(context);
  return showQSheet(
    context,
    builder: (_) => ReportSheet(target: target, screen: screen),
  );
}

const _other = 'Something else';

/// What a report is about: the backend's content type and id, the reasons
/// offered, and how the item is shown at the top of the sheet.
class ReportTarget {
  /// The backend's content type: quote, scene, fact or series_entry.
  final String contentType;
  final String contentId;

  /// "Report this (noun)": quote, scene, fact or story.
  final String noun;

  /// The reasons, "Something else" last.
  final List<String> reasons;
  final String correctionHint;

  /// The item as the user saw it: its text, then who or what it is from.
  final String previewText;
  final String previewBy;

  /// Sent with the flag for the admin's context.
  final String snapshot;

  const ReportTarget({
    required this.contentType,
    required this.contentId,
    required this.noun,
    required this.reasons,
    required this.correctionHint,
    required this.previewText,
    required this.previewBy,
    required this.snapshot,
  });

  factory ReportTarget.message(ThreadMessage m) {
    final who = m.kind == MessageKind.scene
        ? '${m.sender}, ${m.scene!.titleName}'
        : m.sender;
    // Also the backend's content type: quote, scene or fact.
    final noun = switch (m.kind) {
      MessageKind.quote => 'quote',
      MessageKind.scene => 'scene',
      MessageKind.fact => 'fact',
    };
    return ReportTarget(
      contentType: noun,
      contentId: m.itemId,
      noun: noun,
      reasons: switch (m.kind) {
        MessageKind.quote => const [
          'Wrong author',
          'Quote text is incorrect',
          'Offensive or inappropriate',
          'Duplicate',
          _other,
        ],
        MessageKind.scene => const [
          'Wrong character',
          'Wrong title or episode',
          'Line is incorrect',
          'Offensive or inappropriate',
          'Duplicate',
          _other,
        ],
        MessageKind.fact => const [
          'Factually incorrect',
          'Offensive or inappropriate',
          'Duplicate',
          _other,
        ],
      },
      correctionHint: switch (m.kind) {
        MessageKind.quote => 'Correct author or text (optional)',
        MessageKind.scene => 'Correct character, title or line (optional)',
        MessageKind.fact => 'Correct fact (optional)',
      },
      previewText: '“${m.text}”',
      previewBy: '— $who',
      snapshot: who.isEmpty ? m.text : '${m.text} — $who',
    );
  }

  /// A weekly series entry (the story, its person and quotes):
  /// content type `series_entry`, the entry's id.
  factory ReportTarget.seriesEntry({
    required String entryId,
    required String seriesTitle,
    required String name,
    required String headline,
    required List<String> reasons,
  }) => ReportTarget(
    contentType: 'series_entry',
    contentId: entryId,
    noun: 'story',
    reasons: [...reasons, _other],
    correctionHint: 'What should it say? (optional)',
    previewText: headline.isEmpty ? name : headline,
    previewBy: headline.isEmpty ? '— $seriesTitle' : '— $name, $seriesTitle',
    snapshot: '$seriesTitle: $name${headline.isEmpty ? '' : ' — $headline'}',
  );
}

/// "Report this quote" sheet. The flag goes to the backend (Report/Submit)
/// through the offline outbox: saved on the device first, sent when online,
/// so the thank-you shows at once with or without a connection.
class ReportSheet extends StatefulWidget {
  final ReportTarget target;

  /// The route it was opened from, sent as context.
  final String? screen;

  ReportSheet({
    super.key,
    ThreadMessage? message,
    ReportTarget? target,
    this.screen,
  }) : assert(message != null || target != null),
       target = target ?? ReportTarget.message(message!);

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final _issue = TextEditingController();
  final _correction = TextEditingController();
  final _email = TextEditingController();
  late String _reason = widget.target.reasons.first;
  bool _showEmail = false;
  bool _emailError = false;
  bool _sending = false;

  @override
  void dispose() {
    _issue.dispose();
    _correction.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!isValidOptionalEmail(_email.text)) {
      setState(() => _emailError = true);
      return;
    }
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    try {
      await UserReports.flagContent(
        contentType: widget.target.contentType,
        contentId: widget.target.contentId,
        reason: _reason,
        contentSnapshot: widget.target.snapshot,
        message: _reason == _other ? _issue.text : null,
        correction: _correction.text,
        contactEmail: _email.text,
        screen: widget.screen,
      );
    } catch (e) {
      // Only a failed local save lands here; keep the sheet so nothing is lost.
      debugPrint('Queueing the report failed: $e');
      if (mounted) setState(() => _sending = false);
      messenger?.showSnackBar(
        const SnackBar(content: Text('Couldn’t save that. Please try again.')),
      );
      return;
    }
    navigator.pop();
    messenger?.showSnackBar(const SnackBar(content: Text(kReportThanks)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final target = widget.target;
    return QSheetFrame(
      title: 'Report this ${target.noun}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: t.bg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  target.previewText,
                  style: context.qt.chip.copyWith(fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 6),
                Text(target.previewBy, style: context.qt.label),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionOverline('What’s wrong?'),
          for (final r in target.reasons)
            QRadioRow(
              label: r,
              selected: r == _reason,
              onTap: () => setState(() => _reason = r),
            ),
          if (_reason == _other) ...[
            const SizedBox(height: 4),
            TextField(
              key: const Key('report-issue'),
              controller: _issue,
              minLines: 2,
              maxLines: 4,
              maxLength: UserReportLimits.message,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textInputAction: TextInputAction.newline,
              style: context.qt.chip.copyWith(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Tell us what’s up',
                counterText: '',
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            key: const Key('report-correction'),
            controller: _correction,
            minLines: 1,
            maxLines: 3,
            maxLength: UserReportLimits.correction,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            style: context.qt.chip.copyWith(fontSize: 14),
            decoration: InputDecoration(
              hintText: target.correctionHint,
              counterText: '',
            ),
          ),
          const SizedBox(height: 4),
          if (_showEmail)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextField(
                key: const Key('report-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                maxLength: UserReportLimits.email,
                onChanged: (_) {
                  if (_emailError) setState(() => _emailError = false);
                },
                style: context.qt.chip.copyWith(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Contact email (optional)',
                  counterText: '',
                  errorText: _emailError
                      ? 'That doesn’t look like an email. Fix it or leave it empty.'
                      : null,
                ),
              ),
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: QTextButton(
                label: '+ Add contact email',
                onPressed: () => setState(() => _showEmail = true),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: 'Send report',
                  height: 52,
                  loading: _sending,
                  onPressed: _send,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
