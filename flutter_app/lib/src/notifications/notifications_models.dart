import '../chat/json.dart';

/// The bell as the site's own door answers it (`GET /api/notifications`: the latest 30 of the space the person is in and the personal ones).
class NotificationItem {
  NotificationItem(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get type => strOr(json, 'type');
  String get title => strOr(json, 'title');
  String? get body => strOf(json, 'body');
  String? get linkUrl => strOf(json, 'linkUrl');
  String? get taskId => strOf(json, 'taskId');
  bool get unread => strOf(json, 'readAt') == null;
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));

  NotificationItem asRead(DateTime at) => NotificationItem(<String, dynamic>{...json, 'readAt': at.toIso8601String()});
}

class NotificationsAnswer {
  NotificationsAnswer(this.json);
  final Map<String, dynamic> json;

  List<NotificationItem> get items => listOfMaps(json, 'items').map(NotificationItem.new).toList(growable: false);
  int get unreadCount => intOr(json, 'unreadCount');

  NotificationsAnswer withItems(List<NotificationItem> items, int unread) => NotificationsAnswer(<String, dynamic>{...json, 'items': <Object?>[for (final i in items) i.json], 'unreadCount': unread});
}
