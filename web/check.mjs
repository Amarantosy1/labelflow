// Exercise the actual JS export. Compare complete decoded reports with Native.
import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';

const engine = readFileSync('_build/js/release/build/web/web.js');
const { place } = await import('data:text/javascript;base64,' + engine.toString('base64'));
const binary = '_build/native/release/build/cmd/labelflow/labelflow.exe';
for (const name of ['harbor', 'scatter', 'board', 'japan']) {
  const path = 'examples/' + name + '.json';
  const input = readFileSync(path, 'utf8');
  for (const mode of ['right', 'greedy', 'repair', 'dense', 'joint']) {
    const native = JSON.parse(execFileSync(binary, [path, '--strategy', mode]));
    assert.deepEqual(JSON.parse(place(input, mode, '')), native);
  }
}
const point = { id: 'a', text: '码头', x: 98, y: 30, w: 30, h: 14, priority: 2 };
const scene = x => JSON.stringify({ width: 120, height: 80, points: [{ ...point, x }], obstacles: [] });
const old = place(scene(98), 'repair', '');
assert.equal(JSON.parse(place(scene(62), 'repair', '')).placed[0].anchor, 'E');
assert.equal(JSON.parse(place(scene(62), 'repair', old)).placed[0].anchor, 'W');
assert.match(JSON.parse(place('{', 'right', '')).error, /invalid JSON/);
assert.match(JSON.parse(place(scene(62), 'bad', '')).error, /strategy/);
assert.match(JSON.parse(place(scene(62), 'repair', '{}')).error, /previous/);
console.log('JS export matches 20 native reports, preserves history and rejects invalid input');
