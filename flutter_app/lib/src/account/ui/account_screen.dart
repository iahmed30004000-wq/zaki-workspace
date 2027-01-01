import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/auth_widgets.dart';
import '../../auth/password_rule.dart';
import '../../auth/session.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../chat/ui/avatar.dart';
import '../../net/models.dart';
import '../../theme/glass_head.dart';
import '../../theme/glass_page.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../../update/about_app.dart';
import '../../sounds/ui/sound_settings.dart';
import '../../update/update_card.dart';
import '../account_models.dart';
import '../account_state.dart';

/// «حسابي» (F6g): who the person is, the password, the devices signed in, and «اطلع من كل الأجهزة». Every rule is the site's: the phone only asks.
/// ⚠️ «اطلع من كل الأجهزة» ends this phone too and disconnects every paired phone and browser. 🔧 The site's own warning and fix are shown before the button and the person is asked first.
///
/// In glass (step 7d): the floating head of a page opened from another (the way back and «حسابي» in one pill), the person at the top — picture, name,
/// @name — then the groups with thin lines between them; each warning sits with its fix in one note.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _new = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _shown = false;
  bool _busy = false;
  bool _open = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() {
      ref.read(sessionsProvider.notifier).refresh();
      ref.read(lastSeenProvider.notifier).refresh();
    }));
  }

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _savePassword() async {
    final problem = passwordProblem(_current.text, _new.text, _confirm.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(sessionProvider.notifier).changePassword(_current.text, _new.text);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case Ok():
        _current.clear();
        _new.clear();
        _confirm.clear();
        setState(() => _open = false);
        toast(context, tr('profile.passwordChanged'));
        unawaited(ref.read(sessionsProvider.notifier).refresh());
      case Err(:final failure):
        setState(() => _error = failure.message);
    }
  }

  Future<bool> _ask(String text, {String? detail}) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text),
        content: detail == null ? null : Text(detail),
        actions: <Widget>[
          TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('settingsMe.v.everywhere.cancel'))),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('settingsMe.v.everywhere.yes'))),
        ],
      ),
    );
    return yes == true && mounted;
  }

  Future<void> _end(DeviceSession s) async {
    if (s.current && !await _ask(tr('settingsMe.v.sessions.confirm'))) return;
    final out = await ref.read(sessionsProvider.notifier).end(s);
    if (!mounted) return;
    if (!out.ok) {
      toast(context, tr('settingsMe.v.sessions.failed'));
    } else if (!s.current) {
      toast(context, tr('settingsMe.v.sessions.ended'));
    }
  }

  Future<void> _everywhere() async {
    if (!await _ask(tr('settingsMe.v.everywhere.confirm'), detail: '${tr('settingsMe.v.everywhere.warn')}\n\n${tr('settingsMe.v.everywhere.fix')}')) return;
    final out = await ref.read(sessionsProvider.notifier).logoutEverywhere();
    if (mounted && !out.ok) toast(context, tr('settingsMe.v.everywhere.failed'));
  }

  Future<void> _setHide(bool v) async {
    final out = await ref.read(lastSeenProvider.notifier).set(v);
    if (!mounted) return;
    if (out.failure != null) {
      toastFailure(context, out.failure!);
    } else {
      toast(context, tr('lastSeen.hide.saved'));
    }
  }

  Future<void> _setTheme(String key) async {
    final r = await ref.read(accountRepositoryProvider).setTheme(key);
    if (!mounted) return;
    switch (r) {
      case Ok():
        ref.read(sessionProvider.notifier).rememberTheme(key);
      case Err(:final failure):
        if (failure.signedOut) {
          unawaited(ref.read(sessionProvider.notifier).expired(failure));
        } else {
          toastFailure(context, failure);
        }
    }
  }

  String _when(DateTime? t) => t == null ? '' : fmtListTime(t.toLocal());

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).me;
    final sessions = ref.watch(sessionsProvider);
    final lastSeen = ref.watch(lastSeenProvider);
    final c = ref.zk;
    final list = sessions.data;
    final current = ref.watch(themeKeyProvider);
    Widget line() => Divider(height: 1, thickness: 0.5, indent: 16, endIndent: 16, color: c.border);
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        bottom: false,
        child: GlassHeadedPage(
          scrollKey: const Key('account-body'),
          onRefresh: () => ref.read(sessionsProvider.notifier).refresh(),
          head: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: GlassPageHead(backKey: const Key('account-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('profile.title'), identityKey: const Key('account-identity')),
          ),
          slivers: <Widget>[
            SliverList.list(
              children: <Widget>[
                _Person(me: me),
                line(),
                const AboutAppCard(),
                const UpdateCard(),
                line(),
                SectionHeading(tr('profile.changePassword')),
                if (!_open)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: OutlinedButton.icon(key: const Key('password-open'), icon: const Icon(Icons.lock_outline_rounded, size: 18), onPressed: () => setState(() => _open = true), label: Text(tr('profile.changePassword')))),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Column(children: <Widget>[
                      PasswordField(fieldKey: const Key('pw-current'), controller: _current, label: tr('profile.currentPassword'), shown: _shown, onToggle: () => setState(() => _shown = !_shown)),
                      const SizedBox(height: 8),
                      PasswordField(fieldKey: const Key('pw-new'), controller: _new, label: tr('onboarding.new_password'), shown: _shown),
                      const SizedBox(height: 8),
                      PasswordField(fieldKey: const Key('pw-confirm'), controller: _confirm, label: tr('onboarding.confirm_password'), shown: _shown, action: TextInputAction.done, onSubmitted: _savePassword),
                      Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('onboarding.password_rule'), style: TextStyle(fontSize: 12, color: c.fgMuted)))),
                      if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(_error!, key: const Key('pw-error'), style: TextStyle(fontSize: 13, color: c.danger)))),
                      const SizedBox(height: 8),
                      Align(alignment: AlignmentDirectional.centerStart, child: FilledButton(key: const Key('pw-save'), onPressed: _busy ? null : _savePassword, child: Text(tr('common.save')))),
                    ]),
                  ),
                line(),
                SectionHeading(tr('theme.picker')),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(tr('theme.picker_hint'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                for (final t in zkThemes)
                  ListRow(
                    key: Key('theme-${t.key}'),
                    leading: _Swatch(theme: t),
                    title: t.label,
                    sub: t.mood,
                    strong: current == t.key,
                    trailing: current == t.key ? Icon(Icons.check_circle, color: c.accent) : null,
                    onTap: () => _setTheme(t.key),
                  ),
                if (lastSeen.data != null && !lastSeen.closed) ...<Widget>[
                  SectionHeading(tr('settingsMe.p.lastseen.title')),
                  SwitchListTile(
                    key: const Key('last-seen-hide'),
                    value: lastSeen.data!,
                    contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 0),
                    title: Text(tr('lastSeen.hide.title'), style: TextStyle(fontSize: 15, color: c.fg)),
                    subtitle: Text(tr('lastSeen.hide.hint'), style: TextStyle(fontSize: 12.5, height: 1.4, color: c.fgMuted)),
                    onChanged: _setHide,
                  ),
                  WarnFixNote(warning: tr('lastSeen.hide.warning'), fix: tr('lastSeen.hide.fix'), warningKey: const Key('last-seen-warning'), fixKey: const Key('last-seen-fix'), margin: const EdgeInsets.fromLTRB(16, 2, 16, 8)),
                ],
                line(),
                SectionHeading(tr('settingsMe.v.sessions')),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text(tr('settingsMe.v.sessions.hint'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                if (sessions.closed)
                  CenterNote(tr('section.view_denied'))
                else if (list == null)
                  Padding(padding: const EdgeInsets.all(24), child: sessions.loaded && sessions.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: sessions.failure!, onRetry: () => ref.read(sessionsProvider.notifier).refresh()) : const LoadingNote())
                else if (list.isEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), child: Text(tr('settingsMe.v.sessions.none'), style: TextStyle(fontSize: 13, color: c.fgMuted)))
                else
                  for (final s in list)
                    ListRow(
                      key: Key('session-${s.id}'),
                      leading: RowMark(icon: s.fromApp ? Icons.phone_android_rounded : Icons.computer_rounded, color: s.current ? c.accent : c.fgMuted),
                      title: s.current ? tr('settingsMe.v.sessions.current') : (s.fromApp ? tr('settingsMe.v.sessions.app') : tr('settingsMe.v.sessions')),
                      strong: s.current,
                      sub: <String>[if (s.lastSeenAt != null) tr('settingsMe.v.sessions.last', <String, Object?>{'when': _when(s.lastSeenAt)}), if (s.createdAt != null) tr('settingsMe.v.sessions.since', <String, Object?>{'when': _when(s.createdAt)})].join(' · '),
                      trailing: TextButton(key: Key('session-end-${s.id}'), onPressed: () => _end(s), child: Text(tr('settingsMe.v.sessions.end'))),
                    ),
                line(),
                SectionHeading(tr('settingsMe.v.everywhere')),
                Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('settingsMe.v.everywhere.hint'), style: TextStyle(fontSize: 13, color: c.fg))),
                WarnFixNote(warning: tr('settingsMe.v.everywhere.warn'), fix: tr('settingsMe.v.everywhere.fix'), warningKey: const Key('everywhere-warn'), margin: const EdgeInsets.fromLTRB(16, 0, 16, 10)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('everywhere'),
                      style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.6))),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      onPressed: _everywhere,
                      label: Text(tr('settingsMe.v.everywhere')),
                    ),
                  ),
                ),
                line(),
                const SoundSettingsSection(),
              ],
            ),
            SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
          ],
        ),
      ),
    );
  }
}

/// The measures of the account (step 7d).
abstract final class AccountLook {
  /// The person's picture at the top (Telegram's profile, the site's `Initial` grown).
  static const double picture = 84;
}

/// Who the person is, at the top of their account (the site's `Initial` on its accent-tinted disc when there is no picture): the picture, the name, the
/// @name written left to right, the job and the e-mail.
class _Person extends ConsumerWidget {
  const _Person({required this.me});
  final Me? me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final person = me;
    final name = person?.name ?? '';
    final picture = person?.avatarUrl ?? '';
    final handle = (person?.username ?? '').isNotEmpty ? '@${person!.username}' : '';
    final more = <String>[if ((person?.jobTitle ?? '').isNotEmpty) person!.jobTitle!, if ((person?.email ?? '').isNotEmpty) person!.email!].join(' · ');
    return Padding(
      key: const Key('account-me'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: <Widget>[
          // as on «المزيد»: silent (the name follows), and the initial the size of its disc whatever the letters
          ExcludeSemantics(
            child: picture.isNotEmpty
                ? ZkAvatar(name: name, url: picture, size: AccountLook.picture)
                : Container(
                    key: const Key('account-initial'),
                    width: AccountLook.picture,
                    height: AccountLook.picture,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AccountInitial.fill(c)),
                    child: Text(initialOf(name), textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: c.fg)),
                  ),
          ),
          const SizedBox(height: 10),
          Text(name, key: const Key('account-name'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700, color: c.fg)),
          if (handle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(handle, key: const Key('account-handle'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 14, color: c.fgMuted))),
          if (more.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(more, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fgMuted))),
        ],
      ),
    );
  }
}

/// The disc of the person's initial: the accent, faint, over the page (the site's `bg-accent/15`), the letter in the text colour on it.
abstract final class AccountInitial {
  static Color fill(ZkColors c) => Color.alphaBlend(c.accent.withValues(alpha: 0.15), c.surface);
}

/// A theme as a small picture of itself: its page with its accent on it, inside the line of the current page.
class _Swatch extends ConsumerWidget {
  const _Swatch({required this.theme});
  final ZkTheme theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = theme.colors;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(shape: BoxShape.circle, color: t.surface, border: Border.all(color: ref.zk.border)),
      alignment: Alignment.center,
      child: Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: t.accent)),
    );
  }
}
