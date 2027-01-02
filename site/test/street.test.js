import assert from 'node:assert/strict';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { test } from 'node:test';
import { dotsOf } from '../src/components/dots-of.js';

const street = new URL('../src/street/', import.meta.url);
const css = readFileSync(new URL('street.css', street), 'utf8');
const stills = new URL('../../brand/cast/stills/', import.meta.url);

const luminance = (hex) => {
  const [r, g, b] = [1, 3, 5].map((at) => parseInt(hex.slice(at, at + 2), 16) / 255).map((c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const contrast = (a, b) => {
  const [light, dark] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (light + 0.05) / (dark + 0.05);
};
const token = (name) => css.match(new RegExp(`--${name}: (#[0-9a-f]{6})`))[1];

test('text is readable on every paper', () => {
  for (const paper of ['sky', 'ground', 'paper']) {
    assert.ok(contrast(token('ink'), token(paper)) >= 4.5, `ink on ${paper}`);
  }
  assert.ok(contrast(token('ink-soft'), token('ground')) >= 4.5);
  assert.ok(contrast('#ffffff', token('violet')) >= 4.5, 'white on violet');
});

test('every app has a readable link and selected-button color', () => {
  const apps = [...css.matchAll(/\[data-app='(\w+)'\].*--app-deep: (#[0-9a-f]{6})/g)];
  assert.equal(apps.length, 4);
  for (const [, app, deep] of apps) {
    assert.ok(contrast(deep, token('ground')) >= 4.5, `${app} link on ground`);
    assert.ok(contrast('#ffffff', deep) >= 4.5, `white on ${app}`);
  }
});

test('the shared parts name no app and load nothing from other sites', () => {
  for (const file of readdirSync(street)) {
    const text = readFileSync(new URL(file, street), 'utf8').replaceAll('http://www.w3.org/2000/svg', '');
    assert.doesNotMatch(text, /mote3d|alien|camel|cockatoo|dragon/i, file);
    assert.doesNotMatch(text, /https?:\/\//, file);
  }
});

test('the street pictures are small, and the page has room for them', () => {
  const sets = new URL('../../brand/sets/', import.meta.url);
  for (const [name, most] of [['street-wide', 260], ['street-phone', 160], ['cast-wide', 120], ['cast-phone', 60]]) {
    const file = new URL(`${name}.webp`, sets);
    assert.equal(readFileSync(file).toString('latin1', 8, 12), 'WEBP', name);
    assert.ok(statSync(file).size > 10_000 && statSync(file).size < most * 1024, name);
  }
});

test("each character's dots are inside its body", () => {
  for (const name of ['alien', 'camel', 'cockatoo', 'dragon']) {
    const file = readFileSync(new URL(`../../brand/cast/models/${name}.glb`, import.meta.url));
    const gltf = JSON.parse(file.toString('utf8', 20, 20 + file.readUInt32LE(12)));
    const { min, max } = gltf.accessors[gltf.meshes[0].primitives[0].attributes.POSITION];
    const { nodes, edges, parts } = dotsOf(name);
    assert.ok(nodes.length > 50 && parts > 5, name);
    assert.ok(edges.every(([a, b]) => a < nodes.length && b < nodes.length), name);
    for (const node of nodes) for (const axis of [0, 1, 2]) {
      assert.ok(node[axis] >= min[axis] - 0.02 && node[axis] <= max[axis] + 0.02, `${name}: ${node} axis ${axis} of ${min} to ${max}`);
    }
  }
});

test('each character has a small still', () => {
  for (const name of ['alien', 'camel', 'cockatoo', 'dragon']) {
    const file = new URL(`${name}.webp`, stills);
    assert.equal(readFileSync(file).toString('latin1', 8, 12), 'WEBP', name);
    assert.ok(statSync(file).size > 5_000 && statSync(file).size < 60_000, name);
  }
});
