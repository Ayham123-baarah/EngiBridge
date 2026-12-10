/// Group message notifications by conversation; retain the latest event and counts.
List<Map<String, dynamic>> groupMessageNotifications(List<Map<String, dynamic>> rows) {
  final sorted = [...rows]..sort((a, b) =>
    ('${b['createdAt']}').compareTo('${a['createdAt']}'));
  final groups = <String, Map<String, dynamic>>{};
  for (final row in sorted) {
    final id = row['conversationId'];
    if (id is! String) continue;
    final group = groups.putIfAbsent(id, () => {...row, 'messageCount': 0, 'unreadCount': 0});
    group['messageCount'] = (group['messageCount'] as int) + 1;
    if (row['readAt'] == null) {
      group['unreadCount'] = (group['unreadCount'] as int) + 1;
      group['readAt'] = null;
    }
  }
  return groups.values.toList();
}

