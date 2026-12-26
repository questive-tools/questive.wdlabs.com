# The squall: a reaction the player cannot walk out of

A squall is coming in, and a gust of wind blows a sailor off his feet. He is pushed back, falls, gets up, and only then can the player walk him again. This example shows a scripted reaction: `ego.walk` and `ego.play` move and animate `ego` at the same time, inside `with ego.suspend_control`, which gives control back by itself. Meanwhile a gull flies to and fro overhead, with `walk_to` and `on walk_end`.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes, know areas from chapter 7, and know `on key` from [keyboard shortcuts](/examples/keyboard-shortcuts/). The sailor's walk is [the stowaway](/examples/the-stowaway/)'s, whose README explains `walk_from`. The beach is [the lighthouse keeper](/examples/lighthouse-keeper/)'s, and the cove is chapter 4's.

```sh
qvc squall.qv -o build
```

Press F4 for a gust, standing or walking, and facing each way. Press it again while the sailor is down, or hold an arrow key: neither does anything until he is up. The gull takes no notice. Then stand just to the left of the rock, turn left, and press F4: the rock stops him. Walk below the rock and off the right edge to the cove, and press F4 there until something happens.

## The game

```text
// The squall: gusts of wind blow a sailor off his feet, and he gets up by
// himself, while a gull flies to and fro. It uses the lighthouse keeper's
// beach and the tutorial's cove.

var $falls = 0;

object ego {
    location = beach;
    view = sailor_view;
    x = 80;
    y = 150;
}

picture beach_picture {
    file = "../lighthouse-keeper/art/beach.agp";
}

picture cove_picture {
    file = "../../tutorial/04-a-world-to-explore/art/cove.agp";
}

// Loops 0 to 3 are the sailor walking right, left, down and up. In loop 4
// he is blown over facing right, and in loop 5 facing left.
view sailor_view {
    directory = "art/sailor/";
    walk_from = 1;
}

// Loop 0 is the gull flying right, and loop 1 flying left.
view gull_view {
    directory = "art/gull/";
}

unmanaged object gull {
    view = gull_view;
}

area shore {
    // F4 is a gust of wind in the sailor's face. While it has him, another
    // does nothing.
    on key(F4) {
        if ego.has_control() {
            with ego.suspend_control {
                if ego.is_facing(west) {
                    ego.play(5, 2);
                    ego.walk(east, 8, 2);
                } else {
                    ego.play(4, 2);
                    ego.walk(west, 8, 2);
                }
            }
        }
    }

    // At each end of its patrol, in either room, the gull turns round.
    on walk_end(gull) {
        if gull.is_facing(east) {
            gull.walk_to(10, 30, 2);
        } else {
            gull.walk_to(140, 30, 2);
        }
    }

    // On the beach, the gust is all there is: nothing here gives control
    // back to the player.
    room beach {
        picture = beach_picture;
        east = cove;

        on enter {
            gull.show(50, 30);
            gull.walk_to(140, 30, 2);
            print("A squall is coming in. Press F4 for a gust of wind.");
        }
    }

    // In the cove, the game also does something when a gust has pushed the
    // sailor as far as it can, and when he is up again.
    room cove {
        picture = cove_picture;
        west = beach;

        on enter {
            gull.show(60, 30);
            gull.walk_to(140, 30, 2);
        }

        on walk_end(ego) {
            if ego.walk_blocked() {
                print("Thump! Something stops you.");
            }
        }

        on play_end(ego) {
            $falls += 1;
            if $falls == 3 {
                print("Three falls in the cove. Perhaps it is time to go home.");
            }
        }
    }
}
```

## The gust

The view has two loops more than a walking character needs. Loops 0 to 3 are the sailor's walk, and `ego` never shows loops 4 and 5 by walking, however many there are. They are for `ego.play`.

F4 starts two things, and neither waits for the other:

- `ego.play(4, 2);` shows loop 4 once, from its first cel to its last, each cel for 2 cycles of the game. Cel 0 is part of it: `walk_from = 1;` only says how the sailor walks.
- `ego.walk(west, 8, 2);` moves him 8 pixels to the left, 2 in each cycle. He faces right all the while, as a scripted walk does not turn him.

`with ego.suspend_control { ... }` keeps the player from moving the sailor. Its block runs at once, from start to end, but the hold it starts lasts until both the walk and the play have ended. Then the sailor shows his walking loop again, standing the way he faced, and the player has control. No code in the game does that, and there is nothing to forget: on the beach, the gust is the whole reaction.

Here the walk ends first, after 4 cycles, and the play goes on for about 2 more. If the walk were longer, the sailor would hold the play's last cel until it ended. Everything else goes on during the hold: the gull flies, and shortcuts still work. That is why F4 first tests `ego.has_control()`, which is false while the gust has him. Without the test, each press would start the fall again.

`ego.is_facing(west)` is about the way the player last walked the sailor. Facing up or down, he is blown to the left, like facing right.

## Walking into something

A scripted walk obeys what stops the player's walk: the rock, the boat and the sea. It ends there, blocked, and the reaction ends as usual once the play has. A walk never takes an exit, so a gust cannot blow the sailor out of the cove, although its left edge leads to the beach.

## When a walk or a play ends

A room or an area can have handlers for the ends of `ego`'s walk and play. They are not needed to give control back. The cove uses them for something else:

- `on walk_end(ego)` runs when a scripted walk has ended, and `ego.walk_blocked()` says whether something stopped it. At the cove's left edge the message appears in the middle of the fall, because the walk ends there while the play goes on.
- `on play_end(ego)` runs when the play has shown its last cel. The player does not have control yet, and the sailor is still getting up behind the message.

The beach has neither, so falls there are not counted. `ego.stop()`, which this game does not use, ends a walk and a play at once, without running their handlers.

## The gull's patrol

An unmanaged object can walk by itself. `gull.walk_to(140, 30, 2);` sends the gull to x 140, y 30, 2 pixels in each cycle. As with `ego.walk`, the statement only starts the walk, and the game goes on.

When the gull arrives, `on walk_end(gull)` runs, and starts the walk back. That is all a patrol is. The handler is in the area, so it serves both rooms, but each room shows the gull and starts its first walk: when a room is entered, no object is shown or walking.

The gull's view has a loop for each way it flies, 0 for right and 1 for left. The game turns it to match, and `gull.is_facing(east)` tells which way it last flew. All its cels are the same size, so its picture stays in place as the wings beat, and the patrol's ends are checked against the screen's edges when the game is compiled.

The patrol and the gust have nothing to do with each other. A walk of the gull never takes control from the player, and `with ego.suspend_control` does not wait for it. Messages stop the gull, as they stop everything.

Lines that stop `ego` would stop the gull too. There are none this high in either picture. If something did stop it, the walk would end there, `gull.walk_blocked()` would be true, and this handler would turn it round.

## Mistakes

A loop that none of `ego`'s views has is an error. With `ego.play(6, 2);`:

```text
error: no view `ego` can have has loop 6
  --> squall.qv:45:30
   |
45 |                     ego.play(6, 2);
   |                              ^
  = note: loops are numbered from 0, and its views have none past 5
```

If `ego` can have several views and only some of them have the loop, test `ego.has_loop(4)` before playing it. Otherwise the game stops with a message when `ego` has a view without it.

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

[questive-the-squall.zip](/examples/the-squall/questive-the-squall.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-squall/docs/examples/the-squall`.

[questive-the-squall-agi.zip](/examples/the-squall/questive-the-squall-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-squall-agi/squall` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [4. A World to Explore](/tutorial/04-a-world-to-explore/)
* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)
* [The stowaway: a standing pose outside the walk](/examples/the-stowaway/)

The files are:

* [art/frames.py](/examples/the-squall/art/frames.py)
* [squall.qv](/examples/the-squall/squall.qv)

[![art/gull/00-00.png](/examples/the-squall/art/gull/00-00.png)](/examples/the-squall/art/gull/00-00.png "art/gull/00-00.png")
[![art/gull/00-01.png](/examples/the-squall/art/gull/00-01.png)](/examples/the-squall/art/gull/00-01.png "art/gull/00-01.png")
[![art/gull/00-02.png](/examples/the-squall/art/gull/00-02.png)](/examples/the-squall/art/gull/00-02.png "art/gull/00-02.png")
[![art/gull/00-03.png](/examples/the-squall/art/gull/00-03.png)](/examples/the-squall/art/gull/00-03.png "art/gull/00-03.png")
[![art/gull/01-00.png](/examples/the-squall/art/gull/01-00.png)](/examples/the-squall/art/gull/01-00.png "art/gull/01-00.png")
[![art/gull/01-01.png](/examples/the-squall/art/gull/01-01.png)](/examples/the-squall/art/gull/01-01.png "art/gull/01-01.png")
[![art/gull/01-02.png](/examples/the-squall/art/gull/01-02.png)](/examples/the-squall/art/gull/01-02.png "art/gull/01-02.png")
[![art/gull/01-03.png](/examples/the-squall/art/gull/01-03.png)](/examples/the-squall/art/gull/01-03.png "art/gull/01-03.png")
[![art/sailor/00-00.png](/examples/the-squall/art/sailor/00-00.png)](/examples/the-squall/art/sailor/00-00.png "art/sailor/00-00.png")
[![art/sailor/00-01.png](/examples/the-squall/art/sailor/00-01.png)](/examples/the-squall/art/sailor/00-01.png "art/sailor/00-01.png")
[![art/sailor/00-02.png](/examples/the-squall/art/sailor/00-02.png)](/examples/the-squall/art/sailor/00-02.png "art/sailor/00-02.png")
[![art/sailor/00-03.png](/examples/the-squall/art/sailor/00-03.png)](/examples/the-squall/art/sailor/00-03.png "art/sailor/00-03.png")
[![art/sailor/00-04.png](/examples/the-squall/art/sailor/00-04.png)](/examples/the-squall/art/sailor/00-04.png "art/sailor/00-04.png")
[![art/sailor/01-00.png](/examples/the-squall/art/sailor/01-00.png)](/examples/the-squall/art/sailor/01-00.png "art/sailor/01-00.png")
[![art/sailor/01-01.png](/examples/the-squall/art/sailor/01-01.png)](/examples/the-squall/art/sailor/01-01.png "art/sailor/01-01.png")
[![art/sailor/01-02.png](/examples/the-squall/art/sailor/01-02.png)](/examples/the-squall/art/sailor/01-02.png "art/sailor/01-02.png")
[![art/sailor/01-03.png](/examples/the-squall/art/sailor/01-03.png)](/examples/the-squall/art/sailor/01-03.png "art/sailor/01-03.png")
[![art/sailor/01-04.png](/examples/the-squall/art/sailor/01-04.png)](/examples/the-squall/art/sailor/01-04.png "art/sailor/01-04.png")
[![art/sailor/02-00.png](/examples/the-squall/art/sailor/02-00.png)](/examples/the-squall/art/sailor/02-00.png "art/sailor/02-00.png")
[![art/sailor/02-01.png](/examples/the-squall/art/sailor/02-01.png)](/examples/the-squall/art/sailor/02-01.png "art/sailor/02-01.png")
[![art/sailor/02-02.png](/examples/the-squall/art/sailor/02-02.png)](/examples/the-squall/art/sailor/02-02.png "art/sailor/02-02.png")
[![art/sailor/03-00.png](/examples/the-squall/art/sailor/03-00.png)](/examples/the-squall/art/sailor/03-00.png "art/sailor/03-00.png")
[![art/sailor/03-01.png](/examples/the-squall/art/sailor/03-01.png)](/examples/the-squall/art/sailor/03-01.png "art/sailor/03-01.png")
[![art/sailor/03-02.png](/examples/the-squall/art/sailor/03-02.png)](/examples/the-squall/art/sailor/03-02.png "art/sailor/03-02.png")
[![art/sailor/04-00.png](/examples/the-squall/art/sailor/04-00.png)](/examples/the-squall/art/sailor/04-00.png "art/sailor/04-00.png")
[![art/sailor/04-01.png](/examples/the-squall/art/sailor/04-01.png)](/examples/the-squall/art/sailor/04-01.png "art/sailor/04-01.png")
[![art/sailor/04-02.png](/examples/the-squall/art/sailor/04-02.png)](/examples/the-squall/art/sailor/04-02.png "art/sailor/04-02.png")
[![art/sailor/04-03.png](/examples/the-squall/art/sailor/04-03.png)](/examples/the-squall/art/sailor/04-03.png "art/sailor/04-03.png")
[![art/sailor/05-00.png](/examples/the-squall/art/sailor/05-00.png)](/examples/the-squall/art/sailor/05-00.png "art/sailor/05-00.png")
[![art/sailor/05-01.png](/examples/the-squall/art/sailor/05-01.png)](/examples/the-squall/art/sailor/05-01.png "art/sailor/05-01.png")
[![art/sailor/05-02.png](/examples/the-squall/art/sailor/05-02.png)](/examples/the-squall/art/sailor/05-02.png "art/sailor/05-02.png")
[![art/sailor/05-03.png](/examples/the-squall/art/sailor/05-03.png)](/examples/the-squall/art/sailor/05-03.png "art/sailor/05-03.png")

Generated from [Questive v0.4.0](https://github.com/questive-tools/questive/tree/v0.4.0/docs/examples/the-squall).
