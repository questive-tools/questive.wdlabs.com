This is the source for the site:

 * [https://questive.wdlabs.com]

## Tutorial and examples

`docs/tutorial`, `docs/examples` and `docs/import.json` are generated from
[questive-tools/questive](https://github.com/questive-tools/questive).  Do
not edit them here: change them there, and import again.

    cpanm --installdeps .
    ./import.pl --ref v1.2.3                     # from a temporary clone
    ./import.pl --repo ../questive --ref main    # from a local checkout
    plackup test.psgi                            # preview

New chapters and examples are found automatically.  Chapters are in the order
of the upstream tutorial's index, and examples are sorted by title.  The import
is validated before anything in `docs` is replaced, so a failed one leaves the
site as it was.

Every game is compiled from its own download, and the AGI files are published
beside its page.  The compiler is built from the imported source, which needs
[Rust](https://www.rust-lang.org/tools/install), or use `--qvc PATH` to give
one.  That is trusted to be from the imported commit: only its version is checked,
which other commits share.  CI checks the games with a compiler it builds itself.

The compiler for web pages is built from the same source, into a directory of
`docs/qvc` named after the commit.  It always needs Rust, with `rustup target add wasm32-unknown-unknown`.

`docs/js/play.js` plays the games in their pages, with
[wasm-agi-player](https://github.com/questive-tools/wasm-agi-player), and
`docs/js/edit.js` edits them, with the compiler in `docs/qvc`.

Every page is made from the `index.md` beside it.  The import writes those first,
from the upstream `README.md` files and `templates/*.md.tt`, and then makes each
`index.html` from its `index.md`.  `templates/*.html.tt` only add what is not
content, such as navigation and the buttons to play and edit.  Other Markdown in a
game's directory, such as `WALKTHROUGH.md`, keeps its name and has a page beside
it, `WALKTHROUGH.html`.

`docs/import.json` records the imported tag or commit and lists each game's
files.

`prove -lr t` tests the import and the pages, and `node t/edit.mjs` compiles every
game with the compiler for web pages.  `python3 t/browser/test_editor.py` tests the
editor in Firefox, with geckodriver, or with `BROWSER=chrome` in Chrome, with
chromedriver.

`./import.pl --check` fails if `docs` is not what importing the recorded
version would generate.  It needs the version of Rust which `docs/import.json`
records, as in `RUSTUP_TOOLCHAIN=1.99.1 ./import.pl --check`.  Import again after changing `templates`, or the footer
of the home page, which the generated pages copy.

`./build.pl` builds the home page, from `docs/index.md`.

`extra/icon/lighthouse.py` makes the icons, which are the lighthouse in the
picture of the tutorial's first room.  It also makes `extra/icon/avatar.png`, for
the GitHub organization, which has to be uploaded by hand.
