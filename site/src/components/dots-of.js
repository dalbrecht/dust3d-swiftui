import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const PAINT = ['#ff6a00', '#1c7fe2', '#ee1f8a', '#1f9a48', '#ffcf33', '#7b57f0', '#f4451e', '#c9e250'];

// The built page runs from another folder, so the models are found from the folder that the command was started in.
const models = ['../brand/cast/models', 'brand/cast/models'].map((path) => join(process.cwd(), path)).find(existsSync);

/** The lowest and highest Y of a character's exported body. */
function bodyHeight(name) {
  const file = readFileSync(join(models, `${name}.glb`));
  const { accessors, meshes } = JSON.parse(file.toString('utf8', 20, 20 + file.readUInt32LE(12)));
  const { min, max } = accessors[meshes[0].primitives[0].attributes.POSITION];
  return [min[1], max[1]];
}

const attributes = (tag) => Object.fromEntries([...tag.matchAll(/(\w+)="([^"]*)"/g)].map(([, name, value]) => [name, value]));

/**
 * The dots and lines in a character's .ds3 file, in the model's own directions, with a color for each part.
 * A mirrored part appears twice; the copy Mote3D makes is pale.
 */
export function dotsOf(name) {
  const file = readFileSync(join(models, `${name}.ds3`)).toString('latin1');
  const canvas = file.slice(file.indexOf('<canvas'), file.indexOf('</canvas>'));
  const tags = (kind) => [...canvas.matchAll(new RegExp(`<${kind} [^>]*>`, 'g'))].map(([tag]) => attributes(tag));
  const { originX, originY, originZ } = attributes(canvas.slice(0, canvas.indexOf('>')));
  const parts = tags('part').filter(({ target }) => target === 'Model' || target === 'StitchingLine');
  // A wing is a skin stretched between lines, and its copy is saved as lines too. Together they are one part.
  const isSavedCopy = (part) => part.name.endsWith('~mirror');
  const partCount = new Set(parts.map(({ id, name: part, target }) => (target === 'Model' ? id : part.replace(/_\d+(~mirror)?$/, '')))).size;
  const round = (value) => Math.round(value * 1000) / 1000;

  const nodes = [];
  const edges = [];
  for (const isCopy of [false, true]) {
    const numbers = new Map();
    for (const { id, partId, x, y, z, radius } of tags('node')) {
      const part = parts.findIndex((candidate) => candidate.id === partId);
      if (part < 0 || (isCopy && parts[part].xMirrored !== 'true')) continue;
      const side = (x - originX) * (isCopy ? -1 : 1);
      numbers.set(id, nodes.length);
      nodes.push([round(side), round(originY - y), round(originZ - z), round(Number(radius)), isCopy || isSavedCopy(parts[part]) ? '#fff6e0' : PAINT[part % PAINT.length]]);
    }
    for (const { from, to } of tags('edge')) {
      if (numbers.has(from) && numbers.has(to)) edges.push([numbers.get(from), numbers.get(to)]);
    }
  }
  // Mote3D exports a body a little lower than its dots, so the dots are moved to the body's middle.
  const [low, high] = bodyHeight(name);
  const lowest = Math.min(...nodes.map(([, y, , r]) => y - r));
  const highest = Math.max(...nodes.map(([, y, , r]) => y + r));
  const shift = (low + high - lowest - highest) / 2;
  for (const node of nodes) node[1] = round(node[1] + shift);
  return { nodes, edges, parts: partCount };
}
