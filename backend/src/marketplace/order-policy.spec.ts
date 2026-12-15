import { describe, expect, it } from 'vitest';
import { nextOrderStatus, releasesStock } from './order-policy.js';

describe('marketplace order transitions', () => {
  it('allows seller acceptance and buyer confirmation', () => {
    expect(nextOrderStatus('PENDING', 'ACCEPT', false)).toBe('ACCEPTED');
    expect(nextOrderStatus('ACCEPTED', 'COMPLETE', true)).toBe('COMPLETED');
    expect(releasesStock('COMPLETED')).toBe(false);
  });
  it('allows cancellation and rejection to release stock', () => {
    expect(nextOrderStatus('PENDING', 'REJECT', false)).toBe('REJECTED');
    expect(nextOrderStatus('ACCEPTED', 'CANCEL', true)).toBe('CANCELLED');
    expect(nextOrderStatus('PENDING', 'CANCEL', false)).toBe('CANCELLED');
    expect(releasesStock('REJECTED')).toBe(true);
    expect(releasesStock('CANCELLED')).toBe(true);
  });
  it('denies unauthorized and repeated actions', () => {
    expect(() => nextOrderStatus('PENDING', 'ACCEPT', true)).toThrow();
    expect(() => nextOrderStatus('PENDING', 'REJECT', true)).toThrow();
    expect(() => nextOrderStatus('ACCEPTED', 'COMPLETE', false)).toThrow();
    expect(() => nextOrderStatus('PENDING', 'COMPLETE', true)).toThrow();
    expect(() => nextOrderStatus('CANCELLED', 'CANCEL', true)).toThrow();
    expect(() => nextOrderStatus('COMPLETED', 'CANCEL', false)).toThrow();
  });
});
