import { describe, expect, it, afterEach } from 'vitest';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { openProjectFile, removeProjectFile, storeProjectFile, validateProjectFile } from './project-resource-storage.js';
import { safeProjectUrl, youtubeUrl } from './project-resource-links.js';

const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const previous = process.env.PROJECT_MEDIA_DIR;
let root: string | undefined;
afterEach(async () => {
  if (root) await rm(root, { recursive: true, force: true });
  root = undefined;
  if (previous === undefined) delete process.env.PROJECT_MEDIA_DIR;
  else process.env.PROJECT_MEDIA_DIR = previous;
});

describe('Project resource validation and storage', () => {
  it('normalizes supported YouTube links', () => {
    expect(youtubeUrl('https://youtu.be/dQw4w9WgXcQ?t=12')).toBe('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    expect(youtubeUrl('https://www.youtube.com/shorts/dQw4w9WgXcQ')).toBe('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
  });
  it('rejects impersonated hosts and unsafe links', () => {
    expect(() => youtubeUrl('https://youtube.com.example.org/watch?v=dQw4w9WgXcQ')).toThrow();
    expect(() => safeProjectUrl('javascript:alert(1)')).toThrow();
    expect(() => safeProjectUrl('https://user:pass@example.com/')).toThrow();
    expect(safeProjectUrl('https://github.com/example/project')).toBe('https://github.com/example/project');
  });
  it('checks file signatures and size', () => {
    expect(() => validateProjectFile('PDF', Buffer.from('not pdf'))).toThrow();
    expect(() => validateProjectFile('VIDEO', Buffer.from('not video'))).toThrow();
    const mp4 = Buffer.alloc(16);
    mp4.writeUInt32BE(16, 0); mp4.write('ftypisom', 4);
    expect(() => validateProjectFile('VIDEO', mp4)).not.toThrow();
    expect(() => validateProjectFile('PDF', Buffer.alloc(15 * 1024 * 1024 + 1))).toThrow();
  });
  it('stores an immutable PDF and serves bytes without accepting traversal', async () => {
    root = await mkdtemp(join(tmpdir(), 'engi-resource-'));
    process.env.PROJECT_MEDIA_DIR = root;
    const bytes = Buffer.from('%PDF-1.7\nfixture\n%%EOF');
    const key = await storeProjectFile(id, 'PDF', bytes);
    const file = await openProjectFile(id, key, 'PDF');
    const chunks: Buffer[] = [];
    for await (const chunk of file.stream()) chunks.push(Buffer.from(chunk));
    expect(Buffer.concat(chunks)).toEqual(bytes);
    await expect(openProjectFile(id, '../secret.pdf', 'PDF')).rejects.toThrow('Project file not found');
    await expect(openProjectFile(id, key, 'VIDEO')).rejects.toThrow('Project file not found');
    await removeProjectFile(id, key);
    await expect(openProjectFile(id, key, 'PDF')).rejects.toThrow('Project file not found');
  });
});
