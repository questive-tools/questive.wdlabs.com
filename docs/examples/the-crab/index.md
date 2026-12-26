# The crab: something that knocks the player over

A crab scuttles to and fro across the beach. If it touches the sailor, he falls over, away from it, and gets up by himself. This example shows `on touch`, which runs when `ego` and another object begin to touch.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes. The fall and the patrol are [the squall](/examples/the-squall/)'s, whose README explains `ego.play`, `ego.walk`, `with ego.suspend_control`, `walk_to` and `on walk_end`. So is the sailor. The beach is [the lighthouse keeper](/examples/lighthouse-keeper/)'s, and the crab is from chapter 5.

```sh
qvc crab.qv -o build
```

Wait where the sailor starts: the crab passes in front of him. Then walk down a little into its path, and stand there while it comes from the left and goes back. Walk on down to the bottom edge, and it passes behind him.

## The game

```text
// The crab: it scuttles to and fro across the beach, and knocks the sailor
// over if they touch. It uses the squall's sailor, the lighthouse keeper's
// beach and the tutorial's crab.

object ego {
    location = beach;
    view = sailor_view;
    x = 80;
    y = 146;
}

picture beach_picture {
    file = "../lighthouse-keeper/art/beach.agp";
}

// Loops 0 to 3 are the sailor walking right, left, down and up. In loop 4
// he falls facing right, and in loop 5 facing left. He is 7 pixels wide.
view sailor_view {
    directory = "../the-squall/art/sailor/";
    walk_from = 1;
}

// One loop is enough for an animal that walks sideways. It is 11 pixels
// wide.
view crab_view {
    file = "../../tutorial/05-the-turning-tide/art/crab.agv";
}

unmanaged object crab {
    view = crab_view;
}

room beach {
    picture = beach_picture;

    on enter {
        crab.show(10, 158);
        crab.walk_to(140, 158, 2);
        print("A crab scuttles across the sand. Mind your toes!");
    }

    // At each end of its patrol, the crab goes back.
    on walk_end(crab) {
        if crab.is_facing(east) {
            crab.walk_to(10, 158, 2);
        } else {
            crab.walk_to(140, 158, 2);
        }
    }

    // The sailor falls away from the crab, facing it. x() is the left edge
    // of each, so half its width more is its middle.
    on touch(crab) {
        if ego.has_control() {
            let $sailor_middle = ego.x() + 3;
            let $crab_middle = crab.x() + 5;
            with ego.suspend_control {
                if $crab_middle < $sailor_middle {
                    ego.play(5, 2);
                    ego.walk(east, 8, 2);
                } else {
                    ego.play(4, 2);
                    ego.walk(west, 8, 2);
                }
            }
        }
    }
}
```

## Touching

`on touch(crab)` is a handler of the room, like `on key`, or of an area for all its rooms. It names an unmanaged object, one that is declared `unmanaged object`. The game does not have to test anything itself: the handler runs when the sailor and the crab begin to touch, whichever of them has moved.

They touch when they stand on about the same piece of ground:

- **From side to side,** they share at least one column of pixels. Each is as wide as the first cel of loop 0 of its view, here 7 pixels and 11. Transparent pixels count too.
- **From front to back,** their feet, the bottom rows of their pictures, are at most 4 rows apart. The crab's are at row 158, so it touches the sailor when his are from 154 to 162.

So how tall they are does not matter. When the sailor walks just behind the crab or just in front of it, their pictures can overlap and he is still safe, because he is not standing where it is. That is also why the squall's gull, high in the sky, could never touch him.

## Falling away from it

The handler runs the same way whichever side the crab comes from, so it has to find that out. `ego.x()` and `crab.x()` are the left edges of the two. Comparing those would sometimes push him the wrong way, because the crab is wider. Half of each one's width more is its middle: 3 for the sailor, and 5 for the crab. If the crab's middle is to the left of his, he falls to the right.

The fall itself is the squall's: a loop played once and a short walk, in a `with ego.suspend_control` block that gives control back by itself.

## Only once

`on touch` does not run again while the two go on touching. After that, they have to be apart for 10 cycles, a second at normal speed, before they can begin to touch again.

Both matter. This crab is as fast as the sailor is pushed, so it is still upon him when he gets up, and would knock him over again at once if the handler ran for as long as they touch. A slower crab would be left behind by the push, catch up a moment later, and drive him across the beach, hit by hit. As it is, he is hit once each time the crab passes, and it goes on through him.

Touching stops nobody. If nothing in the game reacted, the two would walk through each other.

`if ego.has_control()` is there for games in which something else can have hold of the sailor when he is touched, such as the squall's gust, or a second crab. Then this touch does nothing.

## Mistakes

The object is the one that `ego` touches, not `ego`. With `on touch(ego)`:

```text
error: `on touch` cannot be used with `ego`
  --> crab.qv:53:14
   |
53 |     on touch(ego) {
   |              ^^^
  = note: it runs when `ego` and the object it names begin to touch
  = note: write `on touch(OBJECT)`, with the name of an unmanaged object
```

If the crab is shown where the sailor comes in, they touch at once, right after `on enter`. Unless that is what you want, show it somewhere else.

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

[questive-the-crab.zip](/examples/the-crab/questive-the-crab.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-crab/docs/examples/the-crab`.

[questive-the-crab-agi.zip](/examples/the-crab/questive-the-crab-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-crab-agi/crab` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [4. A World to Explore](/tutorial/04-a-world-to-explore/)
* [5. The Turning Tide](/tutorial/05-the-turning-tide/)
* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)
* [The squall: a reaction the player cannot walk out of](/examples/the-squall/)
* [The stowaway: a standing pose outside the walk](/examples/the-stowaway/)

The files are:

* [crab.qv](/examples/the-crab/crab.qv)

Generated from [Questive v0.4.0](https://github.com/questive-tools/questive/tree/v0.4.0/docs/examples/the-crab).
