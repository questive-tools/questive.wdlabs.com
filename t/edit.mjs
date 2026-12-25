// Compiles every published game as edit.js does, from its download and with
// the published compiler, and checks that it gives the published game.
//
//   node t/edit.mjs
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';
import { compile } from '../docs/qvc/qvc.js';
import { readZip } from '../docs/js/zip.js';

const docs = join(import.meta.dirname, '..', 'docs');
const read = path => new Uint8Array(readFileSync(join(docs, path)));
const manifest = JSON.parse(readFileSync(join(docs, 'import.json')));
const module = await WebAssembly.compile(read('qvc/qvc.wasm'));

for (const { url, download, agi } of [...manifest.tutorial, ...manifest.examples]) {
  for (const game of agi.games) {
    test(url + game.source, async () => {
      const files = readZip(read(download).buffer);
      const dir = `${download.match(/([^/]+)\.zip$/)[1]}/docs${url}`;
      const { files: compiled, diagnostics } = await compile(module, dir + game.source, files);
      assert(compiled, diagnostics);
      assert.deepEqual(Object.keys(compiled).sort(), readdirSync(join(docs, game.url)).sort());
      for (const [name, data] of Object.entries(compiled)) assert.deepEqual(data, read(game.url + name), name);
    });
  }
}
