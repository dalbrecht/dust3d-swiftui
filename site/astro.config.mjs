import { writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'astro/config';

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
  integrations: [samples],
  devToolbar: { enabled: false },
  // The cast and the wordmark are read from brand/, one folder up.
  vite: { server: { fs: { allow: [fileURLToPath(new URL('..', import.meta.url))] } } },
});
