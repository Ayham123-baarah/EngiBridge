/// Most recently created catalog records, independent of API display order.
List<Map<String, dynamic>> latestComponents(
  Iterable<Map<String, dynamic>> components, {
  int limit = 4,
}) {
  DateTime? created(Map<String, dynamic> row) =>
      DateTime.tryParse(row['createdAt']?.toString() ?? '');

  final sorted = components.toList()
    ..sort((a, b) {
      final first = created(a);
      final second = created(b);
      if (first != null && second == null) return -1;
      if (first == null && second != null) return 1;
      if (first != null && second != null) {
        final byDate = second.compareTo(first);
        if (byDate != 0) return byDate;
      }
      return '${a['id']}'.compareTo('${b['id']}');
    });
  return sorted.take(limit).toList();
}
