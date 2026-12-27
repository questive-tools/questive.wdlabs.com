# The night watch: objects with traits

The keeper has a lantern, a torch and a whistle. The first two are lamps, and all three are part of the kit. This example shows `trait`, which says once what several objects have in common.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes, know verbs from [chapter 10](/tutorial/10-the-keepers-logbook/), and have seen variables in objects in [the two lamps](/examples/the-two-lamps/). It uses [the lighthouse keeper](/examples/lighthouse-keeper/)'s frames and beach picture, through `..` in their paths, which are relative to the source file as always.

```sh
qvc watch.qv -o build
```

Type `light lantern`, `light torch`, `wait`, and `light torch` again. Then `examine` each thing, and `leave torch`.

## The game

```text
// The night watch: traits, which give several objects the same properties,
// variables and behaviour. It uses the lighthouse keeper's frames and beach
// picture.

object ego {
    location = shore;
    view = keeper_view;
    x = 80;
    y = 140;
}

picture shore_picture {
    file = "../lighthouse-keeper/art/beach.agp";
}

// Four loops: right, left, down and up.
view keeper_view {
    directory = "../lighthouse-keeper/art/keeper/";
}

// What the keeper starts with. A trait is not in the game itself: it is what
// the objects that have it have in common.
trait Kit {
    location = ego;

    on examine {
        print("It is part of the keeper's kit.");
    }
}

// Every lamp is part of the kit, and has a $lit and an $oil of its own.
trait Lamp : Kit {
    var $lit = false;
    var $oil = 2;

    on light {
        if $lit {
            print("It is burning already.");
        } else if $oil == 0 {
            print("It has burnt out.");
        } else {
            $lit = true;
            $oil -= 1;
            print("It glows.");
        }
    }

    // self is whichever object this is for.
    on leave {
        self.move_to(shore);
        print("You set it down in the sand.");
    }
}

// This one needs only its names.
object lantern : Lamp {
    name = "a lantern";
    words = "lantern";
}

// This one is burning when the game starts, and has its own on examine,
// which replaces the one from Kit.
object torch : Lamp {
    name = "a torch";
    words = "torch";
    $lit = true;

    on examine {
        if $lit {
            print("It crackles.");
        } else {
            print("It smells of pitch.");
        }
    }
}

// Part of the kit, but no lamp.
object whistle : Kit {
    name = "a whistle";
    words = "whistle";
}

verb examine {
    grammar = "examine <object>", "look at <object>";

    default {
        print("You see nothing special about it.");
    }
}

verb light {
    grammar = "light <held>";

    default {
        print("It doesn't burn.");
    }
}

verb leave {
    grammar = "leave <held>";

    default {
        print("Better keep it.");
    }
}

verb wait {
    grammar = "wait";

    default {
        if lantern.$lit || torch.$lit {
            lantern.$lit = false;
            torch.$lit = false;
            print("A gust of wind blows out every flame.");
        } else {
            print("The night is dark.");
        }
    }
}

room shore {
    picture = shore_picture;

    on enter {
        print("Try examine, light and leave with the lantern, torch or whistle, and wait.");
    }
}
```

## What to notice

- **`object lantern : Lamp`** gives the lantern everything in `Lamp`: a `$lit` and an `$oil` of its own, and the `on light` and `on leave` handlers. `Lamp` has `Kit`, so the lantern has its `location` and `on examine` too.
- **A trait is not in the game.** It has no place in the world, and one that no object has adds nothing to the finished game. It is still checked.
- **An object's own part replaces its traits'.** The torch's `on examine` is used instead of the one in `Kit`. A trait's replaces those of the traits it has in the same way.
- **`$lit = true;`,** without `var`, starts the torch's `$lit` with another value than `Lamp` gives. Lighting a lamp, or the wind, changes it as usual.
- **`self`** is the object a handler is for, so one `on leave` moves whichever lamp the player names. Inside the handler, `$lit` and `$oil` are that object's.
- **Nothing depends on the order of a list.** An object can have several traits, as in `object NAME : Lamp, Fragile`. If two of them have the same handler, or give a property different values, `qvc` says so, and the object settles it by having its own.

Managed and unmanaged objects can have traits, but an unmanaged one cannot have a trait that gives it something it cannot have, such as a `location` or a handler. `ego`, rooms and areas cannot have traits yet.

## Install the compiler

You need the `qvc` compiler. These pages were made from version 0.6.0, which you can download:

* Windows: installer for [64-bit](https://github.com/questive-tools/questive/releases/download/v0.6.0/qvc-v0.6.0-x86_64-pc-windows-msvc-installer.exe) or [32-bit](https://github.com/questive-tools/questive/releases/download/v0.6.0/qvc-v0.6.0-i686-pc-windows-msvc-installer.exe)
* Debian and Ubuntu: package for [amd64](https://github.com/questive-tools/questive/releases/download/v0.6.0/questive_0.6.0-1_amd64.deb), [arm64](https://github.com/questive-tools/questive/releases/download/v0.6.0/questive_0.6.0-1_arm64.deb) or [i386](https://github.com/questive-tools/questive/releases/download/v0.6.0/questive_0.6.0-1_i386.deb)
* Other Linux: archive for [x86-64](https://github.com/questive-tools/questive/releases/download/v0.6.0/qvc-v0.6.0-x86_64-unknown-linux-gnu.tar.gz), [ARM64](https://github.com/questive-tools/questive/releases/download/v0.6.0/qvc-v0.6.0-aarch64-unknown-linux-gnu.tar.gz) or [32-bit x86](https://github.com/questive-tools/questive/releases/download/v0.6.0/qvc-v0.6.0-i686-unknown-linux-gnu.tar.gz); unpack it and put `qvc` on your `PATH`
* [Everything in this release](https://github.com/questive-tools/questive/releases/tag/v0.6.0)

On other systems, such as macOS, or to build it yourself, use [Rust](https://www.rust-lang.org/tools/install) and Git. This does not need a checkout of the Questive repository, and can be run from any directory:

```sh
cargo install --git https://github.com/questive-tools/questive --rev 9f867b5d48a0cea7c283176f2914695dc2d1d7f2 --locked
```

## Project files

[questive-the-night-watch.zip](/examples/the-night-watch/questive-the-night-watch.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-night-watch/docs/examples/the-night-watch`.

[questive-the-night-watch-agi.zip](/examples/the-night-watch/questive-the-night-watch-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-night-watch-agi/watch` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)

The files are:

* [watch.qv](/examples/the-night-watch/watch.qv)

Generated from [Questive v0.6.0](https://github.com/questive-tools/questive/tree/v0.6.0/docs/examples/the-night-watch).
