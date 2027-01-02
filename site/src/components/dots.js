/**
 * The toy's dots and the flat drawing of their body. X is right, Y is up and Z is toward the viewer.
 * A view is an angle: 0 looks from the front and 90 from the side.
 */
export const LIMITS = { x: 1, y: 0.92, z: 1, r: [0.07, 0.45] };
/** Half the height of the page, in the dots' units. */
export const HALF = 1.16;

export const SHAPES = {
  alien: {
    label: 'Alien',
    dots: [
      { name: 'tummy', at: [0, -0.38, 0], r: 0.42 },
      { name: 'chest', at: [0, 0.06, 0], r: 0.31 },
      { name: 'left eye', at: [-0.34, 0.66, 0.02], r: 0.19 },
      { name: 'right eye', at: [0.34, 0.66, 0.02], r: 0.19 },
      { name: 'left hand', at: [-0.72, -0.14, 0.12], r: 0.11 },
      { name: 'right hand', at: [0.72, -0.14, 0.12], r: 0.11 },
      { name: 'tail', at: [0, -0.58, -0.66], r: 0.1 },
    ],
    edges: [[0, 1], [1, 2], [1, 3], [1, 4], [1, 5], [0, 6]],
    eyes: [{ dot: 2, toward: [0, 1, 0.75], size: 0.8 }, { dot: 3, toward: [0, 1, 0.75], size: 0.8 }],
  },
  camel: {
    label: 'Camel',
    dots: [
      { name: 'back hump', at: [-0.42, 0.02, 0], r: 0.33 },
      { name: 'front hump', at: [0.14, 0.02, 0], r: 0.33 },
      { name: 'neck', at: [0.56, 0.16, 0], r: 0.14 },
      { name: 'head', at: [0.74, 0.6, 0], r: 0.2 },
      { name: 'back foot', at: [-0.5, -0.76, 0], r: 0.13 },
      { name: 'front foot', at: [0.24, -0.76, 0], r: 0.13 },
      { name: 'tail', at: [-0.94, -0.14, 0], r: 0.08 },
    ],
    edges: [[0, 1], [1, 2], [2, 3], [0, 4], [1, 5], [0, 6]],
    eyes: [{ dot: 3, toward: [0.1, 0.9, 1], size: 0.52 }, { dot: 3, toward: [0.1, 0.9, -1], size: 0.52 }],
  },
  dots: {
    label: 'Just dots',
    dots: [-0.9, -0.6, -0.3, 0, 0.3, 0.6, 0.9].map((x, i) => ({ name: `dot ${i + 1}`, at: [x, 0, 0], r: 0.13 })),
    edges: [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6]],
    eyes: [],
  },
};

const clamp = (value, low, high) => Math.min(high, Math.max(low, value));

/** A copy of a starting shape that can be changed. */
export const copyOf = (shape) => SHAPES[shape].dots.map(({ name, at, r }) => ({ name, at: [...at], r }));

/** Where a dot is on the page: right, up, and toward the viewer. */
export function project([x, y, z], view) {
  const [cos, sin] = [Math.cos((view * Math.PI) / 180), Math.sin((view * Math.PI) / 180)];
  return [x * cos - z * sin, y, x * sin + z * cos];
}

/** Moves a dot across the page, and keeps it on the page. */
export function moveDot(dot, right, up, view) {
  const [cos, sin] = [Math.cos((view * Math.PI) / 180), Math.sin((view * Math.PI) / 180)];
  const [x, y, z] = dot.at;
  dot.at = [clamp(x + right * cos, -LIMITS.x, LIMITS.x), clamp(y + up, -LIMITS.y, LIMITS.y), clamp(z - right * sin, -LIMITS.z, LIMITS.z)];
}

export function resizeDot(dot, r) {
  dot.r = clamp(r, ...LIMITS.r);
}

/** The dots that share an edge with this one. */
export const joinedTo = (edges, dot) => edges.filter((edge) => edge.includes(dot)).map(([a, b]) => (a === dot ? b : a));

/** The sides of the body between two circles [x, y, r], as an SVG path. Empty when one circle hides the other. */
export function hullPath([ax, ay, ar], [bx, by, br]) {
  const distance = Math.hypot(bx - ax, by - ay);
  if (distance <= Math.abs(ar - br) + 1e-6) return '';
  const along = Math.atan2(by - ay, bx - ax);
  const spread = Math.acos((ar - br) / distance);
  const spot = (x, y, r, angle) => `${(x + Math.cos(angle) * r).toFixed(3)} ${(y + Math.sin(angle) * r).toFixed(3)}`;
  return `M${spot(ax, ay, ar, along + spread)}L${spot(bx, by, br, along + spread)}L${spot(bx, by, br, along - spread)}L${spot(ax, ay, ar, along - spread)}z`;
}

/** Each eye's center, size and the direction it looks in. */
export function eyesOf(shape, dots) {
  return SHAPES[shape].eyes.map(({ dot, toward, size }) => {
    const length = Math.hypot(...toward);
    const out = toward.map((value) => value / length);
    // Eyes sit high on their dot and look level.
    const level = Math.hypot(toward[0], 0.1, toward[2]);
    const direction = [toward[0] / level, 0.1 / level, toward[2] / level];
    const { at, r } = dots[dot];
    return { at: at.map((value, i) => value + out[i] * r * 0.8), r: r * size, direction };
  });
}

/** The body as SVG shapes, for browsers without WebGL and until it has loaded. Y points down in SVG. */
export function flatBody(shape, dots, view) {
  const circles = dots.map(({ at, r }) => {
    const [x, y] = project(at, view);
    return [x, -y, r];
  });
  const circle = ([x, y, r], fill) => `<circle cx="${x.toFixed(3)}" cy="${y.toFixed(3)}" r="${r.toFixed(3)}" fill="${fill}"/>`;
  const body = SHAPES[shape].edges.map(([a, b]) => `<path d="${hullPath(circles[a], circles[b])}"/>`).join('') + circles.map((c) => circle(c, 'inherit')).join('');
  const eyes = eyesOf(shape, dots).map(({ at, r, direction }) => {
    const [x, y] = project(at, view);
    const [right, up, near] = project(direction, view);
    if (near < -0.2) return '';
    return circle([x, -y, r], '#fff') + (near > 0.1 ? circle([x + right * r * 0.5, -y - up * r * 0.5, r * 0.56], '#15121f') : '');
  });
  return `<g fill="#b4ea3c">${body}</g>${eyes.join('')}`;
}
