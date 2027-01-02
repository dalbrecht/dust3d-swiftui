/** Draws the toy's body: round cones between dots, melted together, in one WebGL shader. */
const MOST_EDGES = 6;
const MOST_EYES = 2;

const vertex = `#version 300 es
void main() { gl_Position = vec4(vec2((gl_VertexID << 1) & 2, gl_VertexID & 2) * 2.0 - 1.0, 0.0, 1.0); }`;

const fragment = `#version 300 es
precision highp float;
uniform vec2 size;
uniform float halfHeight;
uniform vec2 turn;
uniform vec4 from[${MOST_EDGES}];
uniform vec4 to[${MOST_EDGES}];
uniform int edges;
uniform vec4 eye[${MOST_EYES}];
uniform vec3 gaze[${MOST_EYES}];
uniform int eyes;
out vec4 color;

float cone(vec3 p, vec4 a, vec4 b) {
  float ends = min(length(p - a.xyz) - a.w, length(p - b.xyz) - b.w);
  vec3 ba = b.xyz - a.xyz;
  float l2 = dot(ba, ba), rr = a.w - b.w, a2 = l2 - rr * rr;
  // One dot inside the other, or both in one place.
  if (a2 < 1e-5) return ends;
  float il2 = 1.0 / l2;
  vec3 pa = p - a.xyz;
  float y = dot(pa, ba), z = y - l2;
  vec3 v = pa * l2 - ba * y;
  float x2 = dot(v, v), y2 = y * y * l2, z2 = z * z * l2, k = sign(rr) * rr * rr * x2;
  if (sign(z) * a2 * z2 > k) return sqrt(x2 + z2) * il2 - b.w;
  if (sign(y) * a2 * y2 < k) return sqrt(x2 + y2) * il2 - a.w;
  return (sqrt(x2 * a2 * il2) + y * rr) * il2 - a.w;
}

float melt(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * k * 0.25;
}

float bodyAt(vec3 p) {
  float d = cone(p, from[0], to[0]);
  for (int i = 1; i < edges; i++) d = melt(d, cone(p, from[i], to[i]), 0.13);
  return d;
}

float eyesAt(vec3 p, out int which) {
  float d = 1e3;
  for (int i = 0; i < eyes; i++) {
    float e = length(p - eye[i].xyz) - eye[i].w;
    if (e < d) { d = e; which = i; }
  }
  return d;
}

float sceneAt(vec3 p) { int which; return min(bodyAt(p), eyesAt(p, which)); }

void main() {
  float pixel = 2.0 * halfHeight / size.y;
  vec2 spot = (gl_FragCoord.xy - size * 0.5) * pixel;
  vec3 right = vec3(turn.x, 0.0, -turn.y), toward = vec3(turn.y, 0.0, turn.x);
  vec3 ray = -toward, p = right * spot.x + vec3(0.0, spot.y, 0.0) + toward * 2.2;
  float d = 0.0, gone = 0.0, nearest = 1e3;
  vec3 closest = p;
  for (int i = 0; i < 96; i++) {
    d = sceneAt(p);
    if (d < nearest) { nearest = d; closest = p; }
    if (d < 0.00015 || gone > 4.4) break;
    gone += d * 0.94;
    p += ray * d * 0.94;
  }
  // A ray that just misses still colors part of its pixel, which smooths the edge.
  float cover = clamp(1.0 - nearest / (pixel * 1.5), 0.0, 1.0);
  if (cover <= 0.0) { color = vec4(0.0); return; }
  p = closest;
  vec2 e = vec2(0.005, -0.005);
  vec3 n = normalize(e.xyy * sceneAt(p + e.xyy) + e.yyx * sceneAt(p + e.yyx) + e.yxy * sceneAt(p + e.yxy) + e.xxx * sceneAt(p + e.xxx));

  int which = 0;
  float eyeDistance = eyesAt(p, which);
  vec3 paint = vec3(0.455, 0.823, 0.045);
  float gloss = 0.5;
  if (eyeDistance < bodyAt(p)) {
    paint = vec3(0.96);
    gloss = 0.9;
    float facing = dot(n, gaze[which]);
    float soft = pixel / eye[which].w * 1.4;
    paint = mix(paint, vec3(0.012, 0.01, 0.022), smoothstep(0.8 - soft, 0.8 + soft, facing));
  }
  // The light stays at the upper left of the page while the body turns.
  vec3 sun = normalize(right * -0.5 + vec3(0.0, 0.85, 0.0) + toward * 0.62);
  float shade = 1.0;
  for (int i = 1; i <= 4; i++) { float s = float(i) * 0.07; shade -= (s - sceneAt(p + n * s)) * 0.9 / float(i); }
  shade = clamp(shade, 0.35, 1.0);
  float light = max(dot(n, sun), 0.0);
  vec3 lit = paint * (light * 0.82 + mix(0.24, 0.5, n.y * 0.5 + 0.5) * shade);
  float shine = pow(max(dot(n, normalize(sun + toward)), 0.0), 60.0) * gloss * 0.6;
  float rim = pow(1.0 - max(dot(n, toward), 0.0), 4.0) * 0.1;
  color = vec4(pow(clamp(lit + shine + rim, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0) * cover;
}`;

/** Returns a function that draws dots, or null when the browser cannot. */
export function createBody(canvas) {
  const gl = canvas.getContext('webgl2', { alpha: true, antialias: false, powerPreference: 'low-power' });
  if (!gl) return null;
  const program = gl.createProgram();
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    console.warn('The body stays flat:', gl.getProgramInfoLog(program));
    return null;
  }
  gl.useProgram(program);
  const at = (name) => gl.getUniformLocation(program, name);
  const spots = Object.fromEntries(['size', 'halfHeight', 'turn', 'from', 'to', 'edges', 'eye', 'gaze', 'eyes'].map((name) => [name, at(name)]));
  const pack = (items, width, most) => {
    const values = new Float32Array(most * width);
    items.slice(0, most).forEach((item, i) => values.set(item, i * width));
    return values;
  };

  return ({ dots, edges, eyes, view, halfHeight }) => {
    const ratio = Math.min(devicePixelRatio, 2, Math.sqrt(1_400_000 / Math.max(1, canvas.clientWidth * canvas.clientHeight)));
    const [width, height] = [canvas.clientWidth, canvas.clientHeight].map((value) => Math.max(1, Math.round(value * ratio)));
    if (canvas.width !== width || canvas.height !== height) Object.assign(canvas, { width, height });
    gl.viewport(0, 0, width, height);
    gl.uniform2f(spots.size, width, height);
    gl.uniform1f(spots.halfHeight, halfHeight);
    gl.uniform2f(spots.turn, Math.cos((view * Math.PI) / 180), Math.sin((view * Math.PI) / 180));
    gl.uniform4fv(spots.from, pack(edges.map(([a]) => [...dots[a].at, dots[a].r]), 4, MOST_EDGES));
    gl.uniform4fv(spots.to, pack(edges.map(([, b]) => [...dots[b].at, dots[b].r]), 4, MOST_EDGES));
    gl.uniform1i(spots.edges, edges.length);
    gl.uniform4fv(spots.eye, pack(eyes.map((eye) => [...eye.at, eye.r]), 4, MOST_EYES));
    gl.uniform3fv(spots.gaze, pack(eyes.map((eye) => eye.direction), 3, MOST_EYES));
    gl.uniform1i(spots.eyes, eyes.length);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  };
}
