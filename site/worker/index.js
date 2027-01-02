import { serveAgentMarkdown } from '@sagegrouse/astro/worker';
import { partOf } from './range.js';

// The characters are for personal learning only (see brand/LICENSE), so AI training is declined.
const contentSignal = 'ai-train=no, search=yes, ai-input=yes';

export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname.endsWith('.mp4')) return partOf(request, await env.ASSETS.fetch(request));
    return serveAgentMarkdown(request, env.ASSETS, { contentSignal });
  },
};
