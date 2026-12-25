// A worker which compiles for edit.js, so that the page is never held up.
//
//   { qvc }                 -> { ready: true }
//   { qvc, main, project }  -> { files, diagnostics }
//   either                  -> { error, loading }
//
// qvc is the directory of the compiler, and loading is whether that is what
// went wrong.  edit.js sends one at a time, and ends the worker to cancel it.
let compiler = null;

async function load(qvc) {
  const [{ compile }, wasm] = await Promise.all([import(`${qvc}qvc.js`), fetch(`${qvc}qvc.wasm`)]);
  if (!wasm.ok) throw new Error(`${wasm.url}: ${wasm.status}`);
  return { compile, module: await WebAssembly.compile(await wasm.arrayBuffer()) };
}

addEventListener('message', async ({ data: { qvc, main, project } }) => {
  try {
    compiler ??= await load(qvc);
    if (!project) return postMessage({ ready: true });
    postMessage(await compiler.compile(compiler.module, main, project));
  } catch (error) {
    postMessage({ error: String(error), loading: !compiler });
  }
});
