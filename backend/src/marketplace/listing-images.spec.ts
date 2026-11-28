import { describe, expect, it } from 'vitest';
import sharp from 'sharp';
import { normalizeImage, MAX_BYTES } from './listing-images.js';

describe('Listing image normalization', () => {
  it('re-encodes valid PNG to WebP', async () => {
    const buffer = await sharp({ create: { width: 20, height: 10, channels: 3,
      background: '#26a8a1' } }).png().toBuffer();
    const meta = await sharp(await normalizeImage({ buffer })).metadata();
    expect(meta.format).toBe('webp');
    expect(meta.width).toBe(20);
  });
  it('rejects invalid, SVG and oversized input', async () => {
    for (const buffer of [Buffer.from('not an image'),
      Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>'),
      Buffer.alloc(MAX_BYTES + 1)]) {
      await expect(normalizeImage({ buffer })).rejects.toThrow();
    }
  });
});
