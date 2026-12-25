// Plays a page's compiled games in the page, with
// https://github.com/questive-tools/wasm-agi-player in a frame.
//
// import.pl writes a hidden .qv-play with a button for each game: data-agi is
// the directory of its AGI files, and data-files their names.  Nothing is
// loaded until a button is pressed.
(() => {
  'use strict';

  const PLAYER = 'https://questive-tools.github.io/wasm-agi-player/';

  async function read(url) {
    const response = await fetch(url);
    if (!response.ok) throw new Error(`${url}: ${response.status}`);
    return response.arrayBuffer();
  }

  for (const play of document.querySelectorAll('.qv-play')) {
    const status = play.querySelector('[role=status]');
    let current = null;

    const stop = () => {
      if (!current) return;
      clearTimeout(current.timer);
      current.frame.remove();
      current.button.textContent = current.label;
      current = null;
      status.textContent = '';
    };

    const start = button => {
      const { agi, files } = button.dataset;
      const names = files.split(' ');
      const frame = document.createElement('iframe');
      const game = current = { button, frame, label: button.textContent };
      const fail = text => {
        if (current !== game) return;
        stop();
        status.textContent = `${text} You can download the compiled game instead.`;
      };

      // names the game's saves, so it must stay the same:
      // /examples/the-squall/agi/squall/ is examples-the-squall-squall
      game.id = agi.split('/').filter(part => part && part !== 'agi').join('-');
      game.files = Promise.all(names.map(name => read(agi + name)))
        .then(contents => Object.fromEntries(names.map((name, i) => [name, contents[i]])));
      game.files.catch(() => fail('The game did not load.'));
      game.timer = setTimeout(() => fail('The player did not load.'), 30000);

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
          clearTimeout(game.timer);
          const files = await game.files.catch(() => null);
          if (files && current === game) event.source.postMessage({ type: 'agi-load', id: game.id, files }, event.origin);
          break;
        }
        case 'agi-started':
          status.textContent = '';
          // give it the keyboard, unless the reader has moved on
          if ([game.button, document.body].includes(document.activeElement)) game.frame.focus();
          break;
        // the player shows what went wrong
        case 'agi-error':
          status.textContent = '';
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
