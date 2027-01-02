// Makes a clip's starting document by taking dots and settings away from a finished character.
import { readFile, writeFile } from 'node:fs/promises';

export async function start(from, to, { keep = {}, hide = [], set = {} }) {
  const source = (await readFile(from)).toString('latin1');
  const headerLength = Number(source.match(/DUST3D 1\.0 xml (\d{10})/)[1]);
  const size = Number(source.match(/<model [^>]*size="(\d+)"/)[1]);
  let xml = source.slice(headerLength, headerLength + size);
  const attribute = (tag, name) => tag.match(new RegExp(` ${name}="([^"]*)"`))?.[1];
  const withAttribute = (tag, name, value) => tag.replace(new RegExp(` ${name}="[^"]*"`), ` ${name}="${value}"`);

  const named = new Map();
  for (const [part] of xml.matchAll(/<part [^>]*>/g)) named.set(attribute(part, 'name'), attribute(part, 'id'));
  const idOf = (name) => named.get(name) ?? fail(`${from} has no part called ${name}. It has: ${[...named.keys()].join(', ')}`);

  // keep: { part: [dot numbers] }, counted from 0 along the chain.
  const gone = new Set();
  for (const [name, dots] of Object.entries(keep)) {
    const id = idOf(name);
    [...xml.matchAll(/<node [^>]*>/g)].map(([tag]) => tag).filter((tag) => attribute(tag, 'partId') === id)
      .forEach((tag, number) => { if (!dots.includes(number)) gone.add(attribute(tag, 'id')); });
  }
  xml = xml.replace(/[ \t]*<node [^>]*>\n/g, (tag) => (gone.has(attribute(tag, 'id')) ? '' : tag));
  xml = xml.replace(/[ \t]*<edge [^>]*>\n/g, (tag) => (gone.has(attribute(tag, 'from')) || gone.has(attribute(tag, 'to')) ? '' : tag));
  // hide: parts whose dots stay off the canvas. set: { part: { attribute: value } }.
  const changes = new Map(hide.map((name) => [idOf(name), { visible: 'false' }]));
  for (const [name, values] of Object.entries(set)) changes.set(idOf(name), { ...changes.get(idOf(name)), ...values });
  xml = xml.replace(/<part [^>]*>/g, (tag) =>
    Object.entries(changes.get(attribute(tag, 'id')) ?? {}).reduce((t, [name, value]) => withAttribute(t, name, value), tag));

  const rest = source.slice(headerLength + size);
  if (rest.length) fail(`${from} holds images or meshes, which this script can't copy yet`);
  // The first line holds the header's length, and the header holds the model's size.
  let header = source.slice(0, headerLength).replace(/( size=")\d+(")/, `$1${xml.length}$2`);
  header = header.replace(/(DUST3D 1\.0 xml )\d{10}/, `$1${String(header.length).padStart(10, '0')}`);
  await writeFile(to, Buffer.from(header + xml, 'latin1'));
}

function fail(message) {
  throw new Error(message);
}
