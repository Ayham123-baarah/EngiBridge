import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/marketplace_orders_screen.dart';

void main() {
  test('seller can accept or reject only pending orders', () {
    expect(marketplaceOrderActions('PENDING', true).map((a) => a.action), ['ACCEPT', 'REJECT', 'CANCEL']);
    expect(marketplaceOrderActions('ACCEPTED', true).map((a) => a.action), ['CANCEL']);
  });
  test('buyer confirms receipt only after acceptance', () {
    expect(marketplaceOrderActions('PENDING', false).map((a) => a.action), ['CANCEL']);
    expect(marketplaceOrderActions('ACCEPTED', false).map((a) => a.action), ['CANCEL', 'COMPLETE']);
  });
  test('closed orders have no actions', () {
    for (final status in ['REJECTED', 'CANCELLED', 'COMPLETED']) {
      expect(marketplaceOrderActions(status, true), isEmpty);
      expect(marketplaceOrderActions(status, false), isEmpty);
    }
  });
}
