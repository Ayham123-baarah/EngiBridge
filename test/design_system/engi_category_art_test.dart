import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_category_art.dart';

void main() {
  test('photo paths are stable and Arduino has its own photo until taxonomy migration', () {
    expect(EngiCategoryArt.assetFor('Arduino'), 'assets/brand/category-arduino.webp');
    expect(EngiCategoryArt.assetFor('Microcontrollers & Boards'), 'assets/brand/category-board.webp');
    expect(EngiCategoryArt.assetFor('Sensors'), 'assets/brand/category-sensor.webp');
    expect(EngiCategoryArt.assetFor('Other'), isNull);
  });
  test('category artwork distinguishes the catalog families without using product images', () {
    expect(EngiCategoryArt.kindFor('Arduino'), 'board');
    expect(EngiCategoryArt.kindFor('Microcontrollers & Boards'), 'board');
    expect(EngiCategoryArt.kindFor('Sensors'), 'sensor');
    expect(EngiCategoryArt.kindFor('Motors & Actuators'), 'motor');
    expect(EngiCategoryArt.kindFor('Motor Drivers'), 'driver');
    expect(EngiCategoryArt.kindFor('Power & Batteries'), 'power');
    expect(EngiCategoryArt.kindFor('Communication Modules'), 'radio');
    expect(EngiCategoryArt.kindFor('Displays & Input'), 'display');
    expect(EngiCategoryArt.kindFor('Electronic Components'), 'electronic');
    expect(EngiCategoryArt.kindFor('Wires & Connectors'), 'wire');
    expect(EngiCategoryArt.kindFor('Mechanical Components'), 'mechanical');
    expect(EngiCategoryArt.kindFor('Other'), 'other');
  });
}
