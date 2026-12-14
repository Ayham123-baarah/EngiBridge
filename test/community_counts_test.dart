import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/community_counts.dart';

void main() {
  test('community counts handle singular, plural and zero', () {
    expect(communityReactionSummary(0, 0), 'No reactions yet');
    expect(communityReactionSummary(3, 1), '1 person reacted · 3 reactions');
    expect(communityReactionSummary(1, 1), '1 person reacted · 1 reaction');
    expect(communityCommentCount(1), '1 comment');
    expect(communityCommentCount(2), '2 comments');
    expect(communityCommentCount(2, arabic: true), 'تعليقان');
  });
}
