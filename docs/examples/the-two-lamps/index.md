# The two lamps: objects with state of their own

A lantern and a torch, each of which can be lit, and a wind that puts them both out. This example shows variables declared in objects: each object has its own, and the rest of the game uses them through the object's name.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes, and know verbs from [chapter 10](/tutorial/10-the-keepers-logbook/). It uses [the lighthouse keeper](/examples/lighthouse-keeper/)'s frames and beach picture, through `..` in their paths, which are relative to the source file as always.

```sh
qvc lamps.qv -o build
```

Type `light torch`, `light lantern`, and `light torch` again. Then `wait` for the wind, and `look`. The lantern has oil for three lightings, and `fill lantern` fills it.

## The game

```text
// The two lamps: objects with state of their own, and how the rest of the
// game uses it. It uses the lighthouse keeper's frames and beach picture.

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

// Each lamp has a $lit of its own, so lighting one leaves the other alone.
object lantern {
    name = "a lantern";
    words = "lantern";
    location = ego;

    // A let never changes, and takes no room in the game.
    let $full = 3;

    var $lit = false;
    var $oil = $full;

    on light {
        if $lit {
            print("It is burning already.");
        } else if $oil == 0 {
            print("There is no oil left.");
        } else {
            $lit = true;
            $oil -= 1;
            print("The lantern glows. It has oil for $oil more.");
        }
    }

    on fill {
        $oil = $full;
        print("You fill the lantern.");
    }
}

object torch {
    name = "a torch";
    words = "torch";
    location = ego;

    var $lit = false;

    on light {
        // Another object's variable is used through its name.
        if $lit {
            print("It is burning already.");
        } else if lantern.$lit {
            $lit = true;
            print("You light the torch from the lantern.");
        } else {
            print("You have nothing to light it from.");
        }
    }
}

verb light {
    grammar = "light <held>";

    default {
        print("It doesn't burn.");
    }
}

verb fill {
    grammar = "fill <held>";

    default {
        print("It doesn't hold oil.");
    }
}

verb wait {
    grammar = "wait";

    default {
        print("Time passes.");
    }
}

verb look {
    grammar = "look";

    default {
        // In a message, a copy: a string can only show a plain name.
        let $oil = lantern.$oil;

        if lantern.$lit && torch.$lit {
            print("Two flames light the shore.");
        } else if lantern.$lit || torch.$lit {
            print("One flame flickers in the dusk.");
        } else {
            print("It is getting dark. The lantern has oil for $oil.");
        }
    }
}

room shore {
    picture = shore_picture;

    on enter {
        print("Try light torch, light lantern, look, wait or fill lantern.");
    }

    // Anything can change an object's variables.
    on wait {
        if lantern.$lit || torch.$lit {
            lantern.$lit = false;
            torch.$lit = false;
            print("A gust of wind blows out every flame.");
        } else {
            default();
        }
    }
}
```

## What to notice

- **Each object has its own.** `lantern` and `torch` both declare `$lit`, and they are two variables. Lighting one leaves the other as it was.
- **An object's handlers use its variables by their plain names,** from their declarations onwards. They come before a global variable of the same name.
- **Everything else names the object,** as in `lantern.$lit`, which can be tested and assigned like any other variable. In a string, copy it to a `let` first, as `look` does with `$oil`.
- **They last for the whole game,** wherever the object and `ego` are. Saving and restoring keeps them, and restarting sets them to their first values again.
- **A first value must be known when the game is compiled.** It can be a literal, or worked out from `let` bindings, as `$oil` is from `$full`. It cannot come from a `var`, or from asking where something is.
- **Managed and unmanaged objects can have them.** `ego` cannot: use a global variable for what the player's character is like.

A `let` takes no room in the finished game, and neither does a `var` that nothing uses. Each other `var` takes one of the game's 256 variables if it is an integer, or 256 flags if it is a boolean, as global ones do. [The AGI backend](https://github.com/questive-tools/questive/blob/v0.6.0/docs/agi-backend.md#bindings) says how many are left for a game.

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

[questive-the-two-lamps.zip](/examples/the-two-lamps/questive-the-two-lamps.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-two-lamps/docs/examples/the-two-lamps`.

[questive-the-two-lamps-agi.zip](/examples/the-two-lamps/questive-the-two-lamps-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-two-lamps-agi/lamps` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)

The files are:

* [lamps.qv](/examples/the-two-lamps/lamps.qv)

Generated from [Questive v0.6.0](https://github.com/questive-tools/questive/tree/v0.6.0/docs/examples/the-two-lamps).
