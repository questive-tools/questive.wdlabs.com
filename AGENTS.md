# questive.wdlabs.com agent guidelines

## Markdown first

- Every page is made from Markdown. Write the `.md` file first, and generate the `.html` file beside it from that.
- Never write or edit `.html` files in `docs` by hand, and never publish one without its `.md`.
- Content belongs in the Markdown. HTML templates are only for what is not content, such as layout, navigation and the buttons to play and edit a game.
- Commit the `.md` and the `.html` generated from it together.

## Which files to change

- Home page: edit `docs/index.md`, then run `./build.pl`, which uses [XOR](https://github.com/uperl/XOR).
- Tutorial and examples: `docs/tutorial`, `docs/examples`, `docs/qvc` and `docs/import.json` are all generated, including their `.md` files. Change the text in [questive-tools/questive](https://github.com/questive-tools/questive), then run `./import.pl`.
- What the import adds to the text, such as how to install the compiler: edit `templates/*.md.tt`, then import again.
- Layout: edit `templates/*.html.tt`. `wrapper.html.tt` is used by every page, so run `./build.pl` and then `./import.pl`.
- To import the same version again, use the `tag` in `docs/import.json`, as in `./import.pl --ref v0.4.0`, and the version of Rust it records.
- If XOR cannot do something the site needs, consider adding the feature to XOR rather than working around it here.

## Testing

- Run `prove -lr t`, and `./import.pl --check` after changing the import, its templates or anything it generates.
- Run `node t/edit.mjs` and `python3 t/browser/test_editor.py` after changing `docs/js` or the compiler for web pages.
- Add tests for new behaviour and for errors.

## Development workflow

- Submit changes through pull requests. Do not commit directly to `main`.
- Keep pull requests and commits small and focused.
- Update `README.md` when how the site is built changes.
