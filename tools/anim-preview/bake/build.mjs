// Re-record the mascots from app/src (read-only) and pack them into ../index.html.
//   node tools/anim-preview/bake/build.mjs            record + pack
//   node tools/anim-preview/bake/build.mjs --pack     pack the last recording only
import { execFile } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), app = path.resolve(here, '../../../app'), out = path.join(here, 'out');
const ids = [...fs.readFileSync(path.join(app, 'src/client/Mascots/init.luau'), 'utf8').matchAll(/^\t(\w+) = require/gm)].map(m => m[1]);
const run = group => new Promise(ok => execFile('lune', ['run', '../tools/anim-preview/bake/bake.luau', ...group], { cwd: app, maxBuffer: 1e8 }, (e, so, se) => { process.stdout.write(so + se); ok(e); }));
if (!process.argv.includes('--pack')) {
  fs.rmSync(out, { recursive: true, force: true });
  const groups = [[], [], [], []]; ids.forEach((id, i) => groups[i % 4].push(id));
  await Promise.all(groups.map(run));
}
const pets = ids.filter(id => fs.existsSync(path.join(out, id + '.json')));
const missing = ids.filter(id => !pets.includes(id));
const packed = pets.map(id => { const j = JSON.parse(fs.readFileSync(path.join(out, id + '.json'))); return { id, name: j.name, rarity: j.rarity, frames: j.frames, z: zlib.gzipSync(JSON.stringify(j), { level: 9 }).toString('base64') }; });
const page = fs.readFileSync(path.join(here, 'page.html'), 'utf8').replace('/*PETS*/[]', () => JSON.stringify(packed));
fs.writeFileSync(path.join(here, '../index.html'), page);
console.log(`packed ${pets.length}/${ids.length} mascots, ${(page.length / 1048576).toFixed(1)} MB`, missing.length ? 'MISSING ' + missing : '');
