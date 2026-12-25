// Compiles every published game as edit.js does, from its download and with
// the published compiler, and checks that it gives the published game.
//
//   node t/edit.mjs
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { makeZip, readZip } from '../docs/js/zip.js';

const docs = join(import.meta.dirname, '..', 'docs');
const read = path => new Uint8Array(readFileSync(join(docs, path)));
const manifest = JSON.parse(readFileSync(join(docs, 'import.json')));
const module = await WebAssembly.compile(read(`${manifest.qvc.url}qvc.wasm`));
const { compile } = await import(`../docs${manifest.qvc.url}qvc.js`);

for (const { url, download, agi } of [...manifest.tutorial, ...manifest.examples]) {
  for (const game of agi.games) {
    test(url + game.source, async () => {
      const { files, comment } = readZip(read(download).buffer);
      assert.equal(comment, manifest.commit);
      const dir = `${download.match(/([^/]+)\.zip$/)[1]}/docs${url}`;
      const { files: compiled, diagnostics } = await compile(module, dir + game.source, files);
      assert(compiled, diagnostics);
      assert.deepEqual(Object.keys(compiled).sort(), readdirSync(join(docs, game.url)).sort());
      for (const [name, data] of Object.entries(compiled)) assert.deepEqual(data, read(game.url + name), name);
    });
  }
}

test('zips of edited projects', async () => {
  const files = { 'a/é.qv': new TextEncoder().encode('room'), 'a/empty': new Uint8Array(), 'b.agp': Uint8Array.from({ length: 300 }, (_, i) => i) };
  const buffer = await makeZip(files).arrayBuffer();
  assert.deepEqual(readZip(buffer).files, files);
  const dir = mkdtempSync(join(tmpdir(), 'questive-'));
  try {
    writeFileSync(join(dir, 'a.zip'), new Uint8Array(buffer));
    // checks the sums too
    execFileSync('unzip', ['-tq', join(dir, 'a.zip')]);
  } finally {
    rmSync(dir, { recursive: true });
  }
});
