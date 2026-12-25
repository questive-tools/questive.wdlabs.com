// Plays a page's compiled games in the page, with
// https://github.com/questive-tools/wasm-agi-player in a frame.
//
// import.pl writes a hidden .qv-play with a button for each game: data-agi is
// the directory of its AGI files, data-files their names, and data-save the
// name its saves are kept under.  data-download is the zip of them all.
// Nothing is loaded until a button is pressed.
//
// Beside each is a button to edit it, with data-main, its main source file.
// data-project is the zip of the project, and data-commit the upstream commit
// that and the compiler are from.  edit.js does the rest.
(() => {
  'use strict';

  const PLAYER = 'https://questive-tools.github.io/wasm-agi-player/';
  // milliseconds for the player's page to load, and then for it to load
  // ScummVM, which is some megabytes, and start the game
  const READY = 30000;
  const START = 60000;

  async function read(url) {
    const response = await fetch(url);
    if (!response.ok) throw new Error(`${url}: ${response.status}`);
    return response.arrayBuffer();
  }

  for (const play of document.querySelectorAll('.qv-play')) {
    const status = play.querySelector('[role=status]');
    let current = null;
    const editors = [];

    const sorry = (text, game) => {
      if (game?.edited) return status.replaceChildren(text);
      const link = document.createElement('a');
      link.href = play.dataset.download;
      link.download = '';
      link.textContent = 'download the compiled game';
      status.replaceChildren(`${text} You can `, link, ' instead.');
      status.scrollIntoView({ block: 'nearest' });
    };

    const stop = () => {
      if (!current) return;
      clearTimeout(current.timer);
      current.frame.remove();
      if (!current.edited) current.from.textContent = current.label;
      const { onstop } = current;
      current = null;
      status.textContent = '';
      onstop?.();
    };

    // What was asked for last is played, so this ends what any editor is still
    // compiling to play, however soon that would be done.
    const request = () => {
      for (const editor of editors) editor.stopCompilingToPlay();
    };

    // Plays files, a promise of them by name.  from is the button for it, and
    // onstop is called when the game is closed.  Returns a function which closes
    // this game, and does nothing once another is being played.
    const start = ({ from, files, save, edited = false, onstop }) => {
      stop();
      request();
      const frame = document.createElement('iframe');
      const game = current = { from, frame, files, save, edited, onstop, label: from.textContent };
      const fail = text => {
        if (current !== game) return;
        stop();
        sorry(text, game);
      };
      // one limit at a time, and none once the game has started or failed
      game.limit = (time, text) => {
        clearTimeout(game.timer);
        game.timer = setTimeout(() => fail(text), time);
      };

      files.catch(() => fail('The game did not load.'));
      game.limit(READY, 'The player did not load.');

      if (!edited) from.textContent = 'Close the game';
      status.textContent = 'Loading…';
      frame.title = `Game: ${document.title}`;
      frame.allow = 'fullscreen';
      frame.src = PLAYER;
      play.append(frame);
      frame.scrollIntoView({ block: 'nearest' });
      return () => { if (current === game) stop(); };
    };

    window.addEventListener('message', async event => {
      const game = current;
      if (!game || event.source !== game.frame.contentWindow || event.origin !== new URL(PLAYER).origin) return;
      switch (event.data?.type) {
        // also sent to play again, so this answers each one
        case 'agi-ready': {
          status.textContent = 'Loading…';
          game.limit(START, 'The game did not start.');
          const files = await game.files.catch(() => null);
          if (files && current === game) event.source.postMessage({ type: 'agi-load', id: game.save, files }, event.origin);
          break;
        }
        case 'agi-started':
          clearTimeout(game.timer);
          status.textContent = '';
          // give it the keyboard, unless the reader has moved on, but leave the
          // page where they have scrolled it
          if ([game.from, document.body].includes(document.activeElement)) game.frame.focus({ preventScroll: true });
          break;
        // the player shows what went wrong, and can try again
        case 'agi-error':
          clearTimeout(game.timer);
          sorry('The game could not be played.', game);
          break;
      }
    });

    for (const button of play.querySelectorAll('button[data-agi]')) {
      button.addEventListener('click', () => {
        if (current?.from === button) return stop();
        const { agi, files, save } = button.dataset;
        const names = files.split(' ');
        start({
          from: button,
          save,
          files: Promise.all(names.map(name => read(agi + name)))
            .then(contents => Object.fromEntries(names.map((name, i) => [name, contents[i]]))),
        });
      });
    }

    for (const button of play.querySelectorAll('button[data-main]')) {
      const label = button.textContent;
      let editor = null;
      button.setAttribute('aria-expanded', 'false');
      button.addEventListener('click', async () => {
        if (!editor) {
          button.disabled = true;
          status.textContent = 'Loading the editor…';
          try {
            const { createEditor } = await import('/js/edit.js');
            editor = await createEditor({
              zip: play.dataset.project,
              commit: play.dataset.commit,
              game: play.closest('[data-game]').dataset.game,
              main: button.dataset.main,
              save: button.dataset.save,
              request,
              start: game => start({ ...game, edited: true }),
            });
            editors.push(editor);
            editor.panel.hidden = true;
            status.textContent = '';
            // before the player, if there is one
            play.querySelector('p').after(editor.panel);
          } catch (error) {
            console.error(error);
            // the page may be older than the site
            status.textContent = 'The editor did not load. Reload the page to try again.';
          }
          button.disabled = false;
          if (!editor) return;
        }
        const { panel, stop: stopEditor } = editor;
        // its game's controls are in the panel
        if (!panel.hidden) stopEditor();
        panel.hidden = !panel.hidden;
        button.textContent = panel.hidden ? label : 'Close the editor';
        button.setAttribute('aria-expanded', String(!panel.hidden));
      });
    }
    play.hidden = false;
  }
})();
