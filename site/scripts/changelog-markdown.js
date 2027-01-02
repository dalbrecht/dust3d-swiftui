import { readdirSync, readFileSync } from 'node:fs';

/** The Markdown copy of /changelog/: every version's notes, newest first, and one still being made before them. */
export function changelogMarkdown(releases) {
  const notes = readdirSync(releases).map((name) => {
    const [, fields, body] = readFileSync(new URL(`${name}/index.md`, releases), 'utf8').match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/);
    const field = (key) => fields.match(new RegExp(`^${key}: (.*)$`, 'm'))?.[1];
    return { title: field('title'), summary: field('summary'), date: field('date'), body: body.trim() };
  });
  notes.sort((a, b) => ((a.date ?? '9') < (b.date ?? '9') ? 1 : -1));
  return [
    '---\ntitle: What’s new in Mote3D\ndescription: What changed in each version of Mote3D, a 3D modeling app for your Mac.\n---',
    '# What’s new in Mote3D',
    ...notes.map(({ title, date, summary, body }) => [`## ${title}`, date, summary, body].filter(Boolean).join('\n\n')),
  ].join('\n\n') + '\n';
}
