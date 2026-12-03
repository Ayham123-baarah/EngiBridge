import 'package:engibridge/screens/messaging_activity_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('relative notification age handles recent, past and future timestamps', () {
    final now = DateTime.utc(2026, 12, 3, 12);
    expect(notificationAge(now.add(const Duration(seconds: 5)), now), 'Just now');
    expect(notificationAge(now.subtract(const Duration(seconds: 59)), now), 'Just now');
    expect(notificationAge(now.subtract(const Duration(minutes: 1)), now), '1 minute ago');
    expect(notificationAge(now.subtract(const Duration(minutes: 5)), now), '5 minutes ago');
    expect(notificationAge(now.subtract(const Duration(hours: 2)), now), '2 hours ago');
    expect(notificationAge(now.subtract(const Duration(days: 1)), now), '1 day ago');
  });
}
