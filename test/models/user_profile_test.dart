import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/user_profile.dart';

void main() {
  group('UserProfile.fromJson', () {
    test('reads the id and display name from a valid database row', () {
      final profile = UserProfile.fromJson(const {
        'id': 'account-123',
        'display_name': 'Ahmad Engineer',
      });

      expect(profile.id, 'account-123');
      expect(profile.displayName, 'Ahmad Engineer');
    });

    test('rejects a row without a user id', () {
      expect(
        () => UserProfile.fromJson(const {'display_name': 'Ahmad'}),
        throwsFormatException,
      );
    });

    test('rejects an empty display name', () {
      expect(
        () => UserProfile.fromJson(const {
          'id': 'account-123',
          'display_name': '   ',
        }),
        throwsFormatException,
      );
    });

    test('rejects unexpected field types', () {
      expect(
        () => UserProfile.fromJson(const {
          'id': 'account-123',
          'display_name': 123,
        }),
        throwsFormatException,
      );
    });
  });
}
