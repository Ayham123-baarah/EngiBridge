import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/marketplace_search.dart';

void main() {
  test('suggestions are real names, distinct, ranked, and limited', () {
    const names = ['Arduino Mega', 'Arduino Uno', 'arduino uno', 'Sensor', 'Mega Arduino'];
    expect(marketplaceSuggestions(names, 'arduino', limit: 2), ['Arduino Mega', 'Arduino Uno']);
    expect(marketplaceSuggestions(names, 'ardunio uno'), ['Arduino Uno']);
    expect(marketplaceSuggestions(names, 'unknown'), isEmpty);
    expect(marketplaceSuggestions(names, ''), isEmpty);
  });
  test('tolerates one letter edit but does not fuzzy match numeric models', () {
    expect(marketplaceSearchMatches('HC-SR04 sensor', marketplaceSearchWords('hc sr04')), isTrue);
    expect(marketplaceSearchMatches('Arduino 2560', marketplaceSearchWords('Arduino 2561')), isFalse);
    expect(marketplaceSearchMatches('محرك صغير', marketplaceSearchWords('محرك')), isTrue);
    expect(marketplaceSearchMatches('sensor', marketplaceSearchWords('senosr')), isTrue);
  });
}
