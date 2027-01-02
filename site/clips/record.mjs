// Records the site's clips from a running Mote3D. See README.md.
// node clips/record.mjs [--app path/to/Mote3D.app] [--keep] [name...]
import { execFileSync, spawn, spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join, resolve } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { parseArgs } from 'node:util';
import { clips } from './clips.mjs';
import { start } from './tool/documents.mjs';

const here = import.meta.dirname, repo = resolve(here, '../..'), out = resolve(here, '../src/clips');
const { values, positionals } = parseArgs({
  allowPositionals: true,
  options: { app: { type: 'string' }, keep: { type: 'boolean' } },
});
const app = resolve(values.app ?? process.env.MOTE3D_APP ?? fail('Say which Mote3D to record: --app path/to/Mote3D.app'));
const binary = join(app, 'Contents/MacOS/Mote3D');
if (!existsSync(binary)) fail(`There is no Mote3D at ${app}`);
const names = positionals.length ? positionals : Object.keys(clips);
for (const name of names) if (!clips[name]) fail(`There is no clip called ${name}. There are: ${Object.keys(clips).join(', ')}`);
if (spawnSync('pgrep', ['-x', 'Mote3D']).status === 0) fail('Mote3D is open. Save your work and quit it first.');

const work = mkdtempSync(join(tmpdir(), 'mote3d-clips-'));
mkdirSync(out, { recursive: true });
console.log('Building the tool');
const compile = (command, ...args) => execFileSync('xcrun', [command, ...args], { stdio: ['ignore', 'ignore', 'inherit'] });
compile('clang', '-fobjc-arc', '-O2', '-Wall', '-Wno-deprecated-declarations', '-dynamiclib', join(here, 'tool/driver.m'),
  '-framework', 'AppKit', '-framework', 'QuartzCore', '-o', join(work, 'driver.dylib'));
for (const tool of ['record', 'encode']) compile('swiftc', '-O', '-suppress-warnings', join(here, `tool/${tool}.swift`), '-o', join(work, tool));

const listFile = join(out, 'clips.json');
const list = existsSync(listFile) ? JSON.parse(readFileSync(listFile, 'utf8')) : {};
let failed = 0;
for (const name of names) {
  try {
    list[name] = await record(name);
    writeFileSync(listFile, JSON.stringify(Object.fromEntries(Object.keys(clips).filter((n) => list[n]).map((n) => [n, list[n]])), null, 2) + '\n');
  } catch (error) {
    failed++;
    console.error(`${name}: ${error.message}`);
  }
}
if (values.keep) console.log(`Working files: ${work}`);
else rmSync(work, { recursive: true });
process.exitCode = failed ? 1 : 0;

async function record(name) {
  const clip = clips[name], title = `${name}-clip.ds3`, document = join(work, title);
  const [before, after] = readFileSync(join(here, `scripts/${name}.txt`), 'utf8').split(/^=+ record =+$/m);
  if (!after) fail(`scripts/${name}.txt needs a "=== record ===" line`);
  await start(join(repo, `brand/cast/models/${clip.document}.ds3`), document, clip.start ?? {});

  const script = join(work, `${name}.txt`), log = `${script}.log`, raw = join(work, `${name}-raw.mp4`);
  writeFileSync(script, '');
  // open -g keeps Mote3D behind whatever is in front.
  execFileSync('open', ['-g', '-n', '-a', app, '--env', `DYLD_INSERT_LIBRARIES=${work}/driver.dylib`, '--env', `MOTE3D_CLIP=${script}`,
    document, '--args', '-NSRequiresAquaSystemAppearance', 'YES', '-ApplePersistenceIgnoreState', 'YES']);
  let pid;
  try {
    await until(() => (pid = Number(spawnSync('pgrep', ['-f', binary]).stdout.toString().split('\n')[0])), 10, 'Mote3D did not open');
    await sleep(2500);
    await play(`window ${title}\n${before}`);
    const recorder = spawn(join(work, 'record'), [raw, '180', title]);
    let said = '';
    recorder.stdout.on('data', (data) => (said += data));
    await until(() => said.includes('started') || recorder.exitCode, 15, 'the recording did not start');
    if (!said.includes('started')) fail(said.trim());
    const began = Number(said.match(/started ([\d.]+)/)[1]);
    const lines = await play(after);
    const closed = new Promise((done) => recorder.on('close', done));
    writeFileSync(`${raw}.stop`, '');
    await closed;
    // Waiting and wheel turns play faster than the rest, so a slow preview doesn't make a slow clip.
    const pace = [];
    let last = 0;
    lines.forEach(({ text, time }, i) => {
      const to = (lines[i + 1]?.time ?? time) - began;
      const speed = clip.speed * (text.startsWith('settle') ? clip.skip : text.startsWith('wheel') ? 2 : 1);
      if (to - last < 0.02) return;
      if (pace.at(-1)?.[2] === speed) pace.at(-1)[1] = to;
      else pace.push([last, to, speed]);
      last = to;
    });
    const shown = (time) => pace.reduce((sum, [from, to, speed]) => sum + Math.max(0, Math.min(time, to) - from) / speed, 0);
    const made = ['mp4', 'jpg'].map((kind) => join(work, `${name}.${kind}`));
    const result = spawnSync(join(work, 'encode'), [raw, ...made, clip.crop ?? [0, 52, 1300, 768], pace.map((part) => part.join(',')).join(';'),
      clip.width, clip.kbps, clip.poster].map(String), { encoding: 'utf8' });
    if (result.status !== 0) fail(`${result.stdout}${result.stderr}`.trim());
    const video = JSON.parse(result.stdout);
    made.forEach((file) => copyFileSync(file, join(out, basename(file))));
    const captions = lines.filter((line) => line.text.startsWith('say '))
      .map((line) => ({ at: Math.round(shown(line.time - began) * 10) / 10, text: line.text.slice(4) }));
    const size = statSync(join(out, `${name}.mp4`)).size;
    console.log(`${name}: ${video.seconds} s, ${(size / 1e6).toFixed(2)} MB`);
    return { ...video, about: clip.about, captions };
  } finally {
    if (pid) process.kill(pid);
    await until(() => spawnSync('pgrep', ['-x', 'Mote3D']).status !== 0, 10, 'Mote3D did not quit');
  }

  async function play(text) {
    rmSync(log, { force: true });
    writeFileSync(script, text);
    let lines = [];
    await until(() => {
      if (pid && spawnSync('kill', ['-0', String(pid)]).status !== 0) fail('Mote3D quit while the script was playing');
      lines = existsSync(log) ? readFileSync(log, 'utf8').trim().split('\n').map((l) => ({ time: Number(l.split(' ')[0]), text: l.slice(l.indexOf(' ') + 1) })) : [];
      return lines.at(-1)?.text === 'done';
    }, 180, 'the script did not finish');
    // A control that moved or was renamed shows up here, instead of as a clip where nothing happens.
    const wrong = lines.filter((line) => line.text.startsWith('!'));
    if (wrong.length) fail(`the script needs a change:\n  ${wrong.map((line) => line.text.slice(2)).join('\n  ')}`);
    return lines;
  }
}

async function until(ready, seconds, message) {
  for (let i = 0; i < seconds * 10; i++) {
    if (ready()) return;
    await sleep(100);
  }
  fail(message);
}
function fail(message) {
  throw new Error(message);
}
