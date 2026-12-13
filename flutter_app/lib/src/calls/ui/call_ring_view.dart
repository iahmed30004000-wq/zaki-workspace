import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/ui/avatar.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/zk_theme.dart';
import '../call_engine.dart';
import '../call_models.dart';
import '../call_ring.dart';

/// The numbers of the ring.
abstract final class RingLook {
  /// The caller's picture on the whole screen, and the quiet pulse around it.
  static const double avatar = 128;
  static const double pulse = 22;

  /// «رفض» and «ردّ» on the whole screen; on the card, the bars' own size.
  static const double action = 72;
  static const double cardAction = 44;

  /// The card of a ring into a crowd: its widest (a tablet), its corner.
  static const double cardMaxWidth = 448;
  static const double cardRadius = 22;
}

/// What a ring says under the caller's name: «مكالمة صوت» or «مكالمة فيديو», and in which topic or meeting (the site's card).
String ringKindLine(CallDetail call) {
  final where = call.conversationTitle ?? call.title;
  final kind = tr(call.video ? 'calls.video' : 'calls.audio');
  return where == null || where.isEmpty ? kind : '$kind ${tr('calls.ring.in', <String, Object?>{'title': where})}';
}

/// THE INCOMING CALL over every screen of a signed-in person (inside the chat's shell, above its pages). A PRIVATE call takes the whole screen, as the
/// site does on a phone and as Telegram does: the caller's picture with a quiet pulse (still under reduced motion), «سارة عم يرنّ عليك», what kind of
/// call, and two big round buttons — the red «رفض» and the green «ردّ», their words under them; the back button silences it. A topic's, a group's or
/// a meeting's ring is a glass card at the top (a ring into a crowd must not take the screen), with the same two buttons in the bars' size.
class CallRingLayer extends ConsumerWidget {
  const CallRingLayer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.watch(callRingerProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (call != null)
          call.kind == 'DM'
              ? Positioned.fill(
                  child: _RingScreen(
                    key: ValueKey<String>('ring-${call.id}'),
                    call: call,
                    onAnswer: () => _answer(context, ref),
                    onDecline: () => _decline(ref),
                  ),
                )
              : _RingCard(key: ValueKey<String>('ring-${call.id}'), call: call, onAnswer: () => _answer(context, ref), onDecline: () => _decline(ref)),
      ],
    );
  }

  void _decline(WidgetRef ref) => ref.read(callRingerProvider.notifier).decline();

  /// «ردّ»: the call screen opens on the call (in place of another call's screen, which the new call ends).
  void _answer(BuildContext context, WidgetRef ref) {
    final call = ref.read(callRingerProvider.notifier).answer();
    if (call == null) return;
    final router = GoRouter.of(context);
    final path = '/call/${call.id}?n=${Uri.encodeQueryComponent(callTitle(call, null))}';
    if (router.state.uri.path.startsWith('/call/')) {
      router.pushReplacement(path);
    } else {
      router.push(path);
    }
  }
}

class _RingScreen extends ConsumerWidget {
  const _RingScreen({super.key, required this.call, required this.onAnswer, required this.onDecline});
  final CallDetail call;
  final VoidCallback onAnswer;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final safe = MediaQuery.paddingOf(context);
    final from = tr('calls.ring.from', <String, Object?>{'name': call.startedByName});
    return BackButtonListener(
      // back silences the ring and shows the page under it; the call goes on, and stays in its conversation
      onBackButtonPressed: () async {
        ref.read(callRingerProvider.notifier).dismiss();
        return true;
      },
      child: _FadeIn(
        child: Semantics(
          key: const Key('ring-screen'),
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          liveRegion: true,
          label: from,
          child: Material(
            color: c.surface,
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, safe.top + 24, 24, safe.bottom + 40),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  _Pulse(
                    child: ZkAvatar(name: call.startedByName, url: call.startedByAvatar, size: RingLook.avatar),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    from,
                    key: const Key('ring-from'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w600, color: c.fg),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ringKindLine(call),
                    key: const Key('ring-kind'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, color: c.fgMuted),
                  ),
                  const Spacer(flex: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _RingAction(
                        key: const Key('ring-decline'),
                        tone: GlassTone.danger,
                        icon: Icons.call_end_rounded,
                        label: tr('calls.ring.decline'),
                        onPressed: onDecline,
                      ),
                      _RingAction(
                        key: const Key('ring-answer'),
                        tone: GlassTone.ok,
                        icon: call.video ? Icons.videocam_rounded : Icons.call_rounded,
                        label: tr('calls.ring.answer'),
                        onPressed: onAnswer,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A big round button with its word under it (the word is read once: the button says it).
class _RingAction extends ConsumerWidget {
  const _RingAction({super.key, required this.tone, required this.icon, required this.label, required this.onPressed});
  final GlassTone tone;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassButton(icon: icon, label: label, onPressed: onPressed, tone: tone, size: RingLook.action, iconSize: 32, tooltip: false),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Text(
            label,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ref.zk.fg),
          ),
        ),
      ],
    );
  }
}

class _RingCard extends ConsumerWidget {
  const _RingCard({super.key, required this.call, required this.onAnswer, required this.onDecline});
  final CallDetail call;
  final VoidCallback onAnswer;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final safe = MediaQuery.paddingOf(context);
    final from = tr('calls.ring.from', <String, Object?>{'name': call.startedByName});
    return Positioned(
      top: safe.top + 8,
      left: 12,
      right: 12,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: RingLook.cardMaxWidth),
          child: _FadeIn(
            slide: true,
            child: Semantics(
              liveRegion: true,
              explicitChildNodes: true,
              // above the pages there is no page's Material: this one gives the card the theme's text style and the buttons their ink
              child: Material(
                type: MaterialType.transparency,
                child: Glass(
                  key: const Key('ring-card'),
                  radius: RingLook.cardRadius,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      ZkAvatar(name: call.startedByName, url: call.startedByAvatar, size: 44),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              from,
                              key: const Key('ring-from'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fg),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ringKindLine(call),
                              key: const Key('ring-kind'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: c.fgMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassButton(
                        key: const Key('ring-decline'),
                        icon: Icons.call_end_rounded,
                        label: tr('calls.ring.decline'),
                        onPressed: onDecline,
                        tone: GlassTone.danger,
                        size: RingLook.cardAction,
                      ),
                      const SizedBox(width: 8),
                      GlassButton(
                        key: const Key('ring-answer'),
                        icon: call.video ? Icons.videocam_rounded : Icons.call_rounded,
                        label: tr('calls.ring.answer'),
                        onPressed: onAnswer,
                        tone: GlassTone.ok,
                        size: RingLook.cardAction,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ring arrives in 160 ms (the card also slides down a little); at once under reduced motion.
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child, this.slide = false});
  final Widget child;
  final bool slide;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: slide ? Transform.translate(offset: Offset(0, -12 * (1 - t)), child: child) : child,
      ),
      child: child,
    );
  }
}

/// The quiet pulse around the caller's picture while it rings (the site's `animate-pulse` in the ok colour): two soft rings that grow and fade, one
/// still ring under reduced motion.
class _Pulse extends ConsumerStatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  ConsumerState<_Pulse> createState() => _PulseState();
}

class _PulseState extends ConsumerState<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      _beat.repeat();
    }
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return CustomPaint(
      key: const Key('ring-pulse'),
      painter: _PulsePainter(beat: _beat, color: ref.zk.ok, still: still),
      child: Padding(padding: const EdgeInsets.all(RingLook.pulse), child: widget.child),
    );
  }
}

class _PulsePainter extends CustomPainter {
  _PulsePainter({required this.beat, required this.color, required this.still}) : super(repaint: beat);
  final Animation<double> beat;
  final Color color;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final inner = math.min(size.width, size.height) / 2 - RingLook.pulse;
    final paint = Paint()..style = PaintingStyle.fill;
    if (still) {
      paint.color = color.withValues(alpha: 0.16);
      canvas.drawCircle(center, inner + RingLook.pulse * 0.6, paint);
      return;
    }
    for (final phase in <double>[beat.value, (beat.value + 0.5) % 1]) {
      paint.color = color.withValues(alpha: 0.26 * (1 - phase));
      canvas.drawCircle(center, inner + RingLook.pulse * phase, paint);
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.color != color || old.still != still;
}
