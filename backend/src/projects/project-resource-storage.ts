import { BadRequestException, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { mkdir, rm, stat, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';

export const MAX_VIDEO_BYTES = 50 * 1024 * 1024;
export const MAX_PDF_BYTES = 15 * 1024 * 1024;
export type FileKind = 'VIDEO' | 'PDF';
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const KEY = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}\.(mp4|pdf)$/;

function pathFor(id: string, key: string) {
  if (!UUID.test(id) || !KEY.test(key)) throw new NotFoundException('Project file not found');
  return resolve(process.env.PROJECT_MEDIA_DIR || './var/project-media', id, key);
}

// Container signature checks are not a full codec or malware scan.
export function validateProjectFile(kind: FileKind, bytes: Buffer) {
  const limit = kind === 'VIDEO' ? MAX_VIDEO_BYTES : MAX_PDF_BYTES;
  if (!Buffer.isBuffer(bytes) || !bytes.length || bytes.length > limit) {
    throw new BadRequestException(kind === 'VIDEO' ? 'Choose an MP4 of at most 50 MiB' : 'Choose a PDF of at most 15 MiB');
  }
  if (kind === 'PDF') {
    if (!/^%PDF-[12]\.\d/.test(bytes.subarray(0, 8).toString('ascii')) ||
        !bytes.subarray(-1024).toString('latin1').includes('%%EOF')) {
      throw new BadRequestException('Invalid PDF file');
    }
  } else {
    if (bytes.length < 16 || bytes.toString('ascii', 4, 8) !== 'ftyp' ||
        bytes.readUInt32BE(0) < 16 || bytes.readUInt32BE(0) > bytes.length ||
        !['isom', 'iso2', 'mp41', 'mp42', 'avc1', 'M4V ', 'iso5', 'iso6', 'dash'].includes(bytes.toString('ascii', 8, 12))) {
      throw new BadRequestException('Choose a supported MP4 container');
    }
  }
}

export async function storeProjectFile(id: string, kind: FileKind, bytes: Buffer) {
  validateProjectFile(kind, bytes);
  const key = randomUUID() + (kind === 'VIDEO' ? '.mp4' : '.pdf');
  const path = pathFor(id, key);
  await mkdir(resolve(path, '..'), { recursive: true, mode: 0o700 });
  try { await writeFile(path, bytes, { flag: 'wx', mode: 0o600 }); }
  catch (error) {
    if ((error as NodeJS.ErrnoException).code !== 'EEXIST') await rm(path, { force: true }).catch(() => undefined);
    throw error;
  }
  return key;
}

export async function removeProjectFile(id: string, key: string) {
  await rm(pathFor(id, key), { force: true });
}

export async function openProjectFile(id: string, key: string, kind: FileKind) {
  if (!key.endsWith(kind === 'VIDEO' ? '.mp4' : '.pdf')) throw new NotFoundException('Project file not found');
  const path = pathFor(id, key);
  try {
    const info = await stat(path);
    if (!info.isFile()) throw new NotFoundException('Project file not found');
    return { size: info.size, stream: (start?: number, end?: number) => createReadStream(path, { start, end }) };
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === 'ENOENT') throw new NotFoundException('Project file not found');
    throw error;
  }
}
