import { describe, expect, it } from 'vitest';
import { prepareCommunityFile } from './community-media.js';

describe('community attachments', () => {
  it('accepts UTF-8 source as inert text', async () => {
    const file = await prepareCommunityFile({originalname:'main.c',buffer:Buffer.from('int main() {}')});
    expect(file).toMatchObject({filename:'main.c',mime:'text/plain',size:13});
  });
  it('rejects executable files and binary text', async () => {
    await expect(prepareCommunityFile({originalname:'app.exe',buffer:Buffer.from('MZ')})).rejects.toThrow('Unsupported');
    await expect(prepareCommunityFile({originalname:'app.c',buffer:Buffer.from([0,255])})).rejects.toThrow('UTF-8');
  });
  it('rejects invalid images and PDFs', async () => {
    await expect(prepareCommunityFile({originalname:'fake.png',buffer:Buffer.from('not image')})).rejects.toThrow('Invalid image');
    await expect(prepareCommunityFile({originalname:'fake.pdf',buffer:Buffer.from('not pdf')})).rejects.toThrow('Invalid PDF');
  });

  it('preserves Arabic filenames transported as ASCII', async () => {
    const filename = 'مشروع هندسي.c';
    const file = await prepareCommunityFile({originalname:'engifile-v1-'+encodeURIComponent(filename),buffer:Buffer.from('int main() {}')});
    expect(file.filename).toBe(filename);
  });
});
