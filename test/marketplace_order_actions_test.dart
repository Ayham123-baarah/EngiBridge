import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/marketplace_orders_screen.dart';

void main() {
  test('summary active filter includes pending and accepted only', () {
    expect(marketplaceOrderMatchesStatus('active', 'PENDING'), isTrue);
    expect(marketplaceOrderMatchesStatus('active', 'ACCEPTED'), isTrue);
    expect(marketplaceOrderMatchesStatus('active', 'COMPLETED'), isFalse);
    expect(marketplaceOrderMatchesStatus('active', 'CANCELLED'), isFalse);
    expect(marketplaceOrderMatchesStatus('active', 'REJECTED'), isFalse);
    expect(marketplaceOrderMatchesStatus('all', 'REJECTED'), isTrue);
    expect(marketplaceOrderMatchesStatus('COMPLETED', 'COMPLETED'), isTrue);
    expect(marketplaceOrderMatchesStatus('COMPLETED', 'PENDING'), isFalse);
  });

  test('completed totals exclude active and cancelled orders', () {
    expect(completedOrderTotal([
      {'status': 'COMPLETED', 'totalPriceIls': '12.30'},
      {'status': 'COMPLETED', 'totalPriceIls': '0.70'},
      {'status': 'PENDING', 'totalPriceIls': '100'},
      {'status': 'CANCELLED', 'totalPriceIls': '50'},
    ]), '13.00');
    expect(completedOrderTotal([]), '0.00');
  });
  test('order reference is readable and stable', () {
    expect(orderReference('12345678-abcd-4000-8000-000000000000'), '12345678ABCD');
  });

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
