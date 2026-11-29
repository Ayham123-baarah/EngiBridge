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
  it('accepts a 48 MP phone JPEG and resizes it without distortion', async () => {
    const buffer = await sharp({ create: { width: 8000, height: 6000, channels: 3,
      background: '#26a8a1' } }).jpeg().toBuffer();
    const meta = await sharp(await normalizeImage({ buffer })).metadata();
    expect(meta.format).toBe('webp');
    expect(meta.width).toBe(1600);
    expect(meta.height).toBe(1200);
    expect(meta.exif).toBeUndefined();
  }, 30000);
  it('accepts still AVIF, TIFF and GIF inputs', async () => {
    const input = { create: { width: 20, height: 10, channels: 3 as const, background: '#26a8a1' } };
    for (const buffer of [await sharp(input).avif().toBuffer(),
      await sharp(input).tiff().toBuffer(), await sharp(input).gif().toBuffer()]) {
      expect((await sharp(await normalizeImage({ buffer })).metadata()).format).toBe('webp');
    }
  });
  it('accepts a JPEG larger than the old 5 MiB limit', async () => {
    const jpeg = await sharp({ create: { width: 20, height: 10, channels: 3,
      background: '#26a8a1' } }).jpeg().toBuffer();
    const buffer = Buffer.concat([jpeg, Buffer.alloc(6 * 1024 * 1024)]);
    expect((await sharp(await normalizeImage({ buffer })).metadata()).format).toBe('webp');
  });
  it('rejects images above the input pixel limit', async () => {
    const buffer = await sharp({ create: { width: 8200, height: 8000, channels: 3,
      background: '#26a8a1' } }).jpeg().toBuffer();
    await expect(normalizeImage({ buffer })).rejects.toThrow();
  }, 30000);
  it('rejects invalid, SVG and oversized input', async () => {
    for (const buffer of [Buffer.from('not an image'),
      Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>'),
      Buffer.alloc(MAX_BYTES + 1)]) {
      await expect(normalizeImage({ buffer })).rejects.toThrow();
    }
  });
});
