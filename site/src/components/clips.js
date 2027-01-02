import list from '../clips/clips.json';

// Recorded by clips/record.mjs, which writes every file in src/clips.
const videos = import.meta.glob('../clips/*.mp4', { query: '?url', import: 'default', eager: true });
const posters = import.meta.glob('../clips/*.jpg', { query: '?url', import: 'default', eager: true });

/** What <Clip> needs to show a recording. */
export function clipOf(name) {
  const clip = list[name], video = videos[`../clips/${name}.mp4`], poster = posters[`../clips/${name}.jpg`];
  if (!clip || !video || !poster) throw new Error(`There is no recording called ${name}. Record it with: pnpm clips ${name}`);
  return { ...clip, video, poster };
}
