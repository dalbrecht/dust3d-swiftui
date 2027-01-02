import { defineConfig, z } from '@sagegrouse/core';

export default defineConfig({
  contentRoot: 'content',

  contentTypes: {
    // A guide reaches review only after its steps have been done in the app.
    guide: {
      schema: z.object({
        title: z.string(),
        summary: z.string(),
        track: z.enum(['start', 'dive']),
        order: z.number().int(),
        character: z.enum(['alien', 'camel', 'cockatoo', 'dragon']).optional(),
      }),
      stages: ['outline', 'draft', 'review', 'publish'],
      pipelineFields: { notes: z.string().optional() },
      publishTo: 'src/content/guides',
    },
    // What changed in each version, written for people who use the app. CHANGELOG.md has every detail.
    release: {
      schema: z.object({
        title: z.string(),
        summary: z.string(),
        date: z.coerce.date().optional(),
      }),
      stages: [],
      location: 'src/content/releases',
    },
  },

  adapters: [],
});
