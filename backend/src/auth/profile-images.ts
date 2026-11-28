import { BadRequestException } from '@nestjs/common';
import sharp from 'sharp';

export const PROFILE_MAX_BYTES = 25 * 1024 * 1024;
export const PROFILE_MAX_PIXELS = 80_000_000;

// Keep profile images separate from the smaller, multi-file marketplace limits.
// The decoder reads only the first frame of animated images, strips metadata
// during re-encoding and applies EXIF rotation. Never serve the uploaded bytes.
export async function normalizeProfileImage(file: { buffer: Buffer }, kind: 'avatar' | 'cover'): Promise<Buffer> {
  if (!Buffer.isBuffer(file?.buffer) || !file.buffer.length) {
    throw new BadRequestException('Choose a nonempty image.');
  }
  if (file.buffer.length > PROFILE_MAX_BYTES) {
    throw new BadRequestException('Choose an image up to 25 MiB.');
  }
  try {
    const image = sharp(file.buffer, { limitInputPixels: PROFILE_MAX_PIXELS, failOn: 'error', page: 0, pages: 1 });
    const meta = await image.metadata();
    if (!['jpeg', 'png', 'webp', 'gif', 'tiff', 'heif'].includes(meta.format ?? '') ||
        !meta.width || !meta.height || meta.width * (meta.pageHeight ?? meta.height) > PROFILE_MAX_PIXELS) {
      throw new Error('Unsupported image');
    }
    const edge = kind === 'avatar' ? 2048 : 3840;
    return await image.rotate().resize(edge, edge, { fit: 'inside', withoutEnlargement: true })
      .webp({ quality: 92 }).toBuffer();
  } catch {
    throw new BadRequestException('Could not decode image. Use a valid JPG, PNG, WebP, GIF, TIFF or AVIF (up to 80 MP). HEIC support depends on the server decoder.');
  }
}
