import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:material_ui/material_ui.dart';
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

Message call(String id, String k, {required DateTime at}) =>
    m(id, at: at.toUtc().toIso8601String(), extra: <String, dynamic>{'kind': 'SYSTEM', 'body': '', 'system': <String, dynamic>{'k': k, 'p': <String, dynamic>{}}});

void main() {
  group('the last seen of a person, as the site says it (last-seen.ts), on the phone\'s clock', () {
    final now = DateTime(2026, 12, 13, 15, 0);
    String ago(Duration d) => now.subtract(d).toUtc().toIso8601String();
    test('online, under a minute, minutes, hours', () {
      expect(lastSeenText(ago(const Duration(minutes: 3)), online: true, now: now), tr('lastSeen.online'));
      expect(lastSeenText(ago(const Duration(seconds: 20)), now: now), tr('lastSeen.now'));
      expect(lastSeenText(now.add(const Duration(minutes: 2)).toUtc().toIso8601String(), now: now), tr('lastSeen.now'), reason: 'a clock that runs ahead is «now»');
      expect(lastSeenText(ago(const Duration(minutes: 1)), now: now), tr('lastSeen.minute.one'));
      expect(lastSeenText(ago(const Duration(minutes: 7)), now: now), trPlural('lastSeen.minute', 7));
      expect(lastSeenText(ago(const Duration(hours: 2)), now: now), tr('lastSeen.hour.two'));
      expect(lastSeenText(ago(const Duration(hours: 5, minutes: 59)), now: now), trPlural('lastSeen.hour', 5));
    });
    test('today and yesterday with the clock, a weekday within six days, then the date; nothing is «unknown»', () {
      expect(lastSeenText(DateTime(2026, 12, 13, 8, 5).toUtc().toIso8601String(), now: now), tr('lastSeen.today', <String, Object?>{'time': tr('lastSeen.time.am', <String, Object?>{'h': 8, 'm': '05'})}));
      expect(lastSeenText(DateTime(2026, 12, 12, 21, 40).toUtc().toIso8601String(), now: now), tr('lastSeen.yesterday', <String, Object?>{'time': tr('lastSeen.time.pm', <String, Object?>{'h': 9, 'm': '40'})}));
      final wed = DateTime(2026, 12, 9, 10);
      expect(lastSeenText(wed.toUtc().toIso8601String(), now: now), tr('lastSeen.weekday', <String, Object?>{'day': tr('format.weekday_long.${wed.weekday % 7}')}));
      expect(lastSeenText(DateTime(2026, 11, 2, 10).toUtc().toIso8601String(), now: now), tr('lastSeen.date', <String, Object?>{'date': fmtShort(DateTime(2026, 11, 2, 10), now: now)}));
      expect(lastSeenText(null, now: now), tr('lastSeen.unknown'));
      expect(lastSeenText('not a time', now: now), tr('lastSeen.unknown'));
    });
  });

  group('a quoted reply reads on every bubble of every theme', () {
    test('on a bubble that is the accent («ليل»), the quote takes the bubble\'s own text colour; elsewhere the accent', () {
      final night = themeOf('night').colors;
      expect(replyInk(accent: night.accent, bubble: night.bubbleOut, text: night.bubbleOutFg), night.bubbleOutFg);
      final day = themeOf('tg-day').colors;
      expect(replyInk(accent: day.accent, bubble: day.bubbleOut, text: day.bubbleOutFg), day.accent);
    });
    test('whatever it picks keeps 3:1 against the bubble, in all eight themes, mine and theirs', () {
      double lum(Color x) => luminanceOf(x.r, x.g, x.b);
      for (final t in zkThemes) {
        final c = t.colors;
        for (final look in <({Color fill, Color border, Color ink})>[
          bubbleLook(c, mine: true),
          bubbleLook(c, mine: false),
        ]) {
          final ink = replyInk(
            accent: c.accent,
            bubble: look.fill,
            text: look.ink,
          );
          expect(
            contrastOf(lum(ink), lum(look.fill)),
            greaterThanOrEqualTo(3),
            reason: t.key,
          );
        }
      }
    });
  });

  group(
    'the marks inside a bubble read on its fill (3:1), in all eight themes',
    () {
      test('the ticks (muted and read), the pin and the voice button', () {
        double lum(Color x) => luminanceOf(x.r, x.g, x.b);
        for (final t in zkThemes) {
          final c = t.colors;
          for (final mine in <bool>[true, false]) {
            final fill = bubbleLook(c, mine: mine).fill;
            expect(
              contrastOf(lum(c.fgMuted), lum(fill)),
              greaterThanOrEqualTo(3),
              reason: '${t.key} muted mark mine=$mine',
            );
            expect(
              contrastOf(lum(c.info), lum(fill)),
              greaterThanOrEqualTo(3),
              reason: '${t.key} read tick mine=$mine',
            );
            expect(
              contrastOf(lum(c.accent), lum(fill)),
              greaterThanOrEqualTo(3),
              reason: '${t.key} voice button mine=$mine',
            );
          }
        }
      });
    },
  );

  group('a group conversation, as the site draws a run', () {
    testWidgets(
      'one name over the first of a run, one picture beside the last, none on mine; the ground is the plain surface',
      (tester) async {
        final base = DateTime(2026, 12, 10, 9);
        final items = buildItems(
          group: true,
          messages: <Message>[
            m('a', at: base.toUtc().toIso8601String()),
            m(
              'b',
              at: base
                  .add(const Duration(minutes: 1))
                  .toUtc()
                  .toIso8601String(),
            ),
            m(
              'c',
              at: base
                  .add(const Duration(minutes: 2))
                  .toUtc()
                  .toIso8601String(),
            ),
            m(
              'd',
              at: base
                  .add(const Duration(minutes: 3))
                  .toUtc()
                  .toIso8601String(),
              mine: true,
              author: 'me',
            ),
          ],
        );
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: Directionality(
                  textDirection: TextDirection.rtl,
                  child: ListView(
                    children: <Widget>[
                      for (final it in items)
                        if (it is MessageItem)
                          MessageBubble(
                            item: it,
                            onLongPress: (_) {},
                            group: true,
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final names = find.byWidgetPredicate(
          (w) => w.key is Key && (w.key.toString().contains('author-')),
        );
        expect(
          names,
          findsOneWidget,
          reason: 'one name, over the first message of the run',
        );
        expect(find.byKey(const Key('author-a')), findsOneWidget);
        expect(
          find.byType(ZkAvatar),
          findsOneWidget,
          reason: 'one picture, beside the last message of the run',
        );
        final avatarY = tester.getCenter(find.byType(ZkAvatar)).dy;
        expect(
          avatarY,
          closeTo(tester.getCenter(find.byKey(const Key('bubble-c'))).dy, 40),
        );
        expect(
          tester.getTopLeft(find.byKey(const Key('bubble-d'))).dx,
          lessThan(tester.getTopLeft(find.byKey(const Key('bubble-c'))).dx),
          reason: 'mine at the end (left), theirs at the start',
        );
      },
    );
  });

  group('the items of a conversation', () {
    group('call lines fold as on the site (calls.ts): three or more in a row become one row', () {
      final day = DateTime(2026, 12, 10, 9);
      test('five call lines in a row are ONE row of three calls; a lone start and end stay two lines', () {
        final items = buildItems(messages: <Message>[
          m('a', at: day.toUtc().toIso8601String()),
          call('c1', 'call_started', at: day.add(const Duration(minutes: 1))),
          call('c2', 'call_ended', at: day.add(const Duration(minutes: 9))),
          call('c3', 'call_missed', at: day.add(const Duration(minutes: 20))),
          call('c4', 'call_started', at: day.add(const Duration(minutes: 30))),
          call('c5', 'call_ended', at: day.add(const Duration(minutes: 41))),
          m('b', at: day.add(const Duration(minutes: 50)).toUtc().toIso8601String()),
          call('d1', 'call_started', at: day.add(const Duration(minutes: 55))),
          call('d2', 'call_ended', at: day.add(const Duration(minutes: 58))),
        ]);
        expect(items.map((e) => e.runtimeType.toString()), <String>['DayItem', 'MessageItem', 'CallsItem', 'MessageItem', 'MessageItem', 'MessageItem']);
        final folded = items.whereType<CallsItem>().single;
        expect(folded.lines.map((x) => x.id), <String>['c1', 'c2', 'c3', 'c4', 'c5']);
        expect(folded.count, 3, reason: 'two starts and a missed call: three calls, whatever the ends say');
      });
      test('a run never crosses a day: two days of calls are two runs, or no run when a day has fewer than three', () {
        final items = buildItems(messages: <Message>[
          call('c1', 'call_started', at: DateTime(2026, 12, 9, 23, 50)),
          call('c2', 'call_ended', at: DateTime(2026, 12, 9, 23, 55)),
          call('c3', 'call_started', at: DateTime(2026, 12, 10, 0, 5)),
          call('c4', 'call_ended', at: DateTime(2026, 12, 10, 0, 9)),
          call('c5', 'call_missed', at: DateTime(2026, 12, 10, 0, 30)),
        ]);
        expect(items.map((e) => e.runtimeType.toString()), <String>['DayItem', 'MessageItem', 'MessageItem', 'DayItem', 'CallsItem']);
      });
      test('the count is the larger of the starts and the ends (an end whose start is above the window still counts)', () {
        Message k(String key) => call(key, key, at: day);
        expect(callCount(<Message>[k('call_ended'), k('call_ended'), k('call_ended'), k('call_started')]), 3);
        expect(callCount(<Message>[k('call_started'), k('call_ended'), k('call_missed')]), 2);
        expect(isCallLine(k('call_missed')), isTrue);
        expect(isCallLine(m('x', at: day.toUtc().toIso8601String())), isFalse);
      });
    });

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
    test('the corners of a bubble: all round; the last of a run keeps one small corner at the bottom — mine at the end of the line, the others at its start', () {
      final mineLast = bubbleRadius(mine: true, lastInRun: true);
      expect(mineLast.bottomEnd.x, BubbleMetrics.nearRadius);
      expect(mineLast.bottomStart.x, BubbleMetrics.radius);
      expect(mineLast.topStart.x, BubbleMetrics.radius);
      expect(mineLast.topEnd.x, BubbleMetrics.radius);
      final mineMid = bubbleRadius(mine: true, lastInRun: false);
      expect(
        mineMid.bottomEnd.x,
        BubbleMetrics.radius,
        reason: 'inside a run every corner is round',
      );
      final otherLast = bubbleRadius(mine: false, lastInRun: true);
      expect(otherLast.bottomStart.x, BubbleMetrics.nearRadius);
      expect(otherLast.bottomEnd.x, BubbleMetrics.radius);
      final otherMid = bubbleRadius(mine: false, lastInRun: false);
      expect(otherMid.bottomStart.x, BubbleMetrics.radius);
    });
    test('the widest bubble: 85% of the row, the screen less its side margins, and less the picture beside a group\'s bubbles', () {
      expect(BubbleMetrics.maxWidth(400), closeTo(326.4, 0.01));
      expect(
        BubbleMetrics.maxWidth(400, groupAvatar: true),
        closeTo(297.5, 0.01),
      );
    });
    test('the words, the time and the name read on the bubble in all eight themes, mine and theirs', () {
      double lum(Color x) => luminanceOf(x.r, x.g, x.b);
      for (final t in zkThemes) {
        final c = t.colors;
        for (final mine in <bool>[true, false]) {
          final look = bubbleLook(c, mine: mine);
          expect(
            contrastOf(lum(look.ink), lum(look.fill)),
            greaterThanOrEqualTo(4.5),
            reason: '${t.key} ${mine ? 'mine' : 'theirs'}: the words',
          );
          expect(
            contrastOf(lum(c.fgMuted), lum(look.fill)),
            greaterThanOrEqualTo(4.5),
            reason:
                '${t.key} ${mine ? 'mine' : 'theirs'}: the time and the name',
          );
        }
      }
    });
  });
}
