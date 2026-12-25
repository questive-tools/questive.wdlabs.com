// Edits and plays a page's game in the page.  play.js loads this when an Edit
// button is first pressed.
//
// The project is the page's own download, and the compiler is in /qvc/, both
// from import.pl.  Edits are kept in the browser, and nothing is sent anywhere.
import { crc32, makeZip, readZip } from './zip.js';

function element(name, properties = {}, ...children) {
  const node = Object.assign(document.createElement(name), properties);
  node.append(...children);
  return node;
}

// The compiler, in a worker.  One request runs at a time: another cancels it.
function createCompiler(qvc) {
  let worker = null;
  let pending = null;

  function end() {
    worker?.terminate();
    worker = pending = null;
  }

  // Ends a request, which then gives null.  Returns whether there was one.
  function cancel() {
    if (!pending) return false;
    const { resolve } = pending;
    end();
    resolve(null);
    return true;
  }

  function request(message) {
    cancel();
    return new Promise((resolve, reject) => {
      worker ??= new Worker('/js/compile.js', { type: 'module' });
      const mine = pending = { resolve };
      worker.onmessage = ({ data }) => {
        // sent just before it was cancelled
        if (pending !== mine) return;
        pending = null;
        if (data.error) reject(data);
        else resolve(data);
      };
      // the worker itself did not load, or was stopped by the browser
      worker.onerror = event => {
        event.preventDefault?.();
        if (pending !== mine) return;
        end();
        reject({ error: event.message || 'the worker failed', loading: true });
      };
      worker.postMessage({ qvc, ...message });
    });
  }

  return { cancel, load: () => request({}), compile: (main, project) => request({ main, project }) };
}

async function readProject(url, cache) {
  const response = await fetch(url, { cache });
  if (!response.ok) throw new Error(`${url}: ${response.status}`);
  return readZip(await response.arrayBuffer());
}

// Changes when anything that a game is compiled from does.
function fingerprint(files) {
  const sums = Object.keys(files).filter(path => !/(^|\/)(README\.md|LICENSE)$/.test(path)).sort()
    .map(path => `${path} ${crc32(files[path])}\n`);
  return crc32(new TextEncoder().encode(sums.join(''))).toString(16).padStart(8, '0');
}

// Makes the editor for a game, whose main source file is main, in the project
// in a zip from an upstream commit.  start is play.js's, to play a compiled
// game, and returns what stops that one.  request says that one is about to be
// compiled to play.
export async function createEditor({ zip, commit, game, main, save, request, start }) {
  const compiler = createCompiler(`/qvc/${commit}/`);
  let [{ files, comment }] = await Promise.all([readProject(zip, 'default'), compiler.load()]);
  // It may be an old one which the browser kept.
  if (comment !== commit) ({ files, comment } = await readProject(zip, 'reload'));
  // Otherwise the page is the old one.
  if (comment !== commit) throw new Error(`${zip} is from ${comment}, and this page from ${commit}`);
  // as import.pl lays out the download
  const base = zip.match(/([^/]+)\.zip$/)[1];
  const dir = `${base}/docs${game}`;

  // The sources of this game alone, by name in its directory, the main one
  // first.  What it shares with others is compiled, but not shown.
  const original = {};
  for (const name of Object.keys(files).filter(path => path.startsWith(dir) && path.endsWith('.qv'))
    .map(path => path.slice(dir.length)).sort((a, b) => (b === main) - (a === main) || (a < b ? -1 : 1))) {
    // a text area only has \n
    original[name] = new TextDecoder().decode(files[dir + name]).replace(/\r\n?/g, '\n');
  }
  if (!(main in original)) throw new Error(`${zip} has no ${main}`);
  const text = { ...original };

  // ---- edits, kept as { project, edits: { name: text } }, where project is
  // the fingerprint of the one they were first made to

  const key = `questive-edit:${save}`;
  const current = fingerprint(files);
  let project = current;
  // edits to files which this version of the project does not have
  let lost = {};
  let stored = true;
  try {
    const kept = JSON.parse(localStorage.getItem(key));
    for (const [name, edit] of Object.entries(kept?.edits ?? {})) {
      if (typeof edit !== 'string') continue;
      if (Object.hasOwn(original, name)) text[name] = edit;
      else lost[name] = edit;
    }
    if (kept?.project) project = kept.project;
  } catch { /* none, or not allowed, which is said when there is something to keep */ }

  const changed = () => Object.keys(text).filter(name => text[name] !== original[name]);
  const edited = () => changed().length > 0 || Object.keys(lost).length > 0;

  function keep() {
    const edits = { ...lost, ...Object.fromEntries(changed().map(name => [name, text[name]])) };
    if (!edited()) project = current;
    try {
      if (edited()) localStorage.setItem(key, JSON.stringify({ project, edits }));
      else localStorage.removeItem(key);
      stored = true;
    } catch (error) {
      console.error(error);
      stored = false;
    }
    warning.textContent = stored ? ''
      : edited() ? 'Your browser did not store your changes, so they will be lost when you leave this page. Download the project to keep them.'
        : 'Your browser did not remove your stored changes, so they may be back when you return to this page.';
  }

  window.addEventListener('beforeunload', event => {
    if (!stored && edited()) event.preventDefault();
  });

  // ---- the panel

  const button = (textContent, properties) => element('button', { type: 'button', textContent, ...properties });
  const select = element('select');
  const area = element('textarea', { spellcheck: false, wrap: 'off', autocapitalize: 'off', autocomplete: 'off' });
  area.setAttribute('aria-label', 'Source');
  const run = button('Play your version');
  const cancel = button('Stop compiling', { hidden: true });
  const close = button('Close the game', { hidden: true });
  const download = button('Download project');
  const downloadGame = button('Download compiled game');
  const reset = button('Reset');
  const warning = element('p', { className: 'qv-edit-note' });
  warning.setAttribute('role', 'alert');
  const note = element('p', { className: 'qv-edit-note' });
  const output = element('pre', { hidden: true });
  const messages = element('div', {}, note, output);
  messages.setAttribute('role', 'status');
  const panel = element('section', { className: 'qv-edit' },
    element('p', {}, element('label', {}, 'File ', select), ' ', run, ' ', cancel, ' ', close, ' ', download, ' ', downloadGame, ' ', reset),
    warning, area, messages);
  panel.setAttribute('aria-label', 'Editor');

  for (const name of Object.keys(original)) select.append(element('option', { value: name }));
  let shown = main;

  function update() {
    const names = changed();
    for (const option of select.options) option.textContent = option.value + (names.includes(option.value) ? ' (changed)' : '');
    reset.disabled = !edited();
  }

  function show(name) {
    shown = select.value = name;
    area.value = text[name];
    area.scrollTop = area.scrollLeft = 0;
  }

  function say(message, diagnostics = '') {
    note.textContent = message;
    // "  --> world/caves.qv:12:5" goes there
    output.replaceChildren(...diagnostics.split(/^( *--> )(.+:\d+:\d+)$/m).map((part, i) => {
      const [, name, line, column] = i % 3 === 2 ? part.match(/^(.+):(\d+):(\d+)$/) : [];
      if (!name || !Object.hasOwn(original, name)) return part;
      const link = button(part);
      link.addEventListener('click', () => go(name, Number(line), Number(column)));
      return link;
    }));
    output.hidden = !diagnostics;
  }

  function go(name, line, column) {
    show(name);
    const lines = area.value.split('\n');
    const start = lines.slice(0, line - 1).reduce((sum, text) => sum + text.length + 1, 0);
    // the compiler counts characters, and this UTF-16
    const at = start + [...(lines[line - 1] ?? '')].slice(0, column - 1).join('').length;
    area.focus();
    area.setSelectionRange(at, at);
    area.scrollTop = area.scrollHeight / lines.length * Math.max(0, line - 6);
  }

  const source = () => ({ ...files, ...Object.fromEntries(changed().map(name => [dir + name, new TextEncoder().encode(text[name])])) });

  select.addEventListener('change', () => show(select.value));
  area.addEventListener('input', () => {
    text[shown] = area.value;
    keep();
    update();
  });
  function offer(name, contents) {
    const href = URL.createObjectURL(makeZip(contents));
    element('a', { href, download: `${name}.zip` }).click();
    setTimeout(() => URL.revokeObjectURL(href), 60000);
  }

  download.addEventListener('click', () => {
    const extra = Object.entries(lost).map(([name, edit]) => [dir + name, new TextEncoder().encode(edit)]);
    offer(`${base}-edited`, { ...source(), ...Object.fromEntries(extra) });
  });
  reset.addEventListener('click', () => {
    const names = Object.keys(lost);
    if (!confirm(`Discard your changes to this game?${names.length ? ` That includes ${names.join(', ')}, which it no longer has.` : ''}`)) return;
    // it is of the changes
    stopCompiling();
    Object.assign(text, original);
    lost = {};
    keep();
    update();
    show(shown);
    say('This is the original again.');
  });

  // ---- compiling and playing

  // stops this editor's game, if it is still the one being played
  let stopGame = () => {};
  let slow;
  // whether what is being compiled is to be played, rather than downloaded
  let toPlay = false;

  function compiling(on) {
    clearTimeout(slow);
    cancel.hidden = true;
    // most take a few milliseconds
    if (on) slow = setTimeout(() => { cancel.hidden = false; }, 300);
  }

  function stopCompiling() {
    if (!compiler.cancel()) return;
    compiling(false);
    say('Stopped compiling.');
  }

  cancel.addEventListener('click', () => { stopCompiling(); run.focus(); });
  close.addEventListener('click', () => { stopGame(); run.focus(); });
  // Compiles what is in the editor, and says what is wrong with it.  Gives the
  // files, or null if it failed, or undefined if something else was asked for.
  async function build(play) {
    toPlay = play;
    say('Compiling…');
    compiling(true);
    let compiled;
    try {
      compiled = await compiler.compile(dir + main, source());
    } catch ({ error, loading }) {
      console.error(error);
      compiling(false);
      say(loading ? 'The compiler did not load. Reload the page to try again.' : 'The compiler failed, which is a bug in it.');
      return null;
    }
    // cancelled, or pressed again
    if (!compiled) return undefined;
    compiling(false);
    if (!compiled.files) {
      say('It does not compile:', compiled.diagnostics);
      messages.scrollIntoView({ block: 'nearest' });
      return null;
    }
    say(compiled.diagnostics ? 'It compiles, with warnings:' : '', compiled.diagnostics);
    return compiled.files;
  }

  run.addEventListener('click', async () => {
    request();
    const built = await build(true);
    if (built === null) stopGame();
    if (!built) return;
    stopGame = start({
      from: run,
      // apart from the original's saves, which are for another program
      save: `${save}__edited`,
      files: Promise.resolve(Object.fromEntries(Object.entries(built).map(([name, data]) => [name, data.buffer]))),
      onstop: () => { close.hidden = true; },
    });
    close.hidden = false;
  });
  // laid out as import.pl does the original's.  This leaves alone what is being played.
  downloadGame.addEventListener('click', async () => {
    const built = await build(false);
    if (!built) return;
    const name = `${base}-edited-agi`;
    const directory = `${name}/${main.replace(/\.qv$/, '')}`;
    offer(name, {
      [`${name}/LICENSE`]: files[`${base}/LICENSE`],
      ...Object.fromEntries(Object.entries(built).map(([file, data]) => [`${directory}/${file}`, data])),
    });
    if (!note.textContent) say(`To play it, unpack the download and add ${directory} to ScummVM.`);
  });

  show(main);
  update();
  const names = Object.keys(lost);
  say([
    !edited() ? '' : project === current ? 'These are your changes from last time.'
      : 'This game has changed since you made these changes, which may not suit it now. Reset it to get the new one.',
    names.length ? `It no longer has ${names.join(', ')}: your changes to that are kept, and are in the project's download.` : '',
  ].join(' ').trim());
  return {
    panel,
    // for when another game is asked for
    stopCompilingToPlay: () => { if (toPlay) stopCompiling(); },
    stop: () => { stopCompiling(); stopGame(); },
  };
}
