import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../theme/door.dart';
import '../theme/zk_theme.dart';
import 'auth_widgets.dart';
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

  @override
  Widget build(BuildContext context) {
    return Door(
      children: <Widget>[
        Text(tr('auth.login'), key: const Key('door-title'), style: doorTitle(context, ref.zk)),
        const SizedBox(height: 16),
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
