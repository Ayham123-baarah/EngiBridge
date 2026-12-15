import { describe, it, expect, vi } from 'vitest';
import { AuthEntryRateLimit } from './auth-entry-rate-limit.js';

describe('AuthEntryRateLimit',()=>{
  it('limits repeated login and registration independently and resets after expiry',()=>{
    const clock=vi.spyOn(Date,'now').mockReturnValue(1000);
    try {
      const limit=new AuthEntryRateLimit();
      for(let i=0;i<30;i++) limit.check('local','login');
      expect(()=>limit.check('local','login')).toThrow('Too many requests');
      expect(()=>limit.check('other','login')).not.toThrow();
      for(let i=0;i<8;i++) limit.check('local','register');
      expect(()=>limit.check('local','register')).toThrow('Too many requests');
      expect(()=>limit.check('local','username')).not.toThrow();
      clock.mockReturnValue(1000+15*60_000);
      expect(()=>limit.check('local','login')).not.toThrow();
    } finally { clock.mockRestore(); }
  });
});
