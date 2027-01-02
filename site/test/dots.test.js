import assert from 'node:assert/strict';
import { test } from 'node:test';
import { copyOf, flatBody, hullPath, joinedTo, LIMITS, moveDot, project, resizeDot, SHAPES } from '../src/components/dots.js';

test('every shape has seven joined dots on the page', () => {
  for (const [name, { dots, edges, eyes }] of Object.entries(SHAPES)) {
    assert.equal(dots.length, 7, name);
    assert.ok(eyes.length <= 2, name);
    const reached = new Set([0]);
    for (let i = 0; i < 7; i++) for (const [a, b] of edges) if (reached.has(a) || reached.has(b)) reached.add(a).add(b);
    assert.equal(reached.size, 7, `${name} is in one piece`);
    for (const { at, r } of dots) {
      assert.ok(Math.abs(at[0]) <= LIMITS.x && Math.abs(at[1]) <= LIMITS.y && Math.abs(at[2]) <= LIMITS.z, name);
      assert.ok(r >= LIMITS.r[0] && r <= LIMITS.r[1], name);
    }
  }
});

test('a dot moves with the pointer in both views, and stays on the page', () => {
  for (const view of [0, 90]) {
    const [dot] = copyOf('alien');
    const before = project(dot.at, view);
    moveDot(dot, 0.3, 0.2, view);
    const after = project(dot.at, view);
    assert.ok(Math.abs(after[0] - before[0] - 0.3) < 1e-9 && Math.abs(after[1] - before[1] - 0.2) < 1e-9, `view ${view}`);
    assert.ok(Math.abs(after[2] - before[2]) < 1e-9, 'depth does not change');
    moveDot(dot, 99, -99, view);
    assert.ok(Math.abs(project(dot.at, view)[0]) <= 1 && dot.at[1] === -LIMITS.y);
  }
});

test('changing a copy leaves the shape alone', () => {
  const [dot] = copyOf('camel');
  moveDot(dot, 0.5, 0.5, 0);
  resizeDot(dot, 9);
  assert.equal(dot.r, LIMITS.r[1]);
  assert.notDeepEqual(SHAPES.camel.dots[0].at, dot.at);
});

test('the body stays whole when dots share a place or one hides another', () => {
  assert.equal(hullPath([0, 0, 0.2], [0, 0, 0.2]), '');
  assert.equal(hullPath([0, 0, 0.4], [0.1, 0, 0.1]), '');
  assert.match(hullPath([0, 0, 0.2], [1, 0, 0.1]), /^M.*z$/);
  const dots = copyOf('alien');
  for (const dot of dots) dot.at = [0, 0, 0];
  assert.doesNotMatch(flatBody('alien', dots, 0), /NaN/);
});

test('joined dots are found from either end', () => {
  assert.deepEqual(joinedTo(SHAPES.alien.edges, 1), [0, 2, 3, 4, 5]);
  assert.deepEqual(joinedTo(SHAPES.alien.edges, 6), [0]);
});
