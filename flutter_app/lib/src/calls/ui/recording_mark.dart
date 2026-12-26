import 'dart:async' show Timer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/glass.dart';
import '../../theme/sheets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart' show toast;
import '../call_engine.dart' show callRepositoryProvider;
import '../call_models.dart';

/// How often the mark asks again (the site's `ASK_EVERY_MS`).
const Duration recordingAskEvery = Duration(seconds: 20);

/// «عم يتسجّل النص» (the site's `RecordingMark`): the mark everybody in the call sees while the OWNER has the TEXT record on for this call. Only text is
/// written (never any sound) and the mark says so, and for how many days. The owner also gets «سجّل النص» / «وقّف تسجيل النص» and the days the lines are
/// kept. Nothing is drawn while the record is off and the viewer cannot turn it on (a company with the switch off, anybody but the owner).
class RecordingMark extends ConsumerStatefulWidget {
  const RecordingMark({super.key, required this.callId});

  final String callId;

  @override
  ConsumerState<RecordingMark> createState() => _RecordingMarkState();
}

class _RecordingMarkState extends ConsumerState<RecordingMark> {
  CallRecording? _rec;
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(recordingAskEvery, (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    // the mark is a side note of the call: a failure is never an error on the screen
    final r = await ref.read(callRepositoryProvider).minutes(widget.callId);
    if (!mounted) return;
    if (r case Ok(:final value)) setState(() => _rec = value.recording);
  }

  Future<void> _change({bool? on, int? days, required String done}) async {
    setState(() => _busy = true);
    final r = await ref.read(callRepositoryProvider).setRecording(widget.callId, on: on, days: days);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r case Ok(:final value)) _rec = value;
    });
    toast(context, switch (r) { Ok() => done, Err(:final failure) => failure.message });
  }

  Future<void> _settings(CallRecording rec) async {
    final days = await showZkSheet<int>(context: context, isScrollControlled: true, builder: (_) => _DaysSheet(rec: rec));
    if (days != null && mounted) await _change(days: days, done: tr('calls.minutes.days_saved'));
  }

  @override
  Widget build(BuildContext context) {
    final rec = _rec;
    if (rec == null || (!rec.on && !rec.canSet)) return const SizedBox.shrink();
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(key: Key('recording-mark-${rec.on ? 'on' : 'off'}'), spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
        if (rec.on)
          Semantics(
            container: true,
            label: tr('calls.minutes.mark_hint', <String, Object?>{'days': rec.days}),
            child: DecoratedBox(
              key: const Key('recording-on'),
              decoration: ShapeDecoration(color: c.surface2, shape: StadiumBorder(side: BorderSide(color: c.danger.withValues(alpha: 0.6)))),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: c.danger, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(tr('calls.minutes.mark'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fg)),
                ]),
              ),
            ),
          ),
        if (rec.canSet) ...<Widget>[
          _Pill(
            key: const Key('recording-toggle'),
            label: _busy ? tr('calls.minutes.busy') : tr(rec.on ? 'calls.minutes.stop' : 'calls.minutes.start'),
            onTap: _busy ? null : () => _change(on: !rec.on, done: tr(rec.on ? 'calls.minutes.stopped' : 'calls.minutes.started')),
          ),
          GlassButton(key: const Key('recording-days'), icon: Icons.settings_rounded, label: tr('calls.minutes.days_label'), size: 44, iconSize: 20, onPressed: _busy ? null : () => _settings(rec)),
        ],
      ]),
    );
  }
}

/// A word on glass, 44 tall: the touch size.
class _Pill extends ConsumerWidget {
  const _Pill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Glass(
      radius: 22,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(height: 44, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Center(widthFactor: 1, child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: onTap == null ? c.fgMuted : c.fg))))),
        ),
      ),
    );
  }
}

/// «كم يوم نحفظ النص؟»: the days the lines are kept (1..365, the site's limits) and what is promised.
class _DaysSheet extends ConsumerStatefulWidget {
  const _DaysSheet({required this.rec});

  final CallRecording rec;

  @override
  ConsumerState<_DaysSheet> createState() => _DaysSheetState();
}

class _DaysSheetState extends ConsumerState<_DaysSheet> {
  late final TextEditingController _days = TextEditingController(text: '${widget.rec.days}');

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  int? get _value {
    final t = _days.text.trim();
    if (!RegExp(r'^\d{1,3}$').hasMatch(t)) return null;
    final n = int.parse(t);
    return n >= 1 && n <= 365 ? n : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Text(tr('calls.minutes.promise', <String, Object?>{'days': widget.rec.days}), style: TextStyle(fontSize: 14, height: 1.4, color: c.fgMuted)),
        const SizedBox(height: 6),
        Text(tr('calls.minutes.after_note'), style: TextStyle(fontSize: 14, height: 1.4, color: c.fgMuted)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('recording-days-field'),
          controller: _days,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(labelText: tr('calls.minutes.days_label')),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(key: const Key('recording-days-save'), onPressed: _value == null ? null : () => Navigator.of(context).pop(_value), child: Text(tr('calls.minutes.days_save'))),
        ),
      ]),
    );
  }
}

/// «محضر الاجتماع»: opens the minutes of an ended call (the summary, the decisions, the tasks it proposes). The owner and the call's own host only: for
/// anybody else the site answers nothing and the button is not drawn.
class MinutesButton extends ConsumerStatefulWidget {
  const MinutesButton({super.key, required this.callId});

  final String callId;

  @override
  ConsumerState<MinutesButton> createState() => _MinutesButtonState();
}

class _MinutesButtonState extends ConsumerState<MinutesButton> {
  CallMinutes? _m;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ref.read(callRepositoryProvider).minutes(widget.callId);
    if (!mounted) return;
    if (r case Ok(:final value)) setState(() => _m = value.minutes);
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    if (m == null || m.state == null) return const SizedBox.shrink();
    final c = ref.zk;
    return TextButton(
      key: const Key('call-minutes'),
      onPressed: () => showZkSheet<void>(context: context, isScrollControlled: true, builder: (_) => MinutesSheet(minutes: m)),
      child: Text(tr('calls.minutes.page_title'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.accent)),
    );
  }
}

/// The minutes as the site's page shows them: the state when there is no body yet, else the summary, the decisions and the tasks (which wait for the owner).
class MinutesSheet extends ConsumerWidget {
  const MinutesSheet({super.key, required this.minutes});

  final CallMinutes minutes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    Widget head(String key) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(tr(key), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.fg)));
    Widget line(String text, {String? who}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text('•  ', style: TextStyle(fontSize: 15, color: c.fgMuted)),
            Expanded(child: Text(who == null ? text : '$text ($who)', style: TextStyle(fontSize: 15, height: 1.4, color: c.fg))),
          ]),
        );
    final note = switch (minutes.state) {
      'pending' => 'calls.minutes.pending',
      'empty' => 'calls.minutes.empty',
      'failed' => 'calls.minutes.failed',
      null => 'calls.minutes.none',
      _ => null,
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(key: const Key('minutes-sheet'), crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Text(tr('calls.minutes.page_title'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fg)),
        const SizedBox(height: 4),
        Text(tr('calls.minutes.after_note'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
        if (note != null && !minutes.hasBody) Padding(padding: const EdgeInsets.only(top: 12), child: Text(tr(note), key: const Key('minutes-note'), style: TextStyle(fontSize: 15, height: 1.4, color: c.fg))),
        if (minutes.hasBody) ...<Widget>[
          head('calls.minutes.summary'),
          Text(minutes.summary, style: TextStyle(fontSize: 15, height: 1.5, color: c.fg)),
          head('calls.minutes.decisions'),
          if (minutes.decisions.isEmpty) Text(tr('calls.minutes.no_decisions'), style: TextStyle(fontSize: 15, color: c.fgMuted)) else for (final d in minutes.decisions) line(d),
          if (minutes.tasks.isNotEmpty) ...<Widget>[
            head('calls.minutes.tasks'),
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(tr('calls.minutes.tasks_note'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
            for (final t in minutes.tasks) line(t.title, who: t.who),
          ],
        ],
      ]),
    );
  }
}
