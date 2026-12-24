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
site as it was.  With `--qvc PATH` it also compiles the game in every download.
`docs/import.json` records the imported tag or commit and lists each game's
files.

`./import.pl --check` fails if `docs` is not what importing the recorded
version would generate.  Import again after changing `templates`, or the footer
of the home page, which the generated pages copy.

`./build.pl` builds the home page.
