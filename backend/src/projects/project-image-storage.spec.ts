import { describe, expect, it, afterEach } from 'vitest';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import { storeProjectImage, readProjectImage, removeProjectImage } from './project-image-storage.js';

const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const previous = process.env.PROJECT_MEDIA_DIR;
let root: string | undefined;

afterEach(async () => {
  if (root) await rm(root, { recursive: true, force: true });
  root = undefined;
  if (previous === undefined) delete process.env.PROJECT_MEDIA_DIR;
  else process.env.PROJECT_MEDIA_DIR = previous;
});

describe('Project image storage', () => {
  it('normalizes and stores a real image then removes it', async () => {
    root = await mkdtemp(join(tmpdir(), 'engi-project-'));
    process.env.PROJECT_MEDIA_DIR = root;
    const buffer = await sharp({ create: { width: 2000, height: 1000, channels: 3, background: 'red' } }).png().toBuffer();
    const key = await storeProjectImage(id, { buffer });
    expect(key).toMatch(/\.webp$/);
    const meta = await sharp(await readProjectImage(id, key)).metadata();
    expect(meta).toMatchObject({ format: 'webp', width: 1600, height: 800 });
    await removeProjectImage(id, key);
    await expect(readProjectImage(id, key)).rejects.toThrow('Project image not found');
  });

  it('rejects invalid images and path traversal', async () => {
    await expect(storeProjectImage(id, { buffer: Buffer.from('not an image') })).rejects.toThrow();
    await expect(readProjectImage(id, '../secret')).rejects.toThrow('Project image not found');
  });
});
