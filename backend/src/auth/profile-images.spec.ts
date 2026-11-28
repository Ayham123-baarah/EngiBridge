import { describe, expect, it } from 'vitest';
import sharp from 'sharp';
import { normalizeProfileImage, PROFILE_MAX_BYTES } from './profile-images.js';

describe('Profile image normalization', () => {
  it('accepts a 20 MP photo and preserves high-quality avatar and cover dimensions', async () => {
    const buffer = await sharp({ create: { width: 5000, height: 4000, channels: 3,
      background: '#246f69' } }).jpeg().toBuffer();
    const avatar = await sharp(await normalizeProfileImage({ buffer }, 'avatar')).metadata();
    const cover = await sharp(await normalizeProfileImage({ buffer }, 'cover')).metadata();
    expect(avatar.format).toBe('webp');
    expect(avatar.width).toBe(2048);
    expect(cover.width).toBe(3840);
    expect(cover.height).toBe(3072);
    expect(cover.exif).toBeUndefined();
  }, 30000);
  it('accepts GIF, TIFF and AVIF photos without enlarging them', async () => {
    for (const format of ['gif', 'tiff', 'avif'] as const) {
      const buffer = await sharp({ create: { width: 48, height: 24, channels: 3,
        background: '#246f69' } }).toFormat(format).toBuffer();
      const meta = await sharp(await normalizeProfileImage({ buffer }, 'avatar')).metadata();
      expect(meta.format).toBe('webp');
      expect(meta.width).toBe(48);
    }
  }, 30000);
  it('still rejects invalid, SVG and excessively large files', async () => {
    for (const buffer of [Buffer.from('bad'), Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>'),
      Buffer.alloc(PROFILE_MAX_BYTES + 1)]) {
      await expect(normalizeProfileImage({ buffer }, 'avatar')).rejects.toThrow();
    }
  });
});
