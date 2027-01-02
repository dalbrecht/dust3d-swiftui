import assert from 'node:assert/strict';
import { test } from 'node:test';
import { changelogMarkdown } from '../scripts/changelog-markdown.js';
import worker from '../worker/index.js';

const file = () => new Response('0123456789', { headers: { etag: '"a"', 'content-type': 'video/mp4' } });
const get = (headers, method) => worker.fetch(new Request('https://site.test/a.mp4', { headers, method }), { ASSETS: { fetch: async () => file() } });

test('a video can be fetched in parts, as Safari needs', async () => {
  for (const [range, body, where] of [['0-1', '01', '0-1'], ['4-', '456789', '4-9'], ['-3', '789', '7-9'], ['8-99', '89', '8-9'], ['-99', '0123456789', '0-9']]) {
    const part = await get({ range: `bytes=${range}` });
    assert.deepEqual([part.status, part.headers.get('content-range'), await part.text()], [206, `bytes ${where}/10`, body], range);
    assert.equal(part.headers.get('content-type'), 'video/mp4');
  }
});

test('a part past the end is refused, and anything else gets the whole video', async () => {
  const past = await get({ range: 'bytes=10-' });
  assert.deepEqual([past.status, past.headers.get('content-range')], [416, 'bytes */10']);
  for (const headers of [{}, { range: 'bytes=-' }, { range: 'bytes=0-1,4-5' }, { range: 'bytes=0-1', 'if-range': '"old"' }]) {
    const whole = await get(headers);
    assert.deepEqual([whole.status, await whole.text()], [200, '0123456789'], JSON.stringify(headers));
  }
  assert.equal((await get({ range: 'bytes=0-1', 'if-range': '"a"' })).status, 206);
});

test('the Markdown changelog has every release', () => {
  const text = changelogMarkdown(new URL('../src/content/releases/', import.meta.url));
  assert.match(text, /\n## Coming in the first version\n|\n## Version /);
  assert.doesNotMatch(text, /undefined/);
});
