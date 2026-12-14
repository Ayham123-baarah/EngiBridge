import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/services/community_repository.dart';

void main() {
  test('community messages only recognize complete internal UUID markers', () {
    const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
    expect(communityPostMessageId(communityPostMessage(id)), id);
    expect(communityPostMessageId('https://example.com/$id'), isNull);
    expect(communityPostMessageId('engibridge:post:wrong'), isNull);
    expect(communityPostMessageId('hello engibridge:post:$id'), isNull);
  });
}
