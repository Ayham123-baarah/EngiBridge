import 'package:engibridge/utils/group_message_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('groups recent messages by conversation and preserves unread state', () {
    final rows = <Map<String, dynamic>>[
      {'id': 'old', 'conversationId': 'one', 'createdAt': '2026-12-01T09:00:00Z', 'readAt': null},
      {'id': 'other', 'conversationId': 'two', 'createdAt': '2026-12-01T10:00:00Z', 'readAt': '2026-12-01T11:00:00Z'},
      {'id': 'latest', 'conversationId': 'one', 'createdAt': '2026-12-01T12:00:00Z', 'readAt': '2026-12-01T13:00:00Z'},
    ];
    final grouped = groupMessageNotifications(rows);
    expect(grouped.length, 2);
    expect(grouped.first['id'], 'latest');
    expect(grouped.first['messageCount'], 2);
    expect(grouped.first['unreadCount'], 1);
    expect(grouped.first['readAt'], isNull);
    expect(grouped.last['unreadCount'], 0);
    expect(rows.last['readAt'], isNotNull);
  });

  test('empty and invalid notifications do not produce groups', () {
    expect(groupMessageNotifications([]), isEmpty);
    expect(groupMessageNotifications([{'id': 'invalid'}]), isEmpty);
  });
}
