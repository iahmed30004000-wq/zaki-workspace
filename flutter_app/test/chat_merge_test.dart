import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/merge.dart';

import 'support/chat_fixtures.dart';

Message m(String id, {String at = '2026-12-10T10:00:00.000Z', bool mine = false, String? status, String body = 'x'}) => Message(msg(id, at: at, mine: mine, status: status, body: body));
ChatRow r(String id, {String kind = 'DM', String? at, bool pinned = false, String? spaceId}) => ChatRow(row(id, kind: kind, at: at ?? '2026-12-10T10:00:00.000Z', pinned: pinned, spaceId: spaceId));

void main() {
  group('the window', () {
    test('a message that arrives replaces the phone\'s copy of the same id and joins in time order', () {
      var w = ConvWindow(messages: <Message>[m('a', at: '2026-12-10T10:00:00.000Z'), m('c', at: '2026-12-10T10:02:00.000Z')], loaded: true);
      w = ChatMerge.window(w, <Message>[m('b', at: '2026-12-10T10:01:00.000Z'), m('c', at: '2026-12-10T10:02:00.000Z', body: 'edited')]);
      expect(w.messages.map((x) => x.id), <String>['a', 'b', 'c']);
      expect(w.messages.last.body, 'edited');
    });

    test('a window that does not reach the newest message does not take a new one (the bottom asks for it); a known one is still replaced', () {
      final w = ConvWindow(messages: <Message>[m('a')], hasNewer: true, loaded: true);
      final next = ChatMerge.window(w, <Message>[m('zz', at: '2026-12-11T10:00:00.000Z'), m('a', body: 'changed')]);
      expect(next.messages.map((x) => x.id), <String>['a']);
      expect(next.messages.single.body, 'changed');
    });

    test('«onlyKnown» ignores a message the window does not hold (the live line tells every conversation about every message)', () {
      final w = ConvWindow(messages: <Message>[m('a')], loaded: true);
      expect(ChatMerge.window(w, <Message>[m('other')], onlyKnown: true).messages.map((x) => x.id), <String>['a']);
    });

    test('a hidden message goes («حذف عندي»)', () {
      final w = ConvWindow(messages: <Message>[m('a'), m('b', at: '2026-12-10T10:01:00.000Z')], loaded: true);
      expect(ChatMerge.window(w, const <Message>[], hidden: <String>['a']).messages.map((x) => x.id), <String>['b']);
    });

    test('the newest page folded into a longer window keeps the older pages scrolled to', () {
      final w = ConvWindow(messages: <Message>[m('1', at: '2026-12-10T09:00:00.000Z'), m('2', at: '2026-12-10T10:00:00.000Z')], hasOlder: true, loaded: true);
      final page = MessagesPage(<String, dynamic>{'messages': <Object>[msg('2', at: '2026-12-10T10:00:00.000Z'), msg('3', at: '2026-12-10T11:00:00.000Z')], 'hasOlder': true});
      final next = ChatMerge.newest(w, page);
      expect(next.messages.map((x) => x.id), <String>['1', '2', '3']);
    });

    test('a page that does not meet the window (many messages while away) replaces it, so no hole is drawn', () {
      final w = ConvWindow(messages: <Message>[m('1', at: '2026-12-10T09:00:00.000Z')], loaded: true);
      final page = MessagesPage(<String, dynamic>{'messages': <Object>[msg('9', at: '2026-12-10T12:00:00.000Z')], 'hasOlder': true});
      expect(ChatMerge.newest(w, page).messages.map((x) => x.id), <String>['9']);
    });

    test('an older page joins in front, and duplicates collapse', () {
      final w = ConvWindow(messages: <Message>[m('2', at: '2026-12-10T10:00:00.000Z')], hasOlder: true, loaded: true);
      final page = MessagesPage(<String, dynamic>{'messages': <Object>[msg('1', at: '2026-12-10T09:00:00.000Z'), msg('2', at: '2026-12-10T10:00:00.000Z')], 'hasOlder': false});
      final next = ChatMerge.page(w, page, older: true);
      expect(next.messages.map((x) => x.id), <String>['1', '2']);
      expect(next.hasOlder, isFalse);
    });

    test('somebody else read: my messages up to then say «read»; later ones and other people\'s do not change; a mark never goes back', () {
      var w = ConvWindow(messages: <Message>[
        m('a', mine: true, status: 'sent', at: '2026-12-10T10:00:00.000Z'),
        m('b', mine: true, status: 'delivered', at: '2026-12-10T10:05:00.000Z'),
        m('c', mine: true, status: 'sent', at: '2026-12-10T10:10:00.000Z'),
        m('d', at: '2026-12-10T10:01:00.000Z'),
      ], loaded: true);
      w = ChatMerge.marks(w, userId: 'u2', at: '2026-12-10T10:06:00.000Z', read: true, me: 'u1');
      expect(w.messages.map((x) => x.status), <String?>['read', 'read', 'sent', null]);
      w = ChatMerge.marks(w, userId: 'u2', at: '2026-12-10T10:20:00.000Z', read: false, me: 'u1');
      expect(w.messages.first.status, 'read', reason: 'delivered never overwrites read');
      expect(w.messages[2].status, 'delivered');
      expect(ChatMerge.marks(w, userId: 'u1', at: '2026-12-10T10:20:00.000Z', read: true, me: 'u1'), same(w), reason: 'my own mark changes nothing');
    });
  });

  group('the rows', () {
    test('a changed row replaces its old one, a removed one goes, and a topic joins the one list only when it is already there', () {
      final current = <ChatRow>[r('a'), r('b'), r('t1', kind: 'TOPIC')];
      final next = ChatMerge.rows(current, <ChatRow>[ChatRow(row('a', unread: 5)), r('new-topic', kind: 'TOPIC'), r('new-dm')], <String>['b']);
      expect(next.map((x) => x.id), <String>['a', 't1', 'new-dm']);
      expect(next.first.unread, 5);
    });

    test('in one space\'s list only that space\'s topics and the private chats join', () {
      final next = ChatMerge.rows(<ChatRow>[], <ChatRow>[r('x', kind: 'TOPIC', spaceId: 's1'), r('y', kind: 'TOPIC', spaceId: 's2'), r('z', kind: 'SPACE')], const <String>[], scope: 'space', spaceId: 's1');
      expect(next.map((x) => x.id), <String>['x']);
    });

    test('the order: my pins first, then the newest message first, a row with no message last', () {
      final rows = <ChatRow>[
        r('old', at: '2026-12-01T10:00:00.000Z'),
        ChatRow(<String, dynamic>{'id': 'empty', 'kind': 'DM', 'title': 'x'}),
        r('new', at: '2026-12-09T10:00:00.000Z'),
        r('pinned', at: '2026-11-01T10:00:00.000Z', pinned: true),
      ];
      expect(ChatMerge.ordered(rows).map((x) => x.id), <String>['pinned', 'new', 'old', 'empty']);
    });
  });

  group('the tabs', () {
    final rows = <ChatRow>[
      ChatRow(row('dm1', unread: 2)),
      ChatRow(row('g1', kind: 'GROUP')),
      ChatRow(row('t1', kind: 'TOPIC', unread: 1, mentions: 1, spaceId: 's1')),
      ChatRow(row('arch', unread: 4, archived: true)),
      ChatRow(row('marked', markedUnread: true)),
    ];
    test('an archived chat lives only in «الأرشيف»', () {
      expect(ChatFilter.of(rows, ListTab.all).map((x) => x.id), <String>['dm1', 'g1', 't1', 'marked']);
      expect(ChatFilter.of(rows, ListTab.archive).map((x) => x.id), <String>['arch']);
    });
    test('unread counts a manual «غير مقروء» mark; direct = private chats and groups; spaces = the rest; mentions', () {
      expect(ChatFilter.of(rows, ListTab.unread).map((x) => x.id), <String>['dm1', 't1', 'marked']);
      expect(ChatFilter.of(rows, ListTab.dms).map((x) => x.id), <String>['dm1', 'g1', 'marked']);
      expect(ChatFilter.of(rows, ListTab.spaces).map((x) => x.id), <String>['t1']);
      expect(ChatFilter.of(rows, ListTab.mentions).map((x) => x.id), <String>['t1']);
    });
    test('a folder of the person\'s own follows its include and exclude rules', () {
      final folder = ChatFolder(<String, dynamic>{
        'id': 'f1',
        'name': 'شغل',
        'include': <String, dynamic>{'spaces': true, 'conversationIds': <String>['dm1']},
        'exclude': <String, dynamic>{'read': true},
      });
      expect(ChatFilter.of(rows, ListTab.custom(folder)).map((x) => x.id), <String>['dm1', 't1']);
    });
    test('the number on a tab counts chats with something waiting', () {
      expect(ChatFilter.badge(rows, ListTab.all), 3);
      expect(ChatFilter.badge(rows, ListTab.archive), 1);
    });
  });
}
