import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../sounds/haptics.dart';
import '../../theme/zk_theme.dart';

/// SWIPE A MESSAGE TO REPLY (the phone) — the site's `src/lib/chat/v2/phone/swipe-reply.ts`, rule for rule. The finger goes from the inline START side toward the inline END (leftwards in
/// Arabic); the bubble follows it up to [replyMaxPx] with a little resistance past the trigger; at [replyCommitPx] the phone buzzes once; lifting the finger past the trigger starts
/// the reply, lifting it before only settles the bubble back. The page's vertical scroll is never fought (a horizontal drag is decided by the framework's arena), and a finger that
/// goes the other way does nothing.

/// The pull at which the reply is armed (and the buzz comes), and the furthest the bubble follows.
const double replyCommitPx = 64;
const double replyMaxPx = 96;

/// The share of the finger's travel past the trigger that the bubble still follows.
const double replyResistance = 0.3;

/// How far the bubble follows a finger that has travelled [inward] points toward the end (the site's `replyPullOf`).
double replyPullOf(double inward) {
  if (!(inward > 0)) return 0;
  if (inward <= replyCommitPx) return inward;
  return math.min(replyCommitPx + (inward - replyCommitPx) * replyResistance, replyMaxPx);
}

/// Does lifting the finger here start the reply? A long pull toward the end (the site's `commitsReply`, whose diagonal test the horizontal drag already did).
bool commitsReply(double inward) => inward >= replyCommitPx;

/// How long the bubble takes to settle back (the site's `barSlideMs`).
const Duration replySettle = Duration(milliseconds: 150);

class SwipeReply extends ConsumerStatefulWidget {
  const SwipeReply({super.key, required this.enabled, required this.onReply, required this.child});

  /// False while messages are being picked, on a deleted message, where I may not write, in silent oversight: nothing starts.
  final bool enabled;
  final VoidCallback onReply;
  final Widget child;

  @override
  ConsumerState<SwipeReply> createState() => _SwipeReplyState();
}

class _SwipeReplyState extends ConsumerState<SwipeReply> with SingleTickerProviderStateMixin {
  late final AnimationController _settle = AnimationController(vsync: this, duration: replySettle);
  double _inward = 0;
  double _pull = 0;
  bool _armed = false;
  bool _rtl = true;
  double _from = 0;

  @override
  void initState() {
    super.initState();
    _settle.addListener(() => setState(() => _pull = _from * (1 - Curves.easeOut.transform(_settle.value))));
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _start(DragStartDetails d) {
    _settle.stop();
    _rtl = Directionality.of(context) == TextDirection.rtl;
    _inward = 0;
    _armed = false;
  }

  void _update(DragUpdateDetails d) {
    // toward the END of the line: leftwards in a right-to-left page, rightwards in a left-to-right one
    _inward += _rtl ? -d.delta.dx : d.delta.dx;
    if (_inward < 0) _inward = 0;
    final crossed = commitsReply(_inward);
    if (crossed && !_armed) Haptics.tick();
    _armed = crossed;
    setState(() => _pull = replyPullOf(_inward));
  }

  void _end([DragEndDetails? d]) {
    final go = widget.enabled && commitsReply(_inward);
    _inward = 0;
    _armed = false;
    if (go) widget.onReply();
    if (MediaQuery.disableAnimationsOf(context) || _pull == 0) {
      setState(() => _pull = 0);
      return;
    }
    _from = _pull;
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final c = ref.zk;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final shown = (_pull / replyCommitPx).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: _start,
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: _end,
      child: Stack(children: <Widget>[
        // the arrow the pull uncovers, at the side the bubble left (the start of the line)
        if (_pull > 0)
          PositionedDirectional(
            start: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: Opacity(
                opacity: shown,
                child: Transform.scale(
                  scale: 0.6 + 0.4 * shown,
                  child: Container(key: const Key('swipe-reply-mark'), width: 32, height: 32, decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface2), child: Icon(Icons.reply, size: 18, color: c.fgMuted)),
                ),
              ),
            ),
          ),
        Transform.translate(offset: Offset(rtl ? -_pull : _pull, 0), child: widget.child),
      ]),
    );
  }
}
