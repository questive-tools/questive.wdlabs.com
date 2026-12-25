// Plays a page's compiled games in the page, with
// https://github.com/questive-tools/wasm-agi-player in a frame.
//
// import.pl writes a hidden .qv-play with a button for each game: data-agi is
// the directory of its AGI files, data-files their names, and data-save the
// name its saves are kept under.  data-download is the zip of them all.
// Nothing is loaded until a button is pressed.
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

    const sorry = text => {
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
      current.button.textContent = current.label;
      current = null;
      status.textContent = '';
    };

    const start = button => {
      const { agi, files, save } = button.dataset;
      const names = files.split(' ');
      const frame = document.createElement('iframe');
      const game = current = { button, frame, save, label: button.textContent };
      const fail = text => {
        if (current !== game) return;
        stop();
        sorry(text);
      };
      // one limit at a time, and none once the game has started or failed
      game.limit = (time, text) => {
        clearTimeout(game.timer);
        game.timer = setTimeout(() => fail(text), time);
      };

      game.files = Promise.all(names.map(name => read(agi + name)))
        .then(contents => Object.fromEntries(names.map((name, i) => [name, contents[i]])));
      game.files.catch(() => fail('The game did not load.'));
      game.limit(READY, 'The player did not load.');

      button.textContent = 'Close the game';
      status.textContent = 'Loading…';
      frame.title = `Game: ${document.title}`;
      frame.allow = 'fullscreen';
      frame.src = PLAYER;
      play.append(frame);
      frame.scrollIntoView({ block: 'nearest' });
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
          // give it the keyboard, unless the reader has moved on
          if ([game.button, document.body].includes(document.activeElement)) game.frame.focus();
          break;
        // the player shows what went wrong, and can try again
        case 'agi-error':
          clearTimeout(game.timer);
          sorry('The game could not be played.');
          break;
      }
    });

    for (const button of play.querySelectorAll('button')) {
      button.addEventListener('click', () => {
        const playing = current?.button === button;
        stop();
        if (!playing) start(button);
      });
    }
    play.hidden = false;
  }
})();
