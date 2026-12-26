# Keyboard shortcuts

On the lighthouse keeper's island, F6 changes who the player is, the keeper, a gull or a crab, wherever the player is, and F8 changes something about the place the player is in. This example shows `on key`, which runs a room's or an area's own code when the player presses a function key, without typing a command and without stopping `ego`.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes, and know areas from chapter 7 and `ego.set_view` from [the gull's feather](/examples/the-gulls-feather/). It uses [the lighthouse keeper](/examples/lighthouse-keeper/)'s frames and beach picture, chapter 4's cove and chapter 5's crab, through `..` in their paths, which are relative to the source file as always.

```sh
qvc shortcuts.qv -o build
```

Press F6 to become the gull, F6 again for the crab, and again for the keeper. Walk, and press F6 as you go: `ego` keeps walking. On the shore, F8 turns the tide, from out to coming in to in, and out again. In the cove, east of the shore, F8 always gives the same sound. F5, F7 and F9 still save, restore and restart the game.

## The game

```text
// Keyboard shortcuts: F6 changes who the player is, anywhere on the
// island, and F8 changes something about the place the player is in. It
// uses the lighthouse keeper's frames and beach, and the tutorial's cove
// and crab.

object ego {
    location = shore;
    view = keeper_view;
    x = 80;
    y = 140;
}

picture shore_picture {
    file = "../lighthouse-keeper/art/beach.agp";
}

picture cove_picture {
    file = "../../tutorial/04-a-world-to-explore/art/cove.agp";
}

// Four loops: right, left, down and up.
view keeper_view {
    directory = "../lighthouse-keeper/art/keeper/";
}

// One loop each, shown whichever way they go.
view gull_view {
    directory = "../lighthouse-keeper/art/gull/";
}

view crab_view {
    file = "../../tutorial/05-the-turning-tide/art/crab.agv";
}

area island {
    // Who the player is: 0 for the keeper, 1 for the gull and 2 for the
    // crab.
    var $hero = 0;

    // F6 goes through the three in turn, in every room on the island.
    // It prints nothing, so ego keeps walking.
    on key(F6) {
        $hero = ($hero + 1) % 3;
        if $hero == 0 {
            ego.set_view(keeper_view);
        } else if $hero == 1 {
            ego.set_view(gull_view);
        } else {
            ego.set_view(crab_view);
        }
    }

    room shore {
        picture = shore_picture;
        east = cove;

        // The tide: 0 for out, 1 for coming in and 2 for in. Like every
        // room binding, it starts again on each visit.
        var $tide = 0;

        on enter {
            print("F6 changes who you are. F8 turns the tide.");
        }

        // F8 goes through the tide's three states, only on the shore.
        on key(F8) {
            $tide = ($tide + 1) % 3;
            if $tide == 0 {
                print("The tide is out.");
            } else if $tide == 1 {
                print("The tide is coming in.");
            } else {
                print("The tide is in.");
            }
        }
    }

    room cove {
        picture = cove_picture;
        west = shore;

        // The cove has a single sound, so going through its sounds
        // always gives the same one.
        var $sound = 0;

        on key(F8) {
            $sound = ($sound + 1) % 1;
            if $sound == 0 {
                print("Waves slap against the rocks.");
            }
        }
    }
}
```

## Keys in areas and rooms

`on key(F6)` is in the area `island`, which holds both rooms, so F6 works in each of them. `on key(F8)` is in each room, so F8 does what the room the player is in says. A key no handler of the current room or its areas handles does nothing. A handler sees the bindings an `on enter` in the same place would see: the area's `$hero`, and the room's `$tide` or `$sound`.

Bindings keep their values as long as they live. `$hero` lives as long as the player is on the island, which here is the whole game, so the hero stays the same from room to room. `$tide` starts again on each visit to the shore, so the tide is out each time the player comes back from the cove. Everything is saved with the game, and restarting starts it all again: the keeper, and the tide out.

## Going through a list

Each key goes through a list of states with `%`: adding 1 and taking the remainder after dividing by the length of the list goes back to the first after the last. The heroes and the tide are lists of three. The cove's sounds are a list of one, so `($sound + 1) % 1` is always 0, and F8 always gives the same message there, however often it is pressed.

F6 prints nothing, so `ego` keeps walking as its view changes. F8 prints a message, which stops the game until it is dismissed, as every message does. A key pressed while a message is up is taken by the message, not handled.

## Keys AGI uses

On AGI, F5, F7 and F9 save, restore and restart the game, so `on key` cannot handle them. A game can handle F1 to F4, F6, F8 and F10. Handling F5 instead of F8 on the shore is an error:

```console
error: `F5` cannot be handled on AGI
  --> shortcuts.qv:66:16
   |
66 |         on key(F5) {
   |                ^^
  = note: F5 saves the game: the standard controls use F5, F7 and F9
  = note: on AGI, a game can handle F1 to F4, F6, F8 and F10
```

A key handler also cannot change the room's picture on AGI, as a key can be pressed any number of times in one visit, and the interpreter can only record a few picture changes a visit. A game that steps through backgrounds can give each one a room of its own.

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

[questive-keyboard-shortcuts.zip](/examples/keyboard-shortcuts/questive-keyboard-shortcuts.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-keyboard-shortcuts/docs/examples/keyboard-shortcuts`.

[questive-keyboard-shortcuts-agi.zip](/examples/keyboard-shortcuts/questive-keyboard-shortcuts-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-keyboard-shortcuts-agi/shortcuts` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [4. A World to Explore](/tutorial/04-a-world-to-explore/)
* [5. The Turning Tide](/tutorial/05-the-turning-tide/)
* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)

The files are:

* [shortcuts.qv](/examples/keyboard-shortcuts/shortcuts.qv)

Generated from [Questive v0.4.0](https://github.com/questive-tools/questive/tree/v0.4.0/docs/examples/keyboard-shortcuts).
