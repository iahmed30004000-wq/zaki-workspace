import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/items.dart';
import 'package:zaki_workspace/src/chat/outbox.dart';
import 'package:zaki_workspace/src/chat/ui/avatar.dart';
import 'package:zaki_workspace/src/chat/ui/bubble.dart';
import 'package:zaki_workspace/src/chat/ui/composer.dart';
import 'package:zaki_workspace/src/chat/ui/row_preview.dart';
import 'package:zaki_workspace/src/i18n/dates.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

import 'support/chat_fixtures.dart';

Message m(String id, {required String at, bool mine = false, String author = 'u2', Map<String, dynamic>? extra, String? clientId}) =>
    Message(msg(id, at: at, mine: mine, author: author, extra: extra, clientId: clientId));

void main() {
  group('the items of a conversation', () {
    test('a heading for each day, runs of one author within five minutes, and the unread divider before the first unread message', () {
      final items = buildItems(
        messages: <Message>[
          m('1', at: DateTime(2026, 12, 9, 22).toUtc().toIso8601String()),
          m('2', at: DateTime(2026, 12, 10, 10, 0).toUtc().toIso8601String()),
          m('3', at: DateTime(2026, 12, 10, 10, 2).toUtc().toIso8601String()),
          m('4', at: DateTime(2026, 12, 10, 10, 30).toUtc().toIso8601String()),
          m('5', at: DateTime(2026, 12, 10, 10, 31).toUtc().toIso8601String(), mine: true),
        ],
        firstUnreadId: '4',
      );
      expect(items.map((e) => e.runtimeType.toString()), <String>['DayItem', 'MessageItem', 'DayItem', 'MessageItem', 'MessageItem', 'UnreadItem', 'MessageItem', 'MessageItem']);
      final run = items.whereType<MessageItem>().toList();
      expect(run[1].firstInRun, isTrue);
      expect(run[1].lastInRun, isFalse);
      expect(run[2].firstInRun, isFalse);
      expect(run[2].lastInRun, isTrue);
      expect(run[3].firstInRun, isTrue, reason: 'half an hour later is a new run');
      expect((items.whereType<UnreadItem>().single).count, 1, reason: 'the divider counts the unread messages of others from there on');
    });

    test('in a group the first incoming bubble of a run carries the author\'s name; mine and a private chat never do', () {
      final msgs = <Message>[m('1', at: '2026-12-10T10:00:00.000Z'), m('2', at: '2026-12-10T10:01:00.000Z'), m('3', at: '2026-12-10T10:02:00.000Z', mine: true)];
      final group = buildItems(messages: msgs, group: true).whereType<MessageItem>().toList();
      expect(group.map((e) => e.showAuthor), <bool>[true, false, false]);
      expect(buildItems(messages: msgs).whereType<MessageItem>().any((e) => e.showAuthor), isFalse);
    });

    test('an unsent message is drawn at the end, and not twice once the server\'s copy (same clientId) is in the window', () {
      final pending = <OutboxItem>[
        OutboxItem(clientId: 'k1', conversationId: 'c', body: 'a', createdAt: DateTime.utc(2026, 12, 10, 12)),
        OutboxItem(clientId: 'k2', conversationId: 'c', body: 'b', createdAt: DateTime.utc(2026, 12, 10, 12, 1)),
      ];
      final items = buildItems(messages: <Message>[m('1', at: '2026-12-10T10:00:00.000Z', mine: true, clientId: 'k1')], pending: pending);
      final p = items.whereType<PendingItem>().toList();
      expect(p.map((e) => e.item.clientId), <String>['k2']);
    });

    test('a system line is never in a run and takes the site\'s own sentence with the author\'s name; an unknown key is a neutral update', () {
      final pin = Message(msg('s', extra: <String, dynamic>{'kind': 'SYSTEM', 'system': <String, dynamic>{'k': 'pin', 'p': <String, dynamic>{}}, 'body': null}, name: 'سارة'));
      expect(systemSentence(pin), tr('chatc.sys.pin', {'name': 'سارة'}));
      final odd = Message(msg('s2', extra: <String, dynamic>{'kind': 'SYSTEM', 'system': <String, dynamic>{'k': 'brand-new-thing'}}));
      expect(systemSentence(odd), tr('chatc.sys.other'));
      final items = buildItems(messages: <Message>[m('1', at: '2026-12-10T10:00:00.000Z'), Message(msg('2', at: '2026-12-10T10:01:00.000Z', extra: <String, dynamic>{'kind': 'SYSTEM'})), m('3', at: '2026-12-10T10:02:00.000Z')]).whereType<MessageItem>().toList();
      expect(items.map((e) => e.firstInRun), <bool>[true, true, true]);
    });
  });

  group('the line under a chat\'s name', () {
    ChatRow rowOf({String kind = 'DM', String? preview = 'مرحبا', bool mine = false, String lastKind = 'TEXT', String author = 'سارة'}) => ChatRow(<String, dynamic>{
          'id': 'a',
          'kind': kind,
          'title': 't',
          'lastMessage': <String, dynamic>{'id': 'm', 'authorName': author, 'preview': preview, 'kind': lastKind, 'at': '2026-12-10T10:00:00.000Z', 'mine': mine},
        });
    test('«أنت:» before my own words, the author\'s name in a group, nothing before the other person in a private chat', () {
      expect(previewOf(rowOf(mine: true)).prefix, '${tr('chatui.row.you')}:');
      expect(previewOf(rowOf(kind: 'GROUP')).prefix, 'سارة:');
      expect(previewOf(rowOf()).prefix, isEmpty);
    });
    test('a deleted message, a voice note, an attachment, a poll and a chat with no message say it in the site\'s words', () {
      expect(previewOf(rowOf(preview: null)).text, tr('chatui.row.deleted'));
      expect(previewOf(rowOf(preview: null)).deleted, isTrue);
      expect(previewOf(rowOf(lastKind: 'VOICE', preview: '')).text, tr('chatui.row.voice'));
      expect(previewOf(rowOf(preview: '')).text, tr('chatui.row.attachment'));
      expect(previewOf(rowOf(lastKind: 'POLL', preview: 'سؤال')).text, tr('chatui.row.poll', {'text': 'سؤال'}));
      expect(previewOf(ChatRow(const <String, dynamic>{'id': 'a', 'title': 't'})).text, tr('chath.no_messages'));
    });
    test('new lines in the preview become one line; the badge says 99+ past ninety-nine', () {
      expect(previewOf(rowOf(preview: 'سطر\n\nثاني')).text, 'سطر ثاني');
      expect(badgeText(7), '7');
      expect(badgeText(100), '99+');
    });
  });

  group('words, dates and shapes', () {
    test('the Arabic number forms: one, two, 3-10, 11+', () {
      expect([1, 2, 3, 10, 11, 102, 103].map(pluralForm), <String>['one', 'two', 'few', 'few', 'many', 'many', 'few']);
      expect(trPlural('chatc.new_below', 3), tr('chatc.new_below.few', {'n': 3}));
      expect(trPlural('chatc.new_below', 12), contains('12'));
    });
    test('the clock is the twelve-hour one with the site\'s letters; the list time is the clock today, the weekday this week, the date after', () {
      final t = DateTime(2026, 12, 10, 18, 49);
      expect(fmtTime12(t), '6:49 ${tr('format.pm')}');
      expect(fmtTime12(DateTime(2026, 12, 10, 0, 5)), '12:05 ${tr('format.am')}');
      final now = DateTime(2026, 12, 12, 9);
      expect(fmtListTime(DateTime(2026, 12, 12, 8), now: now), fmtTime12(DateTime(2026, 12, 12, 8)));
      expect(fmtListTime(t, now: now), tr('format.weekday_short.${t.weekday % 7}'));
      expect(fmtListTime(DateTime(2026, 11, 3), now: now), '3 ${tr('format.month.10')}');
      expect(fmtListTime(DateTime(2025, 11, 3), now: now), '3 ${tr('format.month.10')} 2025');
    });
    test('a day heading: «اليوم», «أمس», then the weekday and the date', () {
      final now = DateTime(2026, 12, 12, 9);
      expect(fmtDayHeading(DateTime(2026, 12, 12, 1), now: now), tr('time.today'));
      expect(fmtDayHeading(DateTime(2026, 12, 11, 23), now: now), tr('time.yesterday'));
      expect(fmtDayHeading(DateTime(2026, 12, 8), now: now), '${tr('format.weekday_long.2')} 8 ${tr('format.month.11')}');
    });
    test('the avatar: the same name is always the same colour; the letter is the first of the name', () {
      expect(initialOf('  سارة'), 'س');
      expect(initialOf(''), '');
    });
    test('who may write: a closed, muted, announcement-only or oversight conversation says why in the site\'s words', () {
      expect(writeBarKey(canPost: true, closed: false, muted: false, oversight: false), isNull);
      expect(writeBarKey(canPost: true, closed: true, muted: false, oversight: false), 'chatc.bar.closed');
      expect(writeBarKey(canPost: true, closed: false, muted: true, oversight: false), 'chatc.bar.muted');
      expect(writeBarKey(canPost: true, closed: false, muted: false, oversight: true), 'chatc.bar.oversight');
      expect(writeBarKey(canPost: false, closed: false, muted: false, oversight: false, postingPolicy: 'ANNOUNCEMENTS'), 'chatc.bar.announcements');
      expect(writeBarKey(canPost: false, closed: false, muted: false, oversight: false), 'chatc.bar.denied');
    });
    test('the corners of a bubble: big, small where it leans on the edge inside a run, the tail corner small; outgoing leans right, incoming left', () {
      final mineFirst = bubbleRadius(mine: true, firstInRun: true);
      expect(mineFirst.topLeft.x, BubbleMetrics.radius);
      expect(mineFirst.topRight.x, BubbleMetrics.radius, reason: 'the first of a run is round on every top corner');
      expect(mineFirst.bottomRight.x, BubbleMetrics.nearRadius);
      final mineNext = bubbleRadius(mine: true, firstInRun: false);
      expect(mineNext.topRight.x, BubbleMetrics.nearRadius);
      final other = bubbleRadius(mine: false, firstInRun: false);
      expect(other.topLeft.x, BubbleMetrics.nearRadius);
      expect(other.topRight.x, BubbleMetrics.radius);
    });
    test('the widest bubble: the screen minus 80, and 52 more beside a group avatar', () {
      expect(BubbleMetrics.maxWidth(400), 320);
      expect(BubbleMetrics.maxWidth(400, groupAvatar: true), 268);
    });
  });
}
