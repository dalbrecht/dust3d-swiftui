import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';

const releases = new URL('../src/content/releases/', import.meta.url);
const notes = (name) => readFileSync(new URL(`${name}/index.md`, releases), 'utf8');

test('every version in the app’s changelog has notes on the site', () => {
  const log = readFileSync(new URL('../../CHANGELOG.md', import.meta.url), 'utf8');
  const versions = [...log.matchAll(/^## \[?v?(\d+(?:\.\d+)+)/gm)].map(([, version]) => version);
  const titles = readdirSync(releases).map((name) => notes(name).match(/^title: (.*)$/m)[1]);
  for (const version of versions) assert.ok(titles.some((title) => title.endsWith(` ${version}`)), `add notes titled "Version ${version}" to src/content/releases/`);
});

test('a version has a date, and notes without one say they are still to come', () => {
  for (const name of readdirSync(releases)) {
    const text = notes(name);
    assert.ok(/^date: \d{4}-\d\d-\d\d$/m.test(text) || /^title: Coming /m.test(text), name);
  }
});
