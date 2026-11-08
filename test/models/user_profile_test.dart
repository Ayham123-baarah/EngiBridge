import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/user_profile.dart';

void main() {
  group('UserProfile.normalizeDisplayName', () {
    test('trims surrounding whitespace', () {
      expect(UserProfile.normalizeDisplayName('  Ahmad  '), 'Ahmad');
    });

    test('allows exactly two characters', () {
      expect(UserProfile.normalizeDisplayName('AB'), 'AB');
    });

    test('allows exactly eighty characters', () {
      expect(UserProfile.normalizeDisplayName('A' * 80), 'A' * 80);
    });

    test('rejects a name that is too short after trimming', () {
      expect(
        () => UserProfile.normalizeDisplayName(' A '),
        throwsFormatException,
      );
    });

    test('rejects a name longer than eighty characters', () {
      expect(
        () => UserProfile.normalizeDisplayName('A' * 81),
        throwsFormatException,
      );
    });

    test('counts Unicode code points for non-BMP characters', () {
      expect(UserProfile.normalizeDisplayName('😀😀'), '😀😀');
    });
  });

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
