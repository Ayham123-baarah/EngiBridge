import { Controller, Get, NotFoundException, Param, Res } from '@nestjs/common';
import type { Response } from 'express';
import { resolve } from 'node:path';
import { existsSync } from 'node:fs';

// Only serve validated file names from the private configured uploads directory.
// There is intentionally no arbitrary file read or write endpoint.
@Controller('media')
export class CatalogMediaController {
  @Get('catalog/:filename')
  get(@Param('filename') filename: string, @Res() response: Response) {
    if (!/^[a-f0-9]{64}\.(webp|png|jpg|jpeg|gif)$/.test(filename)) {
      throw new NotFoundException('Image not found');
    }
    const root = resolve(process.env.CATALOG_MEDIA_DIR || './var/catalog-images');
    if (!existsSync(resolve(root, filename))) throw new NotFoundException('Image not found');
    response.setHeader('Cache-Control', 'public, max-age=86400');
    return response.sendFile(filename, { root });
  }
}
