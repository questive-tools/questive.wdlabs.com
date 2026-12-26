# 4. A World to Explore

This chapter gives the island a second room: the cove east of the beach, under the headland. Walk `ego` off the right of the beach and you are in the cove; walk it off the left of the cove and you are back on the beach.

Target: AGI 2.

## The game

[`island.qv`](/tutorial/04-a-world-to-explore/island.qv):

```text
// Chapter 4 of the tutorial: a second room, the cove east of the beach.

object ego {
    location = beach;
    view = ego_view;
    x = 80;
    y = 140;
}

picture beach_picture {
    file = "art/beach.agp";
}

picture cove_picture {
    file = "art/cove.agp";
}

view ego_view {
    file = "art/ego.agv";
}

room beach {
    picture = beach_picture;
    east = cove;

    on enter {
        print("You are on a sandy beach on Gull Island. Above you, the old lighthouse stands on its headland.");
    }
}

room cove {
    picture = cove_picture;
    west = beach;

    on enter {
        print("You are in a sheltered cove below the headland. Steps climb the cliff, and a rock pool lies in the sand.");
    }
}
```

## What's new

Compared with chapter 3, the game declares a second picture and a second room, and each room gains an exit.

`east = cove;` in the beach says that walking off the beach's east edge takes `ego` to the cove, and `west = beach;` in the cove leads back. A room can have an exit in each of four directions, `north`, `south`, `east` and `west`, each naming a room, and every exit is optional. At an edge with no exit, `ego` just stops. Exits only go one way: the cove's `west` is what brings `ego` back, not the beach's `east`. An exit can even name its own room, so that walking off one edge brings `ego` back in at the other.

The directions are the edges of the screen: `east` is the right edge and `west` the left. `south` is the bottom, nearest the player, and `north` the far edge. On AGI, that is the horizon, the line `ego` cannot walk above, so `ego` leaves north by walking up the screen as far as it can.

`ego` arrives at the opposite edge of the new room, at the same height: leave the beach by the east edge low on the sand, and you come into the cove by its west edge, just as low. `x` and `y` say where `ego` stands only when the game starts.

The player takes an exit by walking `ego` through it, so exits need `ego` to have a view. Without one they are still allowed, but `qvc` warns that the player cannot walk through them.

Every time `ego` enters a room, the room's picture is shown, `ego` is drawn over it, and the room's `on enter` handler runs, so walking back to the beach describes it again.

## The cove

[`art/cove.agp`](/tutorial/04-a-world-to-explore/art/cove.agp) is the cove, drawn by [`art/cove.py`](/tutorial/04-a-world-to-explore/art/cove.py) in the same way as the beach. It continues the headland from the right of the beach picture: a grey cliff below its grass, with steps cut into it, above a strip of sand with a rock pool. Regenerate it, and preview it and its priority screen, with Python 3:

```sh
python3 art/cove.py --preview cove.png --priority priority.png
```

Block lines along the foot of the cliff and around the pool keep `ego` on the sand and out of the water. [`art/beach.agp`](/tutorial/04-a-world-to-explore/art/beach.agp) and [`art/ego.agv`](/tutorial/04-a-world-to-explore/art/ego.agv), with their scripts, are unchanged from chapter 3.

## Build it

From the root of the repository:

```sh
cd docs/tutorial/04-a-world-to-explore
qvc island.qv -o island
```

There are now three logics, one for the game and one for each room, and two pictures.

## Play it

Run the directory in ScummVM:

```sh
scummvm -p island agi-fanmade
```

or copy the interpreter files of an AGI 2 game you own into `island` and run `SIERRA.COM`, as [chapter 1](/tutorial/01-hello-world/#play-it) describes.

## What happens

The beach appears as in chapter 3. Press Enter to close the message, then walk `ego` down below the rock and right, off the edge of the screen. The cove appears with `ego` at its left edge, and its message. Walk around the pool, and back off the left edge, and you are on the beach again, at its right edge, with its message.

Walking off the top, bottom or the beach's left edge does nothing: those edges have no exits, so `ego` stops there. Press Alt+Z to leave.

## Mistakes

An exit must name a room. Point the beach's exit at the cove's picture instead, with `east = cove_picture;`:

```text
error: `east` must name a room
  --> island.qv:24:12
   |
24 |     east = cove_picture;
   |            ^^^^^^^^^^^^ `cove_picture` is a picture
note: declared here
  --> island.qv:14:9
   |
14 | picture cove_picture {
   |         ^^^^^^^^^^^^
  = note: `east` names the room `ego` goes to when it walks off the room's east edge
```

Naming a room that does not exist, setting `east` twice in one room, or an exit in a direction other than the four, such as `up = cove;`, are errors too.

## Exercises

1. Remove `west = beach;` from the cove. What happens when `ego` walks off its left edge?
2. Add a room west of the beach, without a picture, with an exit back east, and give the beach `west` to it. What does the new room look like, and where does `ego` arrive in each room?
3. Give the beach `west = beach;`. What happens when `ego` walks off the beach's left edge, and does the message appear again?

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

[questive-04-a-world-to-explore.zip](/tutorial/04-a-world-to-explore/questive-04-a-world-to-explore.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-04-a-world-to-explore/docs/tutorial/04-a-world-to-explore`.

[questive-04-a-world-to-explore-agi.zip](/tutorial/04-a-world-to-explore/questive-04-a-world-to-explore-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-04-a-world-to-explore-agi/island` to [ScummVM](https://www.scummvm.org/).

The files are:

* [art/beach.agp](/tutorial/04-a-world-to-explore/art/beach.agp)
* [art/beach.py](/tutorial/04-a-world-to-explore/art/beach.py)
* [art/cove.agp](/tutorial/04-a-world-to-explore/art/cove.agp)
* [art/cove.py](/tutorial/04-a-world-to-explore/art/cove.py)
* [art/ego.agv](/tutorial/04-a-world-to-explore/art/ego.agv)
* [art/ego.py](/tutorial/04-a-world-to-explore/art/ego.py)
* [island.qv](/tutorial/04-a-world-to-explore/island.qv)

Generated from [Questive v0.4.0](https://github.com/questive-tools/questive/tree/v0.4.0/docs/tutorial/04-a-world-to-explore).
