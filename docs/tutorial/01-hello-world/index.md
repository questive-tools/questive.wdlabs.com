# 1. Hello, World!

The smallest complete Questive game shows a message and ends. It introduces the player object, rooms, an event handler and the first two built-in functions.

Target: AGI 2.

## The game

[`hello.qv`](/tutorial/01-hello-world/hello.qv):

```text
// Hello, World! in Questive.

object ego {
    location = hello;
}

room hello {
    on enter {
        print("Hello, World!");
        quit();
    }
}
```

## How it works

`//` starts a comment, which runs to the end of the line.

`object ego { ... }` declares `ego`, the player. Every game has one. Its `location` property names the room the player starts in, here `hello`. Property assignments end with a semicolon.

`room hello { ... }` declares a room called `hello`. Names are written in `snake_case`. The order of declarations does not matter, so `ego` can refer to a room declared after it.

`on enter { ... }` is an event handler. It runs each time the player enters the room, including when the game starts.

`print("Hello, World!");` shows the text in a message window and waits for the player to dismiss it. Text goes between double quotes. It is literal text, not formatting instructions: nothing in it is replaced or interpreted. It is still limited by the characters the target can display, described under [Mistakes](#mistakes), and the interpreter decides how it is wrapped and how the message window is laid out.

`quit();` ends the game immediately, without asking. Without it, the game would keep running on an empty screen after the message, with no way to leave it from inside the game. Keep `quit();` while experimenting, especially on real hardware.

Statements end with a semicolon, and braces group them into blocks.

## Build it

From the root of the repository, change to this chapter's directory, then compile the game:

```sh
cd docs/tutorial/01-hello-world
qvc hello.qv -o hello
```

If `qvc` is not found, install it first, as [Before you start](/tutorial/#before-you-start) describes.

This writes the game's AGI files into the `hello` directory, creating it if needed: `LOGDIR`, `PICDIR`, `VIEWDIR`, `SNDDIR`, `VOL.0`, `WORDS.TOK` and `OBJECT`. `qvc` will not replace existing game files in the directory unless you add `--force`. Other files in the directory are kept.

To check the game for errors without writing any files:

```sh
qvc --check hello.qv
```

## Play it

**ScummVM:** run it on the directory as a fan-made AGI game:

```sh
scummvm -p hello agi-fanmade
```

**Original interpreter:** copy the interpreter files of an AGI 2 game you own into the `hello` directory. For Sierra's interpreter version 2.936, as shipped with *Space Quest II*, those are `SIERRA.COM`, `AGI`, `AGIDATA.OVL`, the `*_GRAF.OVL` and `*_OBJS.OVL` files, and `HGC_FONT`. Copy only the interpreter, not the game's own `LOGDIR`, `VOL.*` or other data files. Then run `SIERRA.COM` in DOS, DOSBox-X or on real hardware.

## What happens

The screen is black, with "Hello, World!" in a message window. Press Enter to dismiss it, and the game ends: ScummVM closes, and the original interpreter returns to DOS.

## Mistakes

`qvc` reports errors with the line and column, and points at the problem. If `location` names a room that does not exist:

```text
error: cannot find room `helo`
 --> hello.qv:4:16
  |
4 |     location = helo;
  |                ^^^^
  = note: the game starts in the room named by `ego`'s `location` property
```

Some text cannot be displayed yet. AGI 2 messages may contain only printable ASCII characters, and not `%`, which Sierra's interpreter cannot display reliably. `qvc` reports either as an error.

## Exercises

1. Show a second message before quitting.
2. Rename the room to `start`. What else has to change?
3. Try `print("100%");` and read the error.
4. Declare `room hello` twice, or leave out `ego`, and read the errors.

## Install the compiler

You need the `qvc` compiler. These pages were made from version 0.4.0, which you can download:

* Windows: installer for [64-bit](https://github.com/questive-tools/questive/releases/download/v0.4.0/qvc-v0.4.0-x86_64-pc-windows-msvc-installer.exe) or [32-bit](https://github.com/questive-tools/questive/releases/download/v0.4.0/qvc-v0.4.0-i686-pc-windows-msvc-installer.exe)
* Debian and Ubuntu: package for [amd64](https://github.com/questive-tools/questive/releases/download/v0.4.0/questive_0.4.0-1_amd64.deb), [arm64](https://github.com/questive-tools/questive/releases/download/v0.4.0/questive_0.4.0-1_arm64.deb) or [i386](https://github.com/questive-tools/questive/releases/download/v0.4.0/questive_0.4.0-1_i386.deb)
* Other Linux: archive for [x86-64](https://github.com/questive-tools/questive/releases/download/v0.4.0/qvc-v0.4.0-x86_64-unknown-linux-gnu.tar.gz), [ARM64](https://github.com/questive-tools/questive/releases/download/v0.4.0/qvc-v0.4.0-aarch64-unknown-linux-gnu.tar.gz) or [32-bit x86](https://github.com/questive-tools/questive/releases/download/v0.4.0/qvc-v0.4.0-i686-unknown-linux-gnu.tar.gz); unpack it and put `qvc` on your `PATH`
* [Everything in this release](https://github.com/questive-tools/questive/releases/tag/v0.4.0)

On other systems, such as macOS, or to build it yourself, use [Rust](https://www.rust-lang.org/tools/install) and Git. This does not need a checkout of the Questive repository, and can be run from any directory:

```sh
cargo install --git https://github.com/questive-tools/questive --rev afd4f549d34d2a77a581105b969006697cb4630f --locked
```

## Project files

[questive-01-hello-world.zip](/tutorial/01-hello-world/questive-01-hello-world.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-01-hello-world/docs/tutorial/01-hello-world`.

[questive-01-hello-world-agi.zip](/tutorial/01-hello-world/questive-01-hello-world-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-01-hello-world-agi/hello` to [ScummVM](https://www.scummvm.org/).

The files are:

* [hello.qv](/tutorial/01-hello-world/hello.qv)

Generated from [Questive v0.4.0](https://github.com/questive-tools/questive/tree/v0.4.0/docs/tutorial/01-hello-world).
