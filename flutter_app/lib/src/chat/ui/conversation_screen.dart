import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import '../../providers.dart' show appConfigProvider;
import '../../work/work_state.dart' show workRepositoryProvider;
import '../../work/ui/task_sheets.dart' show askText, pickReminder;
import '../local_file.dart';
import '../items.dart';
import '../outbox.dart';
import '../../theme/glass.dart';
import '../../theme/size_reporter.dart';
import '../../work/ui/work_widgets.dart' show toast;
import '../../auth/session.dart' show sessionProvider;
import '../../calls/call_engine.dart' show callRepositoryProvider;
import '../../desktop/layout/message_menu.dart';
import '../../desktop/layout/conv_intent.dart';
import '../../desktop/layout/info_state.dart' show infoOpenProvider;
import '../../desktop/layout/pane.dart' show desktopFrameProvider, inPaneProvider, paneSingleProvider;
import '../../desktop/tray_unread.dart';
import '../../theme/sheets.dart';
import 'bubble.dart';
import 'calls_row.dart';
import 'composer.dart';
import 'conversation_header.dart';
import 'emoji_panel.dart';
import 'forward_sheet.dart';
import '../../sounds/chat_sounds.dart';
import '../../sounds/haptics.dart';
import 'message_overlay.dart';
import 'message_sheet.dart';
import 'pin_bar.dart';
import 'search_results.dart';
import 'wallpaper.dart';

/// One conversation (F1a): the newest messages at the bottom, older ones as you scroll up, sends that wait offline, reply / edit / delete. It opens at once from what
/// the phone kept, catches up from the server, and marks what it shows as read.
class ConversationScreen extends ConsumerStatefulWidget {
  const ConversationScreen({super.key, required this.id, this.jumpTo});
  final String id;

  /// A message to open the conversation at (a search result): the screen shows it as soon as the conversation is loaded.
  final String? jumpTo;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final ScrollController _scroll = ScrollController();
  Message? _replyTo;
  Message? _editing;
  bool _showToNewest = false;
  bool _joining = false;

  /// A call is being started (its buttons wait, as the Kotlin app's).
  bool _calling = false;
  late final ConversationRegistry _registry = ref.read(conversationRegistryProvider);

  /// Selection mode (F1c): the ticked messages in the order they were ticked.
  bool _selecting = false;
  final List<String> _picked = <String>[];

  /// The pinned message the bar shows now, and the one a jump landed on (it shows for a moment).
  int _pinIndex = 0;
  String? _flashId;
  Timer? _flashTimer;
  final Map<String, GlobalKey> _keys = <String, GlobalKey>{};
  List<ChatItem> _shown = const <ChatItem>[];

  /// The height of what stands at the top (the header's strip, the pins, the notes under it): the messages start under it and scroll beneath it.
  double _topSpace = 0;

  /// The message the screen was opened at, until it has been shown once.
  String? _pendingJump;

  /// The in-conversation search (F1c): the bar with the field, and what was typed.
  bool _searching = false;
  String _q = '';
  final TextEditingController _searchField = TextEditingController();

  @override
  void initState() {
    super.initState();
    _registry.open.add(widget.id);
    _pendingJump = widget.jumpTo;
    _scroll.addListener(_onScroll);
    // coming back to a conversation that was kept: the newest page again (the controller's first load covers a new one)
    Future<void>.microtask(() {
      if (!mounted) return;
      final w = ref.read(conversationProvider(widget.id)).window;
      if (w.loaded) unawaited(ref.read(conversationProvider(widget.id).notifier).loadNewest());
    });
  }

  @override
  void dispose() {
    _registry.open.remove(widget.id);
    _flashTimer?.cancel();
    _searchField.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final far = pos.pixels > 400;
    if (far != _showToNewest) setState(() => _showToNewest = far);
    // the list is reversed: its «max» is the oldest message
    if (pos.pixels > pos.maxScrollExtent - 600) unawaited(ref.read(conversationProvider(widget.id).notifier).loadOlder());
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final state = ref.watch(conversationProvider(widget.id));
    final pending = ref.watch(outboxProvider).where((o) => o.conversationId == widget.id).toList(growable: false);
    final header = state.header;
    final row = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.id == widget.id).firstOrNull));
    final title = header?.title ?? row?.title ?? tr('chatc.title_fallback');
    final group = (header?.kind ?? row?.kind) != 'DM';
    // what the Windows program's info panel (or a shortcut) asks of this conversation
    ref.listen<ConvIntent?>(convIntentProvider, (previous, intent) {
      if (intent == null || intent.id != widget.id) return;
      switch (intent.kind) {
        case ConvIntentKind.search:
          setState(() => _searching = true);
        case ConvIntentKind.call:
          if (!_calling) unawaited(_startCall(video: false, dm: (header?.kind ?? row?.kind) == 'DM', name: title));
      }
    });
    final items = buildItems(messages: state.window.messages, pending: pending, firstUnreadId: state.window.firstUnreadId, group: group);
    final reversed = items.reversed.toList(growable: false);
    _shown = reversed;
    if (_pendingJump != null && state.window.loaded) {
      final target = _pendingJump!;
      _pendingJump = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_jumpTo(target));
      });
    }
    final me = header?.me;
    final pins = !_selecting && header != null && header.pinnedMessages.isNotEmpty
        ? PinBar(pins: header.pinnedMessages, index: _pinIndex, onTap: _pinTapped, onUnpinAll: me != null && me.canPost ? _unpinAll : null)
        : null;
    final notes = <Widget>[
      if (header != null && me != null && me.oversight) Container(width: double.infinity, color: c.surface2, padding: const EdgeInsets.all(8), child: Text(tr('chatc.oversight_banner'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
      if (state.failure != null && state.failure!.offline) Container(key: const Key('quiet-bar'), width: double.infinity, color: c.surface2, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: Text(state.failure!.message, style: TextStyle(fontSize: 13, color: c.fgMuted))),
    ];
    final showJump = (_showToNewest || state.window.hasNewer) && !_selecting;
    final list = _searching && _q.trim().length >= 2 ? _searchResults() : _body(state, reversed, group, top: _topSpace + 4);
    return PopScope(
      // back first closes what the person opened over the conversation — the picked messages, then the search — and only then leaves
      canPop: !_selecting && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          _endSelection();
        } else if (_searching) {
          _closeSearch();
        }
      },
      // the plain ground stands behind the whole page; the header's strip and the composer's strip are solid on it, with a hairline each (step 8d)
      child: ChatWallpaper(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(children: <Widget>[
            Positioned.fill(child: list),
            // the head stands over the messages, which pass under its strip: the conversation's, or while messages are picked the
            // selection's, or while the chat is searched the search's — in the same place, so nothing under it moves
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SizeReporter(
                onSize: (size) {
                  if ((size.height - _topSpace).abs() > 0.5 && mounted) setState(() => _topSpace = size.height);
                },
                // the strip the site's header is: the page's surface, the hairline under the head; what is pinned and said stands under it
                child: ColoredBox(
                  color: c.surface,
                  child: SafeArea(
                    bottom: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                      HeadStrip(
                        child: _selecting
                            ? _selectionHead()
                            : _searching
                                ? ConversationSearchHead(controller: _searchField, onChanged: (v) => setState(() => _q = v), onClose: _closeSearch)
                                : ConversationHeaderBar(
                                    title: title,
                                    emoji: header?.emoji ?? row?.emoji,
                                    subtitle: _subtitle(header, row),
                                    onBack: () => context.canPop() ? context.pop() : context.go('/'),
                                    inPane: ref.watch(inPaneProvider),
                                    soundOf: (header?.kind ?? row?.kind) != 'DM' && (ref.watch(sessionProvider).me?.chatSounds ?? false) ? widget.id : null,
                                    backCount: ref.watch(paneSingleProvider) ? ref.watch(trayUnreadProvider) : 0,
                                    infoOpen: ref.watch(infoOpenProvider),
                                    onInfo: ref.watch(inPaneProvider) ? () => ref.read(infoOpenProvider.notifier).toggle() : null,
                                    onSearch: () => setState(() => _searching = true),
                                    showCalls: header?.callable ?? false,
                                    onCall: _calling ? null : () => _startCall(video: false, dm: (header?.kind ?? row?.kind) == 'DM', name: title),
                                    onVideo: _calling ? null : () => _startCall(video: true, dm: (header?.kind ?? row?.kind) == 'DM', name: title),
                                  ),
                      ),
                      if (pins != null) Padding(padding: const EdgeInsets.only(top: 6), child: ClipRRect(borderRadius: BorderRadius.circular(14), child: pins)),
                      for (final n in notes) Padding(padding: const EdgeInsets.only(top: 6), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: n)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
          // ONE button to the newest message: at the end of the messages, above the composer, never over it (the Kotlin app's place). It is the
          // page's round button under ONE key that never changes, holding the button or nothing, so Material neither animates nor turns it and
          // floats a toast above it only while it shows (step 7i)
          floatingActionButton: KeyedSubtree(
            key: const Key('to-newest-slot'),
            child: showJump
                ? GlassButton(
                    key: const Key('to-newest'),
                    icon: Icons.keyboard_arrow_down_rounded,
                    label: tr('chatc.to_newest'),
                    color: c.accent,
                    iconSize: 28,
                    badge: row?.unread ?? 0,
                    onPressed: _toNewest,
                  )
                : const SizedBox.shrink(),
          ),
          floatingActionButtonLocation: const _AboveComposer(),
          floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
          // the composer is the page's own foot, so the body ends above it and a toast floats above it. The keyboard lifts it (this slot keeps
          // the view insets; the body is resized by them)
          bottomNavigationBar: !_selecting && !_searching
              ? _KeyboardLift(child: _bottom(header))
              : null,
        ),
      ),
    );
  }

  /// The conversation's call, started now or the one going on, and its screen (F5). As the site's call button and the Kotlin app: a private chat rings,
  /// a group or a topic does not ring everybody (its people see the call in it). A refusal is said where the conversation says things.
  Future<void> _startCall({required bool video, required bool dm, required String name}) async {
    if (_calling) return;
    setState(() => _calling = true);
    final r = await ref.read(callRepositoryProvider).start(widget.id, video: video, ring: dm);
    if (!mounted) return;
    setState(() => _calling = false);
    switch (r) {
      case Ok(:final value):
        unawaited(context.push('/call/$value?n=${Uri.encodeQueryComponent(name)}'));
      case Err(:final failure):
        if (failure.signedOut) {
          unawaited(ref.read(sessionProvider.notifier).expired(failure));
        } else {
          _toast(failure.message);
        }
    }
  }

  String? _subtitle(ConversationHeader? h, ChatRow? row) {
    final kind = h?.kind ?? row?.kind;
    // a private chat: the person's last seen; the server leaves it out when the company's switch is off (then nothing, as the Kotlin app)
    if (kind == 'DM') return h == null || !h.json.containsKey('peerLastSeenAt') ? null : lastSeenText(h.peerLastSeenAt);
    final n = h?.memberCount ?? 0;
    return n > 0 ? trPlural('chatc.members', n) : null;
  }

  Widget _body(ConvState state, List<ChatItem> reversed, bool group, {double top = 8}) {
    final c = ref.zk;
    if (state.gone) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(state.failure?.message ?? tr('chat.not_found'), textAlign: TextAlign.center)));
    if (!state.window.loaded && reversed.isEmpty) return Center(child: Text(tr('chatc.loading'), style: TextStyle(color: c.fgMuted)));
    if (state.window.loaded && reversed.isEmpty) {
      if (state.failure != null && !state.failure!.offline) return Center(child: Text(tr('chatc.load_failed')));
      return Center(child: Text(tr('chatc.empty'), style: TextStyle(color: c.fgMuted)));
    }
    return ListView.builder(
      key: const Key('messages'),
      controller: _scroll,
      reverse: true,
      padding: EdgeInsets.only(top: top, bottom: 8),
      itemCount: reversed.length + (state.loadingOlder ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= reversed.length) return const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
        final item = reversed[i];
        return switch (item) {
          DayItem() => CenterPill(key: ValueKey<String>(item.key), text: fmtDayHeading(item.day)),
          UnreadItem() => CenterPill(key: ValueKey<String>(item.key), text: trPlural('chatc.new_below', item.count), strong: true),
          CallsItem() => CallsChip(key: ValueKey<String>(item.key), item: item),
          MessageItem() => KeyedSubtree(
              key: _keyFor(item.message.id),
              child: MessageBubble(key: ValueKey<String>(item.key), item: item, group: group, onLongPress: _menu, onSwipeReply: _canSwipeReply ? _swipeReply : null, onPress: (m, bubble, finger) => _menu(m, bubble: bubble, finger: finger), onSecondary: ref.watch(desktopFrameProvider) ? (m, at) => _menu(m, at: at) : null, onReplyTap: _jumpTo, onReact: _react, onVote: _vote, onTick: _tick, selecting: _selecting, selected: _picked.contains(item.message.id), onSelectTap: _toggleSelected, flash: _flashId == item.message.id),
            ),
          PendingItem() => PendingBubble(
              key: ValueKey<String>(item.key),
              item: item,
              onRetry: () => ref.read(outboxProvider.notifier).retry(item.item.clientId),
              onDelete: () => ref.read(outboxProvider.notifier).remove(item.item.clientId),
              onEdit: () => _editPending(item.item),
            ),
        };
      },
    );
  }

  Widget _bottom(ConversationHeader? header) {
    if (header == null) return const SizedBox.shrink();
    final me = header.me;
    final key = writeBarKey(canPost: me.canPost, closed: header.closed, muted: me.muted, oversight: me.oversight, postingPolicy: header.postingPolicy);
    if (key != null) {
      return WriteBar(text: me.canJoin ? tr('chatc.join_hint') : tr(key), onJoin: me.canJoin ? _join : null, joining: _joining);
    }
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _composerKeys,
      child: Composer(
      key: _composerKey,
      voiceNotes: header.voiceNotes != false,
      conversationId: widget.id,
      liveText: header.voiceLiveText,
      transcribe: header.voiceTranscript,
      onSend: _send,
      onVoice: (voice) => _send('', <LocalFile>[voice]),
      onGif: _sendGif,
      onTyping: () => unawaited(ref.read(chatRepositoryProvider).typing(widget.id)),
      context: _editing != null
          ? ComposerContext.edit(text: _editing!.body ?? '')
          : _replyTo != null
              ? ComposerContext.reply(title: tr('appshell.chat.reply_to', <String, Object?>{'name': _replyTo!.authorName}), text: _replyTo!.body ?? '')
              : null,
      onCancelContext: () => setState(() {
        _editing = null;
        _replyTo = null;
      }),
    ));
  }

  final GlobalKey<ComposerState> _composerKey = GlobalKey<ComposerState>();

  /// Telegram Desktop's keys in the box: ↑ with nothing typed edits my last message, Ctrl+↑ replies to the newest one, Esc drops a reply or an edit
  /// (and leaves the key to the window when there is none). Only in the Windows program's pane.
  KeyEventResult _composerKeys(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || !ref.read(inPaneProvider)) return KeyEventResult.ignored;
    final key = e.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final messages = ref.read(conversationProvider(widget.id)).window.messages;
    if (key == LogicalKeyboardKey.escape && (_editing != null || _replyTo != null)) {
      setState(() {
        _editing = null;
        _replyTo = null;
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp && !ctrl && _editing == null && (_composerKey.currentState?.isEmpty ?? false)) {
      final mine = messages.where((m) => m.mine && !m.deleted && m.kind == 'TEXT' && (m.body ?? '').isNotEmpty).lastOrNull;
      if (mine == null) return KeyEventResult.ignored;
      setState(() {
        _editing = mine;
        _replyTo = null;
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp && ctrl) {
      final last = messages.where((m) => !m.deleted && !m.isSystem).lastOrNull;
      if (last == null) return KeyEventResult.ignored;
      setState(() {
        _replyTo = last;
        _editing = null;
      });
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    final failure = await ref.read(conversationProvider(widget.id).notifier).join();
    if (!mounted) return;
    setState(() => _joining = false);
    if (failure != null) _toast(tr('chatc.join_failed'));
  }

  void _send(String text, [List<LocalFile> files = const <LocalFile>[]]) {
    final editing = _editing;
    if (editing != null) {
      setState(() => _editing = null);
      unawaited(_saveEdit(editing, text));
      return;
    }
    final ok = ref.read(outboxProvider.notifier).send(widget.id, text, replyToId: _replyTo?.id, files: files);
    if (!ok) {
      _toast(tr('outbox.full'));
      return;
    }
    setState(() => _replyTo = null);
    ref.read(chatSoundsProvider).sent();
    // the new message is at the bottom: the person sees it
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
  }

  /// A GIF of mine goes in one tap and needs the network at once (the server finds the file): when it fails the person is told, nothing waits in the outbox.
  Future<void> _sendGif(Gif g) async {
    final r = await ref.read(chatRepositoryProvider).sendGif(widget.id, savedId: g.savedId, attachmentId: g.attachmentId, replyToId: _replyTo?.id, clientId: newClientId());
    if (!mounted) return;
    if (r is Ok<Message>) {
      ref.read(conversationProvider(widget.id).notifier).put(r.value);
      setState(() => _replyTo = null);
      if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
    } else {
      _toast(tr('gifs.send_failed'));
    }
  }

  Future<void> _saveEdit(Message m, String text) async {
    if (text == (m.body ?? '')) return;
    final failure = await ref.read(conversationProvider(widget.id).notifier).edit(m.id, text);
    if (failure != null && mounted) _toast(failure.message);
  }

  void _editPending(OutboxItem item) {
    // a message that could not be sent is taken back into the field to be changed, and leaves the queue
    ref.read(outboxProvider.notifier).remove(item.clientId);
    setState(() {
      _editing = null;
      _replyTo = null;
    });
    unawaited(copyText(item.body));
    _toast(tr('outbox.copied'));
  }

  void _toast(String text) => toast(context, text);

  /// Swipe to reply: where I may write and am not reading in silent oversight (the site's `enabled`).
  bool get _canSwipeReply {
    final me = ref.read(conversationProvider(widget.id)).header?.me;
    return (me?.canPost ?? false) && !(me?.oversight ?? false);
  }

  void _swipeReply(Message m) {
    if (m.deleted || m.isSystem) return;
    setState(() {
      _replyTo = m;
      _editing = null;
    });
  }

  Future<void> _menu(Message m, {Offset? at, Rect? bubble, Offset? finger}) async {
    final header = ref.read(conversationProvider(widget.id)).header;
    final canPost = header?.me.canPost ?? false;
    final canModerate = header?.me.canModerate ?? false;
    if (m.deleted) return;
    // the owner reading in silent oversight gets no menu at all (the site's registry: `menuOpen`)
    if (header?.me.oversight ?? false) return;
    // a right click on a computer: the menu where the mouse is; a long press: the phone's menu, grown from the bubble (the site's overlay)
    if (at == null) Haptics.tick();
    final choice = at != null
        ? await showMessageMenuAt(context, at: at, colors: ref.zk, message: m, canPost: canPost, canModerate: canModerate, canForward: true)
        : await showMessageOverlay(
            context,
            message: m,
            anchor: bubble ?? (Offset(MediaQuery.sizeOf(context).width / 2, MediaQuery.sizeOf(context).height / 2) & const Size(1, 1)),
            tap: finger,
            offer: MessageMenuOffer(
              canPost: canPost,
              canModerate: canModerate,
              canForward: true,
              canRemind: header?.me.canRemind ?? false,
              canMustRead: header?.me.canMustRead ?? false,
              isDm: header?.kind == 'DM',
            ),
          );
    if (!mounted || choice == null) return;
    final emoji = choice.emoji;
    if (emoji != null) {
      await _react(m, emoji);
      return;
    }
    switch (choice.action!) {
      case MessageAction.reply:
        setState(() {
          _replyTo = m;
          _editing = null;
        });
      case MessageAction.copy:
        await copyText(m.body ?? '');
        if (mounted) _toast(tr('chatc.menu.copied'));
      case MessageAction.copyLink:
        // the site's own address of this message: opening it lands on it (the server checks the reader)
        await copyText('${ref.read(appConfigProvider).baseUrl}/chat/${widget.id}?m=${m.id}');
        if (mounted) _toast(tr('chatc.menu.copied'));
      case MessageAction.remind:
        final at = await pickReminder(context);
        if (at == null || !mounted) return;
        final title = (m.body ?? '').trim().isEmpty ? tr('reminder.dialog_message') : m.body!.trim();
        final r = await ref.read(workRepositoryProvider).addReminder(title: title, dueAt: at.toUtc().toIso8601String(), messageId: m.id);
        if (mounted) _toast(switch (r) { Ok() => tr('reminder.saved'), Err(:final failure) => failure.message });
      case MessageAction.mustRead:
        final on = !m.mustReadOn;
        final failure = await ref.read(conversationProvider(widget.id).notifier).setMustRead(m, on);
        if (!mounted) return;
        if (failure != null) {
          _toast(failure.key != null && hasWord(failure.key!) ? tr(failure.key!) : failure.message);
        } else if (on) {
          _toast(tr('mustread.badge'));
        }
      case MessageAction.note:
        final text = await askText(context, title: tr('chatc.menu.note_title'), hint: tr('chatc.menu.note_hint'), multiline: true, confirm: tr('chatc.save'));
        if (text == null || text.trim().isEmpty || !mounted) return;
        final r = await ref.read(chatRepositoryProvider).addNote(m.id, text);
        if (mounted) _toast(switch (r) { Ok() => tr('chatc.menu.note_saved'), Err(:final failure) => failure.message });
      case MessageAction.removePreview:
        final failure = await ref.read(conversationProvider(widget.id).notifier).removePreview(m);
        if (mounted) _toast(tr(failure == null ? 'chatlp.removed' : 'chatlp.remove_failed'));
      case MessageAction.edit:
        setState(() {
          _editing = m;
          _replyTo = null;
        });
      case MessageAction.delete:
        await _confirmDelete(m);
      case MessageAction.pin || MessageAction.unpin:
        final failure = await ref
            .read(conversationProvider(widget.id).notifier)
            .togglePin(m);
        if (failure != null && mounted) _toast(tr('chatc.menu.failed'));
      case MessageAction.forward:
        await _forward(<Message>[m]);
      case MessageAction.select:
        setState(() {
          _selecting = true;
          _picked
            ..clear()
            ..add(m.id);
        });
      case MessageAction.reactMore:
        // «⌄» on the reactions pill (the Windows program): every emoji, in the phone's own panel until the program's column of emoji is built
        final more = await showZkSheet<String>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => SizedBox(height: EmojiPanel.height + 8, child: EmojiPanel(onEmoji: (e) => Navigator.of(ctx).pop(e), onGif: (_) {}, emojiOnly: true)),
        );
        if (more != null && mounted) await _react(m, more);
      case MessageAction.hide:
        await _confirmHide(m);
      case MessageAction.saveGif:
        final gif = m.attachments.where((a) => a.isGif).firstOrNull;
        if (gif == null) return;
        final ok = await ref
            .read(conversationProvider(widget.id).notifier)
            .saveGif(gif.id);
        if (mounted) _toast(tr(ok ? 'gifs.saved_done' : 'gifs.save_failed'));
    }
  }

  Future<void> _vote(Message m, List<String> ids) async {
    final failure = await ref.read(conversationProvider(widget.id).notifier).vote(m, ids);
    if (failure != null && mounted) _toast(failure.key != null && hasWord(failure.key!) ? tr(failure.key!) : tr('chatc.poll.vote_failed'));
  }

  Future<void> _tick(Message m, String itemId, bool done) async {
    final failure = await ref.read(conversationProvider(widget.id).notifier).tick(m, itemId, done);
    if (failure != null && mounted) _toast(tr('chatcl.failed'));
  }

  Future<void> _react(Message m, String emoji) async {
    Haptics.tick();
    final failure = await ref
        .read(conversationProvider(widget.id).notifier)
        .react(m, emoji);
    if (failure != null && mounted) _toast(tr('chatc.menu.failed'));
  }

  // ── forward ──────────────────────────────────────────────────────────────────────────────────────────────

  Future<void> _forward(List<Message> messages) async {
    if (messages.isEmpty) return;
    final choice = await showForwardSheet(context, count: messages.length);
    if (!mounted || choice == null) return;
    final out = await ref
        .read(conversationProvider(widget.id).notifier)
        .forward(
          <String>[for (final m in messages) m.id],
          choice.targetIds,
          withoutAuthor: choice.withoutAuthor,
          comment: choice.comment,
        );
    if (!mounted) return;
    final r = out.result;
    if (r == null || r.none) {
      _toast(tr('chatfwd.failed'));
      return;
    }
    _toast(
      tr(r.all ? 'chatfwd.done_all' : 'chatfwd.done_some', <String, Object?>{
        'ok': r.ok,
        'total': r.total,
      }),
    );
    if (_selecting) _endSelection();
  }

  // ── selection ────────────────────────────────────────────────────────────────────────────────────────────

  void _endSelection() => setState(() {
    _selecting = false;
    _picked.clear();
  });

  void _toggleSelected(Message m) {
    setState(() {
      if (!_picked.remove(m.id)) {
        if (_picked.length >= 100) {
          _toast(tr('chatsel.full'));
          return;
        }
        _picked.add(m.id);
      }
    });
  }

  /// The ticked messages, oldest first (the order they were written, not the order they were ticked).
  List<Message> _pickedMessages() {
    final all = ref.read(conversationProvider(widget.id)).window.messages;
    return <Message>[
      for (final m in all)
        if (_picked.contains(m.id)) m,
    ];
  }

  /// The selection's head (`ConversationSelectionHead`): forward and copy while something is picked, delete while something picked may be deleted
  /// (one's own, or anybody's for a moderator).
  Widget _selectionHead() {
    final n = _picked.length;
    final header = ref.read(conversationProvider(widget.id)).header;
    final canDelete = _pickedMessages().isNotEmpty && _pickedMessages().any((m) => m.mine || (header?.me.canModerate ?? false));
    return ConversationSelectionHead(
      count: n,
      onClose: _endSelection,
      onForward: n == 0 ? null : () => _forward(_pickedMessages()),
      onCopy: n == 0 ? null : _copySelected,
      onDelete: n == 0 || !canDelete ? null : _deleteSelected,
    );
  }

  Future<void> _copySelected() async {
    final lines = <String>[
      for (final m in _pickedMessages())
        '${tr('chatsel.quote.line', <String, Object?>{'name': m.authorName, 'time': fmtTime12(m.createdAt)})}\n${(m.body ?? '').trim().isEmpty ? tr('chatsel.quote.empty') : m.body!.trim()}',
    ];
    try {
      await copyText(lines.join('\n\n'));
      if (mounted) _toast(tr('chatsel.copied'));
    } catch (_) {
      if (mounted) _toast(tr('chatsel.copy_failed'));
    }
    if (mounted) _endSelection();
  }

  Future<void> _deleteSelected() async {
    final header = ref.read(conversationProvider(widget.id)).header;
    final all = _pickedMessages();
    final deletable = all
        .where((m) => m.mine || (header?.me.canModerate ?? false))
        .toList(growable: false);
    if (deletable.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('chatsel.del.title')),
        content: Text(
          deletable.length == all.length
              ? tr('chatsel.del.body')
              : tr('chatsel.del.some_yours', <String, Object?>{
                  'ok': deletable.length,
                  'total': all.length,
                }),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('delete-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('chatc.cancel')),
          ),
          TextButton(
            key: const Key('delete-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              tr('chatsel.del.confirm'),
              style: TextStyle(color: ref.zk.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await ref
        .read(conversationProvider(widget.id).notifier)
        .deleteMany(<String>[for (final m in deletable) m.id]);
    if (!mounted) return;
    if (r == null || r.none) {
      _toast(tr('chatsel.del.failed'));
      return;
    }
    _toast(
      tr(
        r.all && deletable.length == all.length
            ? 'chatsel.del.done_all'
            : 'chatsel.del.done_some',
        <String, Object?>{'ok': r.ok, 'total': all.length},
      ),
    );
    _endSelection();
  }

  // ── pins and jumps ───────────────────────────────────────────────────────────────────────────────────────

  void _pinTapped(PinnedRef pin) {
    final n =
        ref
            .read(conversationProvider(widget.id))
            .header
            ?.pinnedMessages
            .length ??
        0;
    unawaited(_jumpTo(pin.id));
    if (n > 1) setState(() => _pinIndex = (_pinIndex + 1) % n);
  }

  Future<void> _unpinAll() async {
    final n =
        ref
            .read(conversationProvider(widget.id))
            .header
            ?.pinnedMessages
            .length ??
        0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(
          tr('chatc.pinbar.unpin_all_confirm', <String, Object?>{'n': n}),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('unpin-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('chatc.cancel')),
          ),
          TextButton(
            key: const Key('unpin-confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('chatc.pinbar.unpin_all')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(conversationProvider(widget.id).notifier).unpinAll();
    if (!mounted) return;
    setState(() => _pinIndex = 0);
    final left = ref.read(conversationProvider(widget.id)).header?.pinnedMessages.length ?? 0;
    if (left > 0) {
      _toast(tr('chatc.pinbar.unpin_all_failed'));
    }
  }

  // ── search inside the conversation ───────────────────────────────────────────────────────────────────────

  void _closeSearch() => setState(() {
        _searching = false;
        _q = '';
        _searchField.clear();
      });

  Widget _searchResults() {
    final c = ref.zk;
    final hits = ref.watch(conversationSearchProvider((id: widget.id, q: _q.trim())));
    Widget note(String key, [Key? k]) => Center(child: Text(tr(key), key: k, style: TextStyle(color: c.fgMuted)));
    return hits.when(
      loading: () => note('chatls.searching'),
      error: (_, _) => note('chatc.search.failed', const Key('conv-search-failed')),
      data: (list) {
        if (list == null) return note('chatc.search.failed', const Key('conv-search-failed'));
        if (list.isEmpty) return note('chatc.search.none', const Key('conv-search-none'));
        return ListView.separated(
          key: const Key('conv-search-hits'),
          // the hits start under the floating head and end above the phone's own bar (a padding of its own drops the list's inset)
          padding: EdgeInsets.only(top: _topSpace + 4, bottom: 16 + MediaQuery.paddingOf(context).bottom),
          itemCount: list.length,
          separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
          itemBuilder: (context, i) => MessageHitTile(
            key: Key('conv-hit-${list[i].id}'),
            hit: list[i],
            onTap: () {
              final id = list[i].id;
              _closeSearch();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) unawaited(_jumpTo(id));
              });
            },
          ),
        );
      },
    );
  }

  /// «إلى الأحدث»: a window opened on an old message (a jump) is replaced by the newest page first.
  Future<void> _toNewest() async {
    if (ref.read(conversationProvider(widget.id)).window.hasNewer) {
      await ref.read(conversationProvider(widget.id).notifier).loadNewest(replace: true);
      if (!mounted) return;
    }
    if (_scroll.hasClients) await _scroll.animateTo(0, duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
  }

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  /// Shows a message of this conversation: it is brought into view (the window is reopened around it when the phone does not hold it) and flashes for a moment.
  /// Quiet when the message is not available any more.
  Future<void> _jumpTo(String messageId) async {
    final ctl = ref.read(conversationProvider(widget.id).notifier);
    bool held() => ref
        .read(conversationProvider(widget.id))
        .window
        .messages
        .any((m) => m.id == messageId);
    if (!held()) {
      final ok = await ctl.loadAround(messageId);
      if (!mounted) return;
      if (!ok) {
        _toast(tr('chatfwd.source_gone'));
        return;
      }
      await WidgetsBinding.instance.endOfFrame;
    }
    // the list builds only what is near the viewport: go to where the message should be, then fine-tune on the real position
    for (var i = 0; i < 8 && mounted; i++) {
      final ctx = _keyFor(messageId).currentContext;
      if (ctx != null) {
        // ignore: use_build_context_synchronously
        await Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 220), alignment: 0.5);
        break;
      }
      final at = _shown.indexWhere(
        (x) => x is MessageItem && x.message.id == messageId,
      );
      if (at < 0 || !_scroll.hasClients) return;
      final pos = _scroll.position;
      final avg =
          (pos.maxScrollExtent + pos.viewportDimension) /
          math.max(_shown.length, 1);
      _scroll.jumpTo((at * avg).clamp(0.0, pos.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted) return;
    setState(() => _flashId = messageId);
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _flashId = null);
    });
  }

  /// «حذف عندي»: the message leaves MY list only; nothing is deleted for anybody (`POST /api/chat/messages/<id>/hide`, the site asks first as well).
  Future<void> _confirmHide(Message m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('chatparity.hide.title')),
        content: Text(tr('chatparity.hide.body')),
        actions: <Widget>[
          TextButton(key: const Key('hide-cancel'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('chatc.cancel'))),
          TextButton(key: const Key('hide-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('chatparity.hide.confirm'), style: TextStyle(color: ref.zk.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final failure = await ref.read(conversationProvider(widget.id).notifier).hideForMe(m.id);
    if (mounted) _toast(failure == null ? tr('chatparity.hide.done') : tr('chatparity.hide.failed'));
  }

  Future<void> _confirmDelete(Message m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('chatc.menu.delete_title')),
        content: Text(tr(m.mine ? 'chatc.menu.delete_body_mine' : 'chatc.menu.delete_body_other')),
        actions: <Widget>[
          TextButton(key: const Key('delete-cancel'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('chatc.cancel'))),
          TextButton(key: const Key('delete-confirm'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('chatc.menu.delete'), style: TextStyle(color: ref.zk.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final failure = await ref.read(conversationProvider(widget.id).notifier).deleteForAll(m.id);
    if (failure != null && mounted) _toast(failure.message);
  }
}

/// «للأحدث»'s place: 12 from the end of the line and 12 above the foot of the body (the composer's top), as it stood in the body before step 7i.
class _AboveComposer extends FloatingActionButtonLocation {
  const _AboveComposer();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) {
    final size = geometry.floatingActionButtonSize;
    final x = geometry.textDirection == TextDirection.rtl ? 12.0 : geometry.scaffoldSize.width - size.width - 12;
    return Offset(x, geometry.contentBottom - size.height - 12);
  }
}

/// Lifts the composer by the keyboard. It reads the inset itself, so only the composer rebuilds while the keyboard moves, not the whole page.
class _KeyboardLift extends StatelessWidget {
  const _KeyboardLift({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: child);
}
