# The stowaway: a standing pose outside the walk

A sailor slips ashore. He walks with a swing of his arms, stands with his hands on his hips, and hides in a barrel. This example shows `walk_from`, which keeps the pose `ego` stands in out of its walk.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes. The sailor and his barrel are drawn as PNG frames, as [the lighthouse keeper](/examples/lighthouse-keeper/) explains, and the beach is the keeper's. F6 is handled as in [keyboard shortcuts](/examples/keyboard-shortcuts/).

```sh
qvc stowaway.qv -o build
```

## The game

```text
// The stowaway: a sailor who stands in a pose that is not part of his walk,
// and hides in a barrel. It uses the lighthouse keeper's beach.

var $hiding = false;

object ego {
    location = shore;
    view = sailor_view;
    x = 80;
    y = 140;
}

picture shore_picture {
    file = "../lighthouse-keeper/art/beach.agp";
}

// Cel 0 of each loop is the sailor standing, hands on hips. He walks with
// the cels after it: four to the right and left, and two down and up.
view sailor_view {
    directory = "art/sailor/";
    walk_from = 1;
}

// One loop of one cel, which is all a barrel needs.
view barrel_view {
    directory = "art/barrel/";
}

room shore {
    picture = shore_picture;

    on enter {
        print("You have slipped ashore. If anyone comes, press F6 to hide in your barrel, and F6 again to come out.");
    }

    // The sailor can change as he walks: a barrel that creeps along the
    // beach is hardly noticed at all.
    on key(F6) {
        if $hiding {
            ego.set_view(sailor_view);
        } else {
            ego.set_view(barrel_view);
        }
        $hiding = !$hiding;
    }
}
```

## Standing and walking

When `ego` stops, it shows cel 0 of its loop, the standing pose. Normally cel 0 is also a step of the walk: walking goes through every cel of the loop and round to cel 0 again. That suits a character like the keeper, whose standing pose is also the moment his legs pass each other, and needs no extra frame.

The sailor's standing pose is not a step. If cel 0 were part of his walk, he would put his hands on his hips for a moment on every round. `walk_from = 1;` starts the walk at cel 1 instead:

| | Standing | Walking right |
|---|---|---|
| `walk_from = 0;`, or without it | cel 0 | 1, 2, 3, 4, 0, 1, 2, 3, 4, 0, ... |
| `walk_from = 1;` | cel 0 | 1, 2, 3, 4, 1, 2, 3, 4, ... |

- The frames are named as always. The sailor's `00-00.png` is him standing, and `00-01.png` to `00-04.png` are his steps to the right.
- The loops need not be the same length. The sailor has four steps to the side and two down and up. When he turns between loops of different lengths, he starts the new one at its first step.
- A loop of one cel shows that cel, standing or walking, so a view can have `walk_from = 1;` before its steps are drawn.
- `walk_from` belongs to the view, so it applies whenever `ego` has that view, and the barrel does not need it. It says how `ego` walks: an unmanaged object with the view still cycles through every cel of its loop.
- It works the same for a view with `file`.

## Mistakes

The walk starts at cel 0 or cel 1. With `walk_from = 2;`:

```text
error: `walk_from` must be `0` or `1`
  --> stowaway.qv:21:17
   |
21 |     walk_from = 2;
   |                 ^
  = note: it is the first cel `ego` walks with: with `0`, the default, every cel of a loop is part of the walk, and with `1`, cel 0 is only shown standing
```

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

[questive-the-stowaway.zip](/examples/the-stowaway/questive-the-stowaway.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-stowaway/docs/examples/the-stowaway`.

[questive-the-stowaway-agi.zip](/examples/the-stowaway/questive-the-stowaway-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-stowaway-agi/stowaway` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)

The files are:

* [art/frames.py](/examples/the-stowaway/art/frames.py)
* [stowaway.qv](/examples/the-stowaway/stowaway.qv)

[![art/barrel/00-00.png](/examples/the-stowaway/art/barrel/00-00.png)](/examples/the-stowaway/art/barrel/00-00.png "art/barrel/00-00.png")
[![art/sailor/00-00.png](/examples/the-stowaway/art/sailor/00-00.png)](/examples/the-stowaway/art/sailor/00-00.png "art/sailor/00-00.png")
[![art/sailor/00-01.png](/examples/the-stowaway/art/sailor/00-01.png)](/examples/the-stowaway/art/sailor/00-01.png "art/sailor/00-01.png")
[![art/sailor/00-02.png](/examples/the-stowaway/art/sailor/00-02.png)](/examples/the-stowaway/art/sailor/00-02.png "art/sailor/00-02.png")
[![art/sailor/00-03.png](/examples/the-stowaway/art/sailor/00-03.png)](/examples/the-stowaway/art/sailor/00-03.png "art/sailor/00-03.png")
[![art/sailor/00-04.png](/examples/the-stowaway/art/sailor/00-04.png)](/examples/the-stowaway/art/sailor/00-04.png "art/sailor/00-04.png")
[![art/sailor/01-00.png](/examples/the-stowaway/art/sailor/01-00.png)](/examples/the-stowaway/art/sailor/01-00.png "art/sailor/01-00.png")
[![art/sailor/01-01.png](/examples/the-stowaway/art/sailor/01-01.png)](/examples/the-stowaway/art/sailor/01-01.png "art/sailor/01-01.png")
[![art/sailor/01-02.png](/examples/the-stowaway/art/sailor/01-02.png)](/examples/the-stowaway/art/sailor/01-02.png "art/sailor/01-02.png")
[![art/sailor/01-03.png](/examples/the-stowaway/art/sailor/01-03.png)](/examples/the-stowaway/art/sailor/01-03.png "art/sailor/01-03.png")
[![art/sailor/01-04.png](/examples/the-stowaway/art/sailor/01-04.png)](/examples/the-stowaway/art/sailor/01-04.png "art/sailor/01-04.png")
[![art/sailor/02-00.png](/examples/the-stowaway/art/sailor/02-00.png)](/examples/the-stowaway/art/sailor/02-00.png "art/sailor/02-00.png")
[![art/sailor/02-01.png](/examples/the-stowaway/art/sailor/02-01.png)](/examples/the-stowaway/art/sailor/02-01.png "art/sailor/02-01.png")
[![art/sailor/02-02.png](/examples/the-stowaway/art/sailor/02-02.png)](/examples/the-stowaway/art/sailor/02-02.png "art/sailor/02-02.png")
[![art/sailor/03-00.png](/examples/the-stowaway/art/sailor/03-00.png)](/examples/the-stowaway/art/sailor/03-00.png "art/sailor/03-00.png")
[![art/sailor/03-01.png](/examples/the-stowaway/art/sailor/03-01.png)](/examples/the-stowaway/art/sailor/03-01.png "art/sailor/03-01.png")
[![art/sailor/03-02.png](/examples/the-stowaway/art/sailor/03-02.png)](/examples/the-stowaway/art/sailor/03-02.png "art/sailor/03-02.png")

Generated from [Questive v0.4.0](https://github.com/questive-tools/questive/tree/v0.4.0/docs/examples/the-stowaway).
