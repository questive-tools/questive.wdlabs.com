"""Tests playing and editing games in their pages, in a browser: python3
t/browser/test_editor.py.  BROWSER is firefox, the default, or chrome.

The pages, projects and compiler are the published ones.  The player is a
stand-in, so that this needs nothing else, and says what it was given."""
import functools, http.server, io, os, re, threading, time, unittest, zipfile
from pathlib import Path
from webdriver import Browser

DOCS = Path(__file__).resolve().parents[2] / 'docs'
SQUALL, CHAPTER9 = '/examples/the-squall/', '/tutorial/09-a-light-to-carry/'
PLAYER = b'''<!doctype html><p>player</p><script>
addEventListener('message', event => {
  const { type, id, files } = event.data;
  if (type !== 'agi-load') return;
  document.querySelector('p').textContent = id;
  window.files = files;
  parent.postMessage({ type: 'agi-started' }, '*');
});
parent.postMessage({ type: 'agi-ready' }, '*');
</script>'''
CHANGES = {}  # path: a function from the published bytes to the ones to serve, or None if it is missing
REQUESTS = []


class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        path = self.path.split('?')[0]
        REQUESTS.append(path)
        file = DOCS / path[1:]
        if path == '/player/':
            data, kind = PLAYER, 'text/html'
        else:
            if file.is_dir():
                file = file / 'index.html'
            data, kind = file.read_bytes() if file.is_file() else None, self.guess_type(str(file))
        if path == '/js/play.js':
            url = b"'https://questive-tools.github.io/wasm-agi-player/'"
            assert url in data
            data = data.replace(url, f"'http://localhost:{port}/player/'".encode())
        if data is not None and path in CHANGES:
            data = CHANGES[path](data)
        if data is None:
            return self.send_error(404)
        self.send_response(200)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-cache')
        self.end_headers()
        self.wfile.write(data)


def setUpModule():
    global browser, port, server
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    port = server.server_port
    threading.Thread(target=server.serve_forever, daemon=True).start()
    browser = Browser(os.environ.get('BROWSER', 'firefox'))


def tearDownModule():
    browser.close()
    server.shutdown()


def until(what, check, seconds=20):
    end = time.time() + seconds
    while time.time() < end:
        value = check()
        if value:
            return value
        time.sleep(.05)
    raise AssertionError(f'timed out waiting for {what}')


def rezip(change):
    """Changes the files of a project, but not which commit it says it is from."""
    def changed(data):
        old, out = zipfile.ZipFile(io.BytesIO(data)), io.BytesIO()
        with zipfile.ZipFile(out, 'w') as new:
            new.comment = old.comment
            for name, content in change({name: old.read(name) for name in old.namelist()}).items():
                new.writestr(name, content)
        return out.getvalue()
    return changed


def slow(seconds):
    """Makes the compiler hold up whatever runs it.  A source which says
    "takes N ms" changes how long that is."""
    def changed(data):
        start = b'export async function compile('
        assert start in data
        return data.replace(start, b'''export function compile(...args) {
          const source = new TextDecoder().decode(args[2][args[1]]);
          const end = Date.now() + Number(source.match(/takes (\\d+) ms/)?.[1] ?? %d); while (Date.now() < end); return real(...args); }
          async function real(''' % (seconds * 1000))
    return changed


class EditorTest(unittest.TestCase):
    def setUp(self):
        CHANGES.clear()
        browser.open(f'http://127.0.0.1:{port}/js/zip.js')
        browser.js('localStorage.clear()')
        REQUESTS.clear()

    def go(self, path=SQUALL):
        browser.open(f'http://127.0.0.1:{port}{path}')

    def open(self, path=SQUALL):
        self.go(path)
        self.press('Edit')
        until('the editor', lambda: self.value())

    def press(self, label, n=0):
        found = browser.js('''
          const found = [...document.querySelectorAll('.qv-play button')].filter(b => b.textContent === arguments[0] && !b.hidden && !b.closest('[hidden]'));
          document.getElementById('pressed')?.removeAttribute('id');
          const button = found[arguments[1]];
          if (!button) return false;
          button.id = 'pressed';
          window.clicked = false;
          button.addEventListener('click', () => { window.clicked = true; }, { once: true });
          button.scrollIntoView({ block: 'center' });
          return true;''', label, n)
        self.assertTrue(found, f'{label} button')
        # until that is drawn, Chrome can send the click to a game which was there
        browser.js('return new Promise(done => requestAnimationFrame(() => requestAnimationFrame(() => done(true))))')
        browser.click('#pressed')
        self.assertTrue(browser.js('return window.clicked'), f'the click on {label} arrived; ' + str(browser.js('''
          const place = node => { const r = node?.getBoundingClientRect(); return r && [r.x, r.y, r.width, r.height].map(Math.round); };
          return { button: place(document.getElementById('pressed')), frame: place(document.querySelector('.qv-play iframe')),
            active: document.activeElement.tagName, scroll: scrollY, height: innerHeight }''')))

    def buttons(self):
        return browser.js('''return [...document.querySelectorAll('.qv-play button')]
          .filter(b => !b.hidden && !b.closest('[hidden]')).map(b => b.textContent)''')

    def value(self):
        return browser.js("return document.querySelector('.qv-edit textarea')?.value")

    def edit(self, old, new, n=0):
        self.assertTrue(browser.js('''
          const area = document.querySelectorAll('.qv-edit textarea')[arguments[2]];
          const value = area.value.replace(arguments[0], arguments[1]);
          if (value === area.value) return false;
          area.value = value;
          area.dispatchEvent(new Event('input', { bubbles: true }));
          return true;''', old, new, n), old)

    def choose(self, name):
        browser.js('''const select = document.querySelector('.qv-edit select');
          select.value = arguments[0]; select.dispatchEvent(new Event('change'))''', name)

    def text(self, role):
        return browser.js("return document.querySelector(`.qv-edit [role=${arguments[0]}]`).textContent", role)

    def playing(self):
        """The id of the game in the player, if there is one."""
        if not browser.js("return document.querySelectorAll('.qv-play iframe').length"):
            return None
        browser.frame(0)
        try:
            text = browser.js("return document.querySelector('p')?.textContent")
        finally:
            browser.frame(None)
        return text if text != 'player' else None

    def test_play(self):
        self.go()
        self.assertFalse([r for r in REQUESTS if re.search(r'edit|compile|qvc|\.zip|/agi/', r)], 'loads nothing')
        self.press('Play in your browser')
        until('the game', lambda: self.playing() == 'examples__the-squall__agi__squall')
        self.press('Close the game')
        self.assertIsNone(self.playing())

    def test_edit_and_play(self):
        self.open()
        self.edit('A squall is coming in.', 'Edited here!')
        self.press('Play your version')
        until('the game', lambda: self.playing() == 'examples__the-squall__agi__squall__edited')
        browser.frame(0)
        names = browser.js('return Object.keys(files).sort()')
        browser.frame(None)
        self.assertEqual(names, sorted(['LOGDIR', 'OBJECT', 'PICDIR', 'SNDDIR', 'VIEWDIR', 'VOL.0', 'WORDS.TOK']))
        self.press('Close the game')
        self.assertIsNone(self.playing())

    def test_starting_does_not_scroll(self):
        started = b"parent.postMessage({ type: 'agi-started' }, '*');"
        self.assertIn(started, PLAYER)
        CHANGES['/player/'] = lambda data: data.replace(started, b'setTimeout(() => { %s }, 2000);' % started)
        self.open()
        self.press('Play your version')
        until('the game', self.playing)
        # the reader goes elsewhere in the page while it loads
        browser.js('scrollTo(0, 0)')
        time.sleep(.2)
        before = browser.js('return scrollY')
        until('the start', lambda: browser.js("return document.activeElement.tagName") == 'IFRAME')
        time.sleep(.5)
        self.assertEqual(browser.js('return scrollY'), before)
        self.press('Close the game')
        self.assertIsNone(self.playing())

    def test_errors(self):
        self.open(CHAPTER9)
        self.choose('world/caves.qv')
        self.edit('area', 'aera')
        self.choose('island.qv')
        self.press('Play your version')
        until('the error', lambda: 'It does not compile:' in self.text('status'))
        self.press(re.search(r'world/caves\.qv:\d+:\d+', self.text('status'))[0])
        self.assertEqual(browser.js('''const area = document.activeElement;
          return [document.querySelector('.qv-edit select').value, area.value.slice(area.selectionStart).slice(0, 4)]'''), ['world/caves.qv', 'aera'])

    def test_edits_are_kept_until_reset(self):
        self.open()
        self.edit('A squall', 'My squall')
        self.open()
        self.assertIn('My squall', self.value())
        self.assertEqual(self.text('status'), 'These are your changes from last time.')
        browser.js('window.confirm = () => false')
        self.press('Reset')
        self.assertIn('My squall', self.value())
        browser.js('window.confirm = () => true')
        self.press('Reset')
        self.assertNotIn('My squall', self.value())
        self.assertEqual(browser.js('return localStorage.length'), 0)

    # ---- compiling

    def test_page_responds_while_compiling(self):
        CHANGES[self.compiler('qvc.js')] = slow(60)
        self.open()
        self.press('Play your version')
        until('a way to stop', lambda: 'Stop compiling' in self.buttons(), 5)
        self.assertEqual(self.text('status'), 'Compiling…')
        start = time.time()
        self.edit('A squall', 'My squall')
        self.assertLess(time.time() - start, 2)
        browser.js('window.ticks = 0; setInterval(() => { window.ticks++ }, 20)')
        time.sleep(1)
        self.assertGreater(browser.js('return window.ticks'), 20)
        self.press('Stop compiling')
        self.assertEqual(self.text('status'), 'Stopped compiling.')
        self.assertNotIn('Stop compiling', self.buttons())
        CHANGES.clear()
        self.press('Play your version')
        until('the game', self.playing)

    def test_only_the_last_request_is_played(self):
        CHANGES[self.compiler('qvc.js')] = slow(2)
        self.open()
        self.edit('A squall', 'BAD" squall')  # an error
        self.press('Play your version')
        self.edit('BAD" squall', 'A squall')
        self.press('Play your version')
        until('the game', self.playing)
        self.assertEqual(self.text('status'), '')
        # as is another game which is started meanwhile
        self.press('Play your version')
        self.press('Play in your browser')
        until('the original', lambda: self.playing() == 'examples__the-squall__agi__squall')
        time.sleep(3)
        self.assertEqual(self.playing(), 'examples__the-squall__agi__squall')

    def test_closing_the_editor_stops_compiling(self):
        CHANGES[self.compiler('qvc.js')] = slow(2)
        self.open()
        self.press('Play your version')
        self.press('Close the editor')
        time.sleep(3)
        self.assertIsNone(self.playing())

    def test_reset_while_compiling(self):
        CHANGES[self.compiler('qvc.js')] = slow(2)
        self.open()
        self.edit('A squall', 'My squall')
        self.press('Play your version')
        browser.js('window.confirm = () => false')
        self.press('Reset')
        until('the game', self.playing)  # it was not reset
        self.press('Close the game')
        self.press('Play your version')
        browser.js('window.confirm = () => true')
        self.press('Reset')
        self.assertEqual(self.text('status'), 'This is the original again.')
        self.assertNotIn('Stop compiling', self.buttons())
        time.sleep(3)
        self.assertIsNone(self.playing())

    # ---- storage

    def test_storage_which_fails(self):
        self.open()
        browser.js('''const { setItem } = Storage.prototype;
          Storage.prototype.setItem = () => { throw new DOMException('full', 'QuotaExceededError') };
          window.mend = () => { Storage.prototype.setItem = setItem }''')
        self.edit('A squall', 'My squall')
        self.assertIn('did not store your changes', self.text('alert'))
        self.assertTrue(self.asks_before_leaving())
        self.press('Play your version')
        until('the game', self.playing)
        self.assertIn('did not store your changes', self.text('alert'), 'it stays')
        browser.js('window.mend()')
        self.edit('My squall', 'Our squall')
        self.assertEqual(self.text('alert'), '')
        self.assertFalse(self.asks_before_leaving())
        browser.js('''window.confirm = () => true; const { removeItem } = Storage.prototype;
          Storage.prototype.removeItem = () => { throw new DOMException('no', 'SecurityError') };
          window.mend = () => { Storage.prototype.removeItem = removeItem }''')
        self.press('Reset')
        self.assertIn('did not remove your stored changes', self.text('alert'))
        browser.js('window.mend()')
        self.edit('A squall', 'My squall')
        self.edit('My squall', 'A squall')
        self.assertEqual(self.text('alert'), '')
        self.assertEqual(browser.js('return localStorage.length'), 0)

    def asks_before_leaving(self):
        return browser.js('''const event = new Event('beforeunload', { cancelable: true });
          dispatchEvent(event); return event.defaultPrevented''')

    def download(self, label='Download project'):
        """The files in what a download button gives."""
        browser.js('''window.saved = null; const { createObjectURL } = URL;
          URL.createObjectURL = blob => {
            blob.arrayBuffer().then(b => { window.saved = Array.from(new Uint8Array(b)) });
            URL.createObjectURL = createObjectURL;
            return '#';
          }''')
        self.press(label)
        data = zipfile.ZipFile(io.BytesIO(bytes(until('the download', lambda: browser.js('return window.saved')))))
        self.assertIsNone(data.testzip())
        return {name: data.read(name) for name in data.namelist()}

    def test_download(self):
        self.open()
        self.edit('A squall', 'My squall')
        files = self.download()
        with zipfile.ZipFile(DOCS / SQUALL[1:] / 'questive-the-squall.zip') as original:
            want = {name: original.read(name) for name in original.namelist() if not name.endswith('/')}
        main = f'questive-the-squall/docs{SQUALL}squall.qv'
        self.assertEqual(files.pop(main), want.pop(main).replace(b'A squall', b'My squall', 1))
        self.assertEqual(files, want)

    def test_download_compiled_game(self):
        self.open()
        name = 'questive-the-squall-agi'
        with zipfile.ZipFile(DOCS / SQUALL[1:] / f'{name}.zip') as published:
            want = {file.replace(name, 'questive-the-squall-edited-agi'): published.read(file) for file in published.namelist()}
        self.assertEqual(self.download('Download compiled game'), want, 'as published, when not edited')
        self.assertIn('questive-the-squall-edited-agi/squall to ScummVM', self.text('status'))
        self.edit('A squall is coming in.', 'Edited here!')
        files = self.download('Download compiled game')
        self.assertEqual(files.keys(), want.keys())
        self.assertNotEqual(files, want)
        self.assertIsNone(self.playing(), 'it is not played')
        # and is what would be
        self.press('Play your version')
        until('the game', self.playing)
        browser.frame(0)
        played = browser.js('return Object.entries(files).map(([name, data]) => [name, Array.from(new Uint8Array(data))])')
        browser.frame(None)
        directory = 'questive-the-squall-edited-agi/squall/'
        self.assertEqual({directory + file: bytes(data) for file, data in played},
                         {file: data for file, data in files.items() if file.startswith(directory)})

    def test_download_which_does_not_compile(self):
        self.open()
        self.press('Play your version')
        until('the game', self.playing)
        self.edit('A squall', 'BAD" squall')
        browser.js('window.made = 0; URL.createObjectURL = () => { window.made++; return "#" }')
        self.press('Download compiled game')
        until('the error', lambda: 'It does not compile:' in self.text('status'))
        self.assertEqual(browser.js('return window.made'), 0)
        self.assertTrue(self.playing(), 'the game goes on')

    def test_reset_while_compiling_a_download(self):
        CHANGES[self.compiler('qvc.js')] = slow(2)
        self.open()
        self.edit('A squall', 'My squall')
        browser.js('window.confirm = () => true; window.made = 0; URL.createObjectURL = () => { window.made++; return "#" }')
        self.press('Download compiled game')
        self.press('Reset')
        time.sleep(3)
        self.assertEqual(browser.js('return window.made'), 0)
        self.assertEqual(self.text('status'), 'This is the original again.')

    # ---- two games in a page

    def test_playing_does_not_cancel_the_download_of_another_editor(self):
        CHANGES[self.compiler('qvc.js')] = slow(0)
        self.open_two()
        self.edit('//', '// takes 3000 ms', 1)
        browser.js('window.made = 0; URL.createObjectURL = () => { window.made++; return "#" }')
        self.press('Download compiled game', 1)
        self.press('Play your version', 0)
        until('the other game', self.playing)
        self.assertEqual(browser.js('return window.made'), 0)
        until('the download', lambda: browser.js('return window.made') == 1)
        self.assertTrue(self.playing(), 'the game goes on')

    def open_two(self):
        """Opens two editors.  Each is put first, so the other's is 0, and
        the usual one 1."""
        def second(page):
            edit = re.search(rb'<button type="button" data-main=.*?</button>', page)[0]
            return page.replace(edit, edit + edit.replace(b'__squall"', b'__other"').replace(b'>Edit<', b'>Edit other<'))
        CHANGES[SQUALL] = second
        self.open()
        self.press('Edit other')
        until('both', lambda: browser.js("return document.querySelectorAll('.qv-edit').length") == 2)

    def test_last_request_of_two_editors_is_played(self):
        CHANGES[self.compiler('qvc.js')] = slow(0)
        self.open_two()
        self.edit('//', '// takes 2000 ms', 1)
        self.edit('//', '// takes 4000 ms', 0)
        self.press('Play your version', 1)
        self.press('Play your version', 0)
        played = []
        def other():
            played.append(self.playing())
            return played[-1] == 'examples__the-squall__agi__other__edited'
        until('the other game', other)
        self.assertEqual(set(played[:-1]), {None}, 'not the first, which takes less time')
        self.assertEqual(browser.js("return document.querySelectorAll('.qv-edit [role=status]')[1].textContent"), 'Stopped compiling.')

    def test_editors_only_stop_their_own_game(self):
        self.open_two()
        self.press('Play your version', 0)
        other = 'examples__the-squall__agi__other__edited'
        until('the other game', lambda: self.playing() == other)
        self.edit('A squall', '"', 1)
        self.press('Play your version', 1)
        until('the error', lambda: browser.js("return document.querySelectorAll('.qv-edit [role=status]')[1].textContent").startswith('It does not'))
        self.assertEqual(self.playing(), other, 'after an error in the first')
        self.press('Close the editor', 0)
        self.assertEqual(self.playing(), other, 'after closing the first')
        self.press('Close the editor', 0)
        self.assertIsNone(self.playing(), 'after closing its own')

    # ---- new versions

    def test_changed_dependency(self):
        self.open()
        self.edit('A squall', 'My squall')
        beach = 'questive-the-squall/docs/examples/lighthouse-keeper/art/beach.agp'
        def change(files):
            self.assertIn(beach, files)
            return files | {beach: files[beach] + b'\xff'}
        CHANGES[f'{SQUALL}questive-the-squall.zip'] = rezip(change)
        self.open()
        self.assertIn('My squall', self.value())
        self.assertIn('has changed since', self.text('status'))
        # more edits do not make them ones to the new version
        self.edit('My squall', 'Our squall')
        self.open()
        self.assertIn('has changed since', self.text('status'))
        browser.js('window.confirm = () => true')
        self.press('Reset')
        self.edit('A squall', 'My squall')
        self.open()
        self.assertEqual(self.text('status'), 'These are your changes from last time.')

    def test_removed_file(self):
        self.open(CHAPTER9)
        self.choose('world/chart.qv')
        self.edit('//', '// mine')
        directory = f'questive-09-a-light-to-carry/docs{CHAPTER9}'
        def rename(files):
            return {name.replace('world/chart.qv', 'world/map.qv'): data for name, data in files.items()}
        CHANGES[f'{CHAPTER9}questive-09-a-light-to-carry.zip'] = rezip(rename)
        for _ in range(2):
            self.open(CHAPTER9)
            self.assertIn('no longer has world/chart.qv', self.text('status'))
            self.edit('//', '// also')  # which stores them again
        files = self.download()
        self.assertTrue(files[f'{directory}world/chart.qv'].startswith(b'// mine'))
        self.assertTrue(files[f'{directory}island.qv'].startswith(b'// also'))
        browser.js('window.confirm = text => { window.asked = text; return true }')
        self.press('Reset')
        self.assertIn('world/chart.qv', browser.js('return window.asked'))
        self.assertEqual(browser.js('return localStorage.length'), 0)

    def compiler(self, name):
        [directory] = (DOCS / 'qvc').iterdir()
        return f'/qvc/{directory.name}/{name}'

    def fails_to_open(self):
        self.go()
        self.press('Edit')
        until('the message', lambda: 'did not load' in browser.js("return document.querySelector('.qv-play > p').textContent"))
        self.assertIsNone(self.value())

    def test_compiler_of_another_version(self):
        # an old page asks for the old one, which is gone
        CHANGES[SQUALL] = lambda page: re.sub(rb'data-commit="\w+"', b'data-commit="%s"' % (b'0' * 40), page)
        self.fails_to_open()

    def test_project_of_another_version(self):
        name = f'{SQUALL}questive-the-squall.zip'
        commit = self.compiler('').split('/')[2].encode()
        CHANGES[name] = lambda data: data.replace(commit, b'0' * 40)
        self.fails_to_open()
        # one which the browser kept is fetched again
        old = [True]
        CHANGES[name] = lambda data: data.replace(commit, b'0' * 40) if old and old.pop() else data
        self.open()

    def test_compiler_which_goes_away(self):
        CHANGES[self.compiler('qvc.js')] = slow(60)
        self.open()
        self.press('Play your version')
        until('a way to stop', lambda: 'Stop compiling' in self.buttons())
        self.press('Stop compiling')
        CHANGES[self.compiler('qvc.wasm')] = lambda data: None
        self.press('Play your version')
        until('the message', lambda: 'did not load' in self.text('status'))


if __name__ == '__main__':
    unittest.main()
