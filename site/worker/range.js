/** Answers a request for part of a file. Safari won't play a video without this, and Cloudflare's static assets always send the whole file. */
export async function partOf(request, response) {
  const [, first, last] = request.headers.get('range')?.match(/^bytes=(\d*)-(\d*)$/) ?? [];
  const condition = request.headers.get('if-range');
  if (request.method !== 'GET' || response.status !== 200 || !(first || last) || (condition && condition !== response.headers.get('etag'))) return response;
  const file = await response.arrayBuffer();
  const size = file.byteLength;
  const start = first ? Number(first) : Math.max(0, size - Number(last));
  const end = first && last ? Math.min(Number(last), size - 1) : size - 1;
  const headers = new Headers(response.headers);
  headers.delete('content-length');
  headers.set('accept-ranges', 'bytes');
  if (start > end) {
    headers.set('content-range', `bytes */${size}`);
    return new Response(null, { status: 416, headers });
  }
  headers.set('content-range', `bytes ${start}-${end}/${size}`);
  return new Response(file.slice(start, end + 1), { status: 206, headers });
}
