import { catalog } from './catalog.mjs';

function rangeFor(header, size) {
  const match = /^bytes=(\d*)-(\d*)$/.exec(header);
  if (!match || (!match[1] && !match[2])) return null;
  const start = match[1] ? Number(match[1]) : Math.max(0, size - Number(match[2]));
  const end = match[1] && match[2] ? Math.min(Number(match[2]), size - 1) : size - 1;
  if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) || start > end || start >= size) return null;
  return { offset: start, length: end - start + 1 };
}

export default {
  async fetch(request, env) {
    if (!env.DEVICE_TOKEN) return new Response('Serviço indisponível', { status: 503 });
    if (request.headers.get('Authorization') !== `Bearer ${env.DEVICE_TOKEN}`) return new Response('Acesso não autorizado', { status: 401 });
    if (!['GET', 'HEAD'].includes(request.method)) return new Response(null, { status: 405, headers: { Allow: 'GET, HEAD' } });
    const tracks = env.CATALOG || catalog;
    const path = new URL(request.url).pathname;
    const headers = new Headers({ 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff' });
    if (path === '/catalog') {
      headers.set('Content-Type', 'application/json');
      return new Response(request.method === 'HEAD' ? null : JSON.stringify(tracks.map(({ key, ...track }) => track)), { headers });
    }
    const track = tracks.find(item => path === `/tracks/${item.id}`);
    if (!track) return new Response(null, { status: 404 });
    const rangeHeader = request.headers.get('Range');
    const range = rangeHeader ? rangeFor(rangeHeader, track.size) : undefined;
    if (rangeHeader && !range) return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${track.size}` } });
    headers.set('Content-Type', 'audio/mpeg');
    headers.set('Accept-Ranges', 'bytes');
    headers.set('Content-Length', String(range?.length ?? track.size));
    if (range) headers.set('Content-Range', `bytes ${range.offset}-${range.offset + range.length - 1}/${track.size}`);
    const status = range ? 206 : 200;
    if (request.method === 'HEAD') return new Response(null, { status, headers });
    try {
      const object = await env.MUSIC.get(track.key, range ? { range } : undefined);
      if (!object) return new Response(null, { status: 404 });
      if (object.size !== track.size) return new Response('Catálogo desatualizado', { status: 503 });
      headers.set('ETag', object.httpEtag);
      return new Response(object.body, { status, headers });
    } catch {
      return new Response('Não foi possível carregar a música', { status: 503 });
    }
  },
};
