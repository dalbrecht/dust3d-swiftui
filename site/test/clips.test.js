import assert from 'node:assert/strict';
import { existsSync, readFileSync, statSync } from 'node:fs';
import { test } from 'node:test';
import { clips } from '../clips/clips.mjs';
import { captionAt } from '../src/street/clip.js';

const recorded = new URL('../src/clips/', import.meta.url);
const list = JSON.parse(readFileSync(new URL('clips.json', recorded), 'utf8'));
const size = (file) => statSync(new URL(file, recorded)).size / 1e6;

test('every clip has a script and a recording, and nothing else is listed', () => {
  assert.deepEqual(Object.keys(list).sort(), Object.keys(clips).sort());
  for (const name of Object.keys(clips)) {
    assert.match(readFileSync(new URL(`../clips/scripts/${name}.txt`, import.meta.url), 'utf8'), /^=+ record =+$/m, name);
    for (const kind of ['mp4', 'jpg']) assert.ok(existsSync(new URL(`${name}.${kind}`, recorded)), `${name}.${kind}`);
  }
});

test('recordings are small enough to load on a phone', () => {
  for (const name of Object.keys(clips)) {
    assert.ok(size(`${name}.mp4`) <= (name === 'alien' ? 4 : 1.1), `${name}.mp4 is ${size(`${name}.mp4`)} MB`);
    assert.ok(size(`${name}.jpg`) <= 0.25, `${name}.jpg is ${size(`${name}.jpg`)} MB`);
    assert.ok(list[name].width <= 1600, name);
  }
});

test('every recording is described, and its captions are in order and inside it', () => {
  for (const [name, { about, captions, seconds }] of Object.entries(list)) {
    assert.equal(about, clips[name].about, `${name} was recorded before its description changed`);
    assert.ok(captions.length, name);
    for (const [i, { at }] of captions.entries()) assert.ok(at >= (captions[i - 1]?.at ?? 0) && at < seconds, `${name}, caption ${i + 1}`);
  }
});

test('the caption follows the time', () => {
  const captions = [{ at: 1, text: 'one' }, { at: 3, text: 'two' }];
  assert.deepEqual([0, 1, 2.9, 3, 9].map((time) => captionAt(captions, time)), [undefined, 'one', 'one', 'two', 'two']);
});

test('scripts never turn the wheel faster than Mote3D can follow', () => {
  for (const name of Object.keys(clips)) {
    // In add mode the wheel only changes the next dot, so nothing waits there.
    let adding = false, waiting = 0;
    for (const line of readFileSync(new URL(`../clips/scripts/${name}.txt`, import.meta.url), 'utf8').split('\n')) {
      if (line === 'key a') adding = true;
      if (line === 'key s') adding = false;
      if (line.startsWith('settle')) waiting = 0;
      if (line.startsWith('wheel ') && !adding) waiting += Math.abs(Number(line.split(' ')[1]));
      assert.ok(waiting <= 30, `${name}: add a settle before "${line}"`);
    }
  }
});
