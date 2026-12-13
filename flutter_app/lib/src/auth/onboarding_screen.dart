import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../theme/door.dart';
import '../theme/zk_theme.dart';
import 'auth_widgets.dart';
import 'password_rule.dart';
import 'session.dart';

/// The one-time onboarding, as on the site (/onboarding): a password of one's own when the current one is temporary, then the transparency notice. Each
/// step calls the site's own route; when nothing is owed any more the app opens.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _shown = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_current, _new, _confirm]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _run(Future<ApiResult<void>> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r is Err<void>) _error = r.failure.message;
    });
  }

  void _savePassword() {
    final problem = passwordProblem(_current.text, _new.text, _confirm.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    _run(() => ref.read(sessionProvider.notifier).changePassword(_current.text, _new.text));
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).me;
    final owesPassword = me?.mustChangePassword == true;
    final total = (owesPassword ? 1 : 0) + (me?.transparencyPending == true ? 1 : 0);
    final theme = Theme.of(context);
    final c = ref.zk;
    final muted = TextStyle(fontSize: 14, height: 1.7, color: c.fgMuted);
    final heading = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fg);
    // the site's step line is `text-xs text-fg-muted`: on the card's glass the accent would not keep 4.5:1 (test/door_test.dart)
    final step = Text(tr('onboarding.step', {'current': owesPassword ? 1 : total, 'total': total}), key: const Key('onboarding-step'), style: TextStyle(fontSize: 12, color: c.fgMuted));
    return Door(
      width: DoorLook.wide,
      children: <Widget>[
        Text(tr('onboarding.welcome', {'name': me?.name ?? ''}), key: const Key('door-title'), style: doorTitle(context, c)),
        const SizedBox(height: 4),
        Text(tr(total > 1 ? 'onboarding.intro_two' : 'onboarding.intro_one'), style: muted),
        const SizedBox(height: 16),
        if (owesPassword) ...<Widget>[
          step,
          const SizedBox(height: 12),
          Text(tr('onboarding.password_title'), style: heading),
          Text(tr('onboarding.password_hint'), style: muted),
          const SizedBox(height: 12),
          PasswordField(fieldKey: const Key('current'), controller: _current, label: tr('onboarding.current_password'), shown: _shown, onToggle: () => setState(() => _shown = !_shown)),
          const SizedBox(height: 8),
          PasswordField(fieldKey: const Key('new'), controller: _new, label: tr('onboarding.new_password'), shown: _shown),
          const SizedBox(height: 8),
          PasswordField(fieldKey: const Key('confirm'), controller: _confirm, label: tr('onboarding.confirm_password'), shown: _shown, action: TextInputAction.done, onSubmitted: _savePassword),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr('onboarding.password_rule'), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
          if (_error != null) ErrorLine(_error!),
          const SizedBox(height: 16),
          PrimaryButton(
            text: tr('onboarding.password_submit'),
            enabled: _current.text.isNotEmpty && _new.text.isNotEmpty && _confirm.text.isNotEmpty,
            busy: _busy,
            onPressed: _savePassword,
          ),
        ] else ...<Widget>[
          step,
          const SizedBox(height: 12),
          Text(tr('onboarding.notice_title'), style: heading),
          const SizedBox(height: 8),
          for (final line in <String>[tr('onboarding.notice_intro'), '• ${tr('onboarding.notice_kept')}', '• ${tr('onboarding.notice_work')}', tr('onboarding.notice_record')])
            Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(line, style: theme.textTheme.bodyLarge)),
          if (_error != null) ErrorLine(_error!),
          const SizedBox(height: 16),
          PrimaryButton(
            text: _busy ? tr('onboarding.finishing') : tr('onboarding.notice_accept'),
            enabled: true,
            busy: _busy,
            onPressed: () => _run(() => ref.read(sessionProvider.notifier).acceptNotice()),
          ),
        ],
      ],
    );
  }
}
