import { NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { IMAGE_NAME, normalizeImage, type ListingImageUpload } from '../marketplace/listing-images.js';

export const MAX_PROJECT_IMAGES = 8;
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;

function directory(id: string) {
  if (!UUID.test(id)) throw new NotFoundException('Project image not found');
  return resolve(process.env.PROJECT_MEDIA_DIR || './var/project-media', id);
}

function imagePath(id: string, key: string) {
  if (!IMAGE_NAME.test(key)) throw new NotFoundException('Project image not found');
  return resolve(directory(id), key);
}

export async function storeProjectImage(id: string, file: ListingImageUpload) {
  const bytes = await normalizeImage(file);
  const dir = directory(id);
  const key = randomUUID() + '.webp';
  await mkdir(dir, { recursive: true, mode: 0o700 });
  await writeFile(imagePath(id, key), bytes, { flag: 'wx', mode: 0o600 });
  return key;
}

export async function removeProjectImage(id: string, key: string) {
  await rm(imagePath(id, key), { force: true });
}

export async function removeProjectMedia(id: string) {
  await rm(directory(id), { recursive: true, force: true });
}

export async function readProjectImage(id: string, key: string) {
  try {
    return await readFile(imagePath(id, key));
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code === 'ENOENT') throw new NotFoundException('Project image not found');
    throw error;
  }
}
