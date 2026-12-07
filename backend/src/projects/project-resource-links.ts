import { BadRequestException } from '@nestjs/common';

export function safeProjectUrl(raw: string) {
  try {
    const url = new URL(raw.trim());
    if (url.protocol !== 'https:' || url.username || url.password || !url.hostname || url.href.length > 2048) throw Error();
    return url.href;
  } catch { throw new BadRequestException('Use a valid HTTPS link without credentials'); }
}

export function youtubeUrl(raw: string) {
  const url = new URL(safeProjectUrl(raw));
  let video = '';
  if (url.port) throw new BadRequestException('Use a valid YouTube video link');
  if (url.hostname === 'youtu.be') video = url.pathname.slice(1);
  else if (['youtube.com', 'www.youtube.com', 'm.youtube.com'].includes(url.hostname)) {
    if (url.pathname === '/watch') video = url.searchParams.get('v') ?? '';
    else if (/^\/(shorts|embed)\//.test(url.pathname)) video = url.pathname.split('/')[2] ?? '';
  }
  if (!/^[A-Za-z0-9_-]{11}$/.test(video)) throw new BadRequestException('Use a valid YouTube video link');
  return 'https://www.youtube.com/watch?v=' + video;
}
