import { writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'astro/config';
import { agentMarkdown } from '@sagegrouse/astro/agent-markdown';
import { changelogMarkdown } from './scripts/changelog-markdown.js';

const PICTURES = {
  alien: 'cast/stills/alien', camel: 'cast/stills/camel', cockatoo: 'cast/stills/cockatoo', dragon: 'cast/stills/dragon',
  'cast-wide': 'sets/cast-wide', 'cast-phone': 'sets/cast-phone',
};

/** Adds the sample page while developing, and to `pnpm build:samples`. It is never in the published site. */
const samples = {
  name: 'samples',
  hooks: {
    'astro:config:setup': ({ command, injectRoute }) => {
      if (command === 'dev' || process.env.SAMPLES) {
        injectRoute({ pattern: '/samples/street', entrypoint: './src/samples/street.astro' });
      }
    },
    // Opening /samples/street?save-stills saves pictures from the live viewer: each character, and the cast of each street.
    'astro:server:setup': ({ server }) => {
      const pictures = new Map();
      server.middlewares.use('/save-still/', async (request, response) => {
        const name = request.url.slice(1);
        if (request.method !== 'PUT' || !PICTURES[name]) return response.writeHead(404).end();
        const chunks = [];
        for await (const chunk of request) chunks.push(chunk);
        pictures.set(name, Buffer.concat(chunks));
        response.writeHead(204).end();
        // Writing a picture reloads the page, so wait until all have arrived.
        if (pictures.size < Object.keys(PICTURES).length) return;
        for (const [file, picture] of pictures) await writeFile(new URL(`../brand/${PICTURES[file]}.webp`, import.meta.url), picture);
        pictures.clear();
      });
    },
  },
};

export default defineConfig({
  site: 'https://mote3d.donalbrecht.com',
  integrations: [
    samples,
    // Writes each page as Markdown too, for AI agents. The front page's copy is in src/agent-markdown/, and the build stops if the page
    // changes and the copy doesn't.
    agentMarkdown({
      exclude: ['/404', /^\/samples\//],
      generate: () => [{ route: '/changelog/', markdown: changelogMarkdown(new URL('./src/content/releases/', import.meta.url)) }],
      llmsTxt: {
        title: 'Mote3D',
        description: 'A 3D modeling app for the Mac. Draw a creature as connected dots, and a solid body grows around them.',
        details: 'Every page is available as Markdown: request it with `Accept: text/markdown`, or add `index.md` to its address.',
      },
    }),
  ],
  devToolbar: { enabled: false },
  // The cast and the wordmark are read from brand/, one folder up.
  // No script is written into the pages, because public/_headers blocks inline scripts.
  vite: { build: { assetsInlineLimit: 0 }, server: { fs: { allow: [fileURLToPath(new URL('..', import.meta.url))] } } },
});
