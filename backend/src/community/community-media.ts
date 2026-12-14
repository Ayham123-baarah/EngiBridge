import { BadRequestException } from '@nestjs/common';
import sharp from 'sharp';
import { TextDecoder } from 'node:util';
import { validateProjectFile } from '../projects/project-resource-storage.js';

export const COMMUNITY_FILE_LIMIT = 5 * 1024 * 1024;
export const COMMUNITY_FILE_COUNT = 4;
export type CommunityUpload = { buffer: Buffer; originalname: string };
const textExtensions = new Set(['txt','md','c','h','cpp','hpp','py','java','ino','v','sv','vhd','vhdl','js','ts','json','csv','sql','dart','kicad_sch','kicad_pcb']);
export async function prepareCommunityFile(file: CommunityUpload) {
  const raw = file.buffer;
  if (!Buffer.isBuffer(raw) || !raw.length || raw.length > COMMUNITY_FILE_LIMIT)
    throw new BadRequestException('Files must be at most 5 MiB');
  let original = file.originalname;
  if (original.startsWith('engifile-v1-')) {
    try { original = decodeURIComponent(original.slice('engifile-v1-'.length)); }
    catch { throw new BadRequestException('Invalid filename encoding'); }
  } else {
    // Multipart clients may send UTF-8 bytes that are parsed as Latin-1.
    if (/[\u0080-\u00ff]/.test(original) && !/[^\u0000-\u00ff]/.test(original)) {
      try { original = new TextDecoder('utf-8',{fatal:true}).decode(Buffer.from(original,'latin1')); }
      catch { /* Preserve genuine Latin-1 names. */ }
    }
  }
  const name = original.split(/[\\/]/).pop()!.replace(/[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]/g, '').trim();
  const ext = name.split('.').pop()?.toLowerCase() ?? '';
  if (!name || name.length > 150) throw new BadRequestException('Invalid filename');
  if (['jpg','jpeg','png','webp'].includes(ext)) {
    try {
      const input = sharp(raw, { limitInputPixels: 25000000, failOn: 'error' });
      const metadata = await input.metadata();
      if (!['jpeg','png','webp'].includes(metadata.format ?? '')) throw new Error('Unsupported image');
      const bytes = await input.rotate().resize({ width:1600, height:1600, fit:'inside', withoutEnlargement:true }).webp({ quality:82 }).toBuffer();
      if (bytes.length > COMMUNITY_FILE_LIMIT) throw new Error('Image too large');
      return { filename: name.replace(/\.[^.]+$/, '') + '.webp', mime:'image/webp', size:bytes.length, bytes: new Uint8Array(bytes) };
    } catch { throw new BadRequestException('Invalid image'); }
  }
  if (ext === 'pdf') {
    validateProjectFile('PDF', raw);
    return { filename:name, mime:'application/pdf', size:raw.length, bytes:new Uint8Array(raw) };
  }
  if (textExtensions.has(ext)) {
    try {
      const decoded = new TextDecoder('utf-8',{fatal:true}).decode(raw);
      if (/[\x00-\x08\x0b\x0c\x0e-\x1f]/.test(decoded)) throw new Error('Binary data');
    } catch { throw new BadRequestException('Choose a UTF-8 text or source file'); }
    return { filename:name, mime:'text/plain', size:raw.length, bytes:new Uint8Array(raw) };
  }
  throw new BadRequestException('Unsupported attachment type');
}
