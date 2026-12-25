// Edits and plays a page's game in the page.  play.js loads this when an Edit
// button is first pressed.
//
// The project is the page's own download, and /qvc/ is the compiler, both from
// import.pl.  Edits are kept in the browser, and nothing is sent anywhere.
import { compile } from '/qvc/qvc.js';
import { readZip } from './zip.js';

async function read(url) {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${url}: ${response.status}`);
  return response.arrayBuffer();
}

let compiler;
const loadCompiler = () => compiler ??= read('/qvc/qvc.wasm').then(WebAssembly.compile)
  .catch(error => { compiler = undefined; throw error; });

function element(name, properties = {}, ...children) {
  const node = Object.assign(document.createElement(name), properties);
  node.append(...children);
  return node;
}

// Makes the editor for a game, whose main source file is main.  start and stop
// are play.js's, to play a compiled game and to close it.
export async function createEditor({ zip, game, main, save, start, stop }) {
  const [module, files] = await Promise.all([loadCompiler(), read(zip).then(readZip)]);
  // as import.pl lays out the download
  const dir = `${zip.match(/([^/]+)\.zip$/)[1]}/docs${game}`;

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

  // ---- edits, kept with what they were made to

  const key = `questive-edit:${save}`;
  const changed = name => text[name] !== original[name];
  let kept = {};
  try {
    kept = JSON.parse(localStorage.getItem(key)) ?? {};
  } catch { /* none, or not allowed */ }
  let outdated = false;
  for (const [name, edit] of Object.entries(kept)) {
    if (!(name in original) || typeof edit?.text !== 'string') continue;
    text[name] = edit.text;
    outdated ||= edit.original !== original[name];
  }

  function keep() {
    const edits = {};
    for (const name of Object.keys(text).filter(changed)) {
      // an edit made to an older original still is, until it is reset
      edits[name] = { original: kept[name]?.original ?? original[name], text: text[name] };
    }
    kept = edits;
    try {
      if (Object.keys(edits).length) localStorage.setItem(key, JSON.stringify(edits));
      else localStorage.removeItem(key);
    } catch { /* full, or not allowed: they last until the page is left */ }
  }

  // ---- the panel

  const select = element('select');
  const area = element('textarea', { spellcheck: false, wrap: 'off', autocapitalize: 'off', autocomplete: 'off' });
  area.setAttribute('aria-label', 'Source');
  const run = element('button', { type: 'button', textContent: 'Play your version' });
  const close = element('button', { type: 'button', textContent: 'Close the game', hidden: true });
  const reset = element('button', { type: 'button', textContent: 'Reset' });
  const note = element('p', { className: 'qv-edit-note' });
  const output = element('pre', { hidden: true });
  const messages = element('div', {}, note, output);
  messages.setAttribute('role', 'status');
  const panel = element('section', { className: 'qv-edit' },
    element('p', {}, element('label', {}, 'File ', select), ' ', run, ' ', close, ' ', reset),
    area, messages);
  panel.setAttribute('aria-label', 'Editor');

  for (const name of Object.keys(original)) select.append(element('option', { value: name }));
  let shown = main;

  function update() {
    for (const option of select.options) option.textContent = option.value + (changed(option.value) ? ' (changed)' : '');
    reset.disabled = !Object.keys(text).some(changed);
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
      if (!(name in original)) return part;
      const link = element('button', { type: 'button', textContent: part });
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

  select.addEventListener('change', () => show(select.value));
  area.addEventListener('input', () => {
    text[shown] = area.value;
    keep();
    update();
  });
  reset.addEventListener('click', () => {
    if (!confirm('Discard your changes to this game?')) return;
    Object.assign(text, original);
    keep();
    update();
    show(shown);
    say('This is the original again.');
  });
  close.addEventListener('click', () => { stop(); run.focus(); });
  run.addEventListener('click', async () => {
    let compiled;
    try {
      const project = { ...files };
      for (const name of Object.keys(text).filter(changed)) project[dir + name] = text[name];
      compiled = await compile(module, dir + main, project);
    } catch (error) {
      console.error(error);
      stop();
      return say('The compiler failed, which is a bug in it.');
    }
    if (!compiled.files) {
      stop();
      say('It does not compile:', compiled.diagnostics);
      messages.scrollIntoView({ block: 'nearest' });
      return;
    }
    say(compiled.diagnostics ? 'It compiles, with warnings:' : '', compiled.diagnostics);
    start({
      from: run,
      // apart from the original's saves, which are for another program
      save: `${save}__edited`,
      files: Promise.resolve(Object.fromEntries(Object.entries(compiled.files).map(([name, data]) => [name, data.buffer]))),
      onstop: () => { close.hidden = true; },
    });
    close.hidden = false;
  });

  show(main);
  update();
  say(outdated ? 'These are your changes to an older version of this game. Reset it to get the new one.'
    : Object.keys(text).some(changed) ? 'These are your changes from last time.' : '');
  return panel;
}
