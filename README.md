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
beside its page.  `docs/js/play.js` plays them in
the page, with
[wasm-agi-player](https://github.com/questive-tools/wasm-agi-player).  The compiler
is built from the imported source, which needs
[Rust](https://www.rust-lang.org/tools/install), or use `--qvc PATH` to give
one.  That is trusted to be from the imported commit: only its version is checked,
which other commits share.  CI checks the games with a compiler it builds itself.

`docs/import.json` records the imported tag or commit and lists each game's
files.

`./import.pl --check` fails if `docs` is not what importing the recorded
version would generate.  Import again after changing `templates`, or the footer
of the home page, which the generated pages copy.

`./build.pl` builds the home page.
