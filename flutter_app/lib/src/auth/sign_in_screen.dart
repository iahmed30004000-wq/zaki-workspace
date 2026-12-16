import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../theme/door.dart';
import '../theme/zk_theme.dart';
import 'auth_widgets.dart';
import 'browser_sign_in.dart';
import 'session.dart';

/// «تسجيل الدخول»: a username or an e-mail, and the password, on the door's glass card. The reason the last session ended is said once.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _shown = false;
  bool _busy = false;
  bool _waitingBrowser = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = ref.read(sessionProvider).endedBecause;
    _identifier.addListener(_changed);
    _password.addListener(_changed);
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _ready => _identifier.text.trim().isNotEmpty && _password.text.isNotEmpty;

  Future<void> _submit() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = ref.read(sessionProvider.notifier);
    session.consumeEndedReason();
    final r = await session.signIn(_identifier.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r is Err<void>) _error = r.failure.message;
    });
  }

  /// «ادخل من المتصفح»: the site's own sign-in in the person's browser; the program waits here until the site hands it its session.
  Future<void> _browser() async {
    if (_waitingBrowser || _busy) return;
    setState(() {
      _waitingBrowser = true;
      _error = null;
    });
    final session = ref.read(sessionProvider.notifier);
    session.consumeEndedReason();
    final end = await session.signInWithBrowser();
    if (!mounted) return;
    setState(() {
      _waitingBrowser = false;
      _error = switch (end) {
        BrowserSignInEnd.signedIn || BrowserSignInEnd.cancelled => null,
        BrowserSignInEnd.denied => tr('appsignin.app.denied'),
        BrowserSignInEnd.timedOut => tr('appsignin.app.timeout'),
        BrowserSignInEnd.noBrowser => tr('appsignin.app.no_browser'),
        BrowserSignInEnd.failed => tr('appsignin.app.failed'),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final viaBrowser = ref.watch(browserSignInAvailableProvider);
    return Door(
      children: <Widget>[
        Text(tr('auth.login'), key: const Key('door-title'), style: doorTitle(context, ref.zk)),
        const SizedBox(height: 16),
        if (viaBrowser) ...<Widget>[
          if (_waitingBrowser) ...<Widget>[
            Text(tr('appsignin.app.waiting'), key: const Key('browser-waiting')),
            const SizedBox(height: 12),
            SizedBox(
              height: 44,
              child: OutlinedButton(key: const Key('browser-cancel'), onPressed: () => ref.read(sessionProvider.notifier).cancelBrowserSignIn(), child: Text(tr('appsignin.app.cancel'))),
            ),
          ] else
            KeyedSubtree(key: const Key('browser-sign-in'), child: PrimaryButton(text: tr('appsignin.app.button'), enabled: true, busy: false, onPressed: _browser)),
          const SizedBox(height: 16),
          Center(child: Text(tr('appsignin.app.or'), key: const Key('browser-or'), style: TextStyle(color: ref.zk.fgMuted))),
          const SizedBox(height: 12),
        ],
        TextField(
          key: const Key('identifier'),
          controller: _identifier,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          decoration: InputDecoration(labelText: tr('login.identifier')),
        ),
        const SizedBox(height: 12),
        PasswordField(
          fieldKey: const Key('password'),
          controller: _password,
          label: tr('auth.password'),
          shown: _shown,
          onToggle: () => setState(() => _shown = !_shown),
          action: TextInputAction.done,
          onSubmitted: _submit,
        ),
        if (_error != null) ErrorLine(_error!),
        const SizedBox(height: 16),
        PrimaryButton(text: tr('appshell.enter'), enabled: _ready, busy: _busy, onPressed: _submit),
      ],
    );
  }
}
