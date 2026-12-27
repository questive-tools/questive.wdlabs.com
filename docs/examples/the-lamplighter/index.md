# The lamplighter: methods

You have a lantern, a torch and a candle on a windy shore. All three are lamps, and each lights in its own way. This example shows `method`, which gives a name to code that belongs to an object, so that several places can run it.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes, know verbs from [chapter 10](/tutorial/10-the-keepers-logbook/), and have seen traits in [the night watch](/examples/the-night-watch/). It uses [the lighthouse keeper](/examples/lighthouse-keeper/)'s frames and beach picture, through `..` in their paths, which are relative to the source file as always.

```sh
qvc lamplighter.qv -o build
```

Type `light lantern`, `light torch`, `light candle` and `snuff lantern`. Then `wait` for the wind, and press F6 to light everything at once.

## The game

```text
// The lamplighter: methods, which are code with a name that belongs to an
// object. It uses the lighthouse keeper's frames and beach picture.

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

// What every lamp does. The handlers only say when: the methods can be
// called by anything else too, and an object can replace one.
trait Lamp {
    var $lit = false;

    method light() {
        if $lit {
            print("It is burning already.");
        } else {
            $lit = true;
            print("It glows.");
        }
    }

    // Says nothing, so that whatever calls it can say what happened.
    method snuff() {
        $lit = false;
    }

    on light {
        self.light();
    }

    on snuff {
        if $lit {
            self.snuff();
            print("You put it out.");
        } else {
            print("It isn't burning.");
        }
    }
}

object lantern : Lamp {
    name = "a lantern";
    words = "lantern";
    location = ego;
}

// The torch does something first, and then what every lamp does.
object torch : Lamp {
    name = "a torch";
    words = "torch";
    location = ego;

    method light() {
        if !$lit {
            print("You strike a match.");
        }

        Lamp::light();
    }
}

// Nobody could light this one in the wind, so it does something else.
object candle : Lamp {
    name = "a candle";
    words = "candle";
    location = ego;

    method light() {
        print("The wind is too strong for a candle.");
    }
}

verb light {
    grammar = "light <held>";

    default {
        print("It doesn't burn.");
    }
}

verb snuff {
    grammar = "snuff <held>", "put out <held>";

    default {
        print("It isn't a lamp.");
    }
}

verb wait {
    grammar = "wait";

    default {
        print("Time passes.");
    }
}

room shore {
    picture = shore_picture;

    on enter {
        print("You have a lantern, a torch and a candle. Light them, snuff them, or wait.");
    }

    // A gust of wind. Each lamp goes out in its own way.
    on wait {
        if lantern.$lit || torch.$lit {
            lantern.snuff();
            torch.snuff();
            print("A gust of wind blows out every flame.");
        } else {
            default();
        }
    }

    // Everything at once, as if each had been typed.
    on key(F6) {
        lantern.light();
        torch.light();
        candle.light();
    }
}
```

## What to notice

- **`method light() { ... }`** in `Lamp` gives every lamp a method, which uses that lamp's own `$lit`. A method has no parameters, and returns nothing.
- **`self.light();`** in the trait's handler calls the method of whichever object the player named. For the torch, that is the torch's own.
- **`Lamp::light();`** calls the one that `Lamp` supplies, on the same object. So the torch adds to what a lamp does without repeating it. The candle does not call it, so it never burns.
- **`lantern.snuff();`** calls an object's method from anywhere: here, from a room, when the wind blows. The same method runs when the player types `snuff lantern`.
- **A handler cannot be called, and a method can.** That is why the handlers of `Lamp` do so little: what is worth using elsewhere, or replacing, is in a method.
- **`default();`** cannot be used in a method, which can run when no command was typed, as with F6. A handler can call it before or after a method.

A method cannot call itself, directly or through others. `qvc` copies its code to each place that calls it, so a long method called from many places makes a larger game.

## Install the compiler

You need the `qvc` compiler. These pages were made from version 0.5.0, which you can download:

* Windows: installer for [64-bit](https://github.com/questive-tools/questive/releases/download/v0.5.0/qvc-v0.5.0-x86_64-pc-windows-msvc-installer.exe) or [32-bit](https://github.com/questive-tools/questive/releases/download/v0.5.0/qvc-v0.5.0-i686-pc-windows-msvc-installer.exe)
* Debian and Ubuntu: package for [amd64](https://github.com/questive-tools/questive/releases/download/v0.5.0/questive_0.5.0-1_amd64.deb), [arm64](https://github.com/questive-tools/questive/releases/download/v0.5.0/questive_0.5.0-1_arm64.deb) or [i386](https://github.com/questive-tools/questive/releases/download/v0.5.0/questive_0.5.0-1_i386.deb)
* Other Linux: archive for [x86-64](https://github.com/questive-tools/questive/releases/download/v0.5.0/qvc-v0.5.0-x86_64-unknown-linux-gnu.tar.gz), [ARM64](https://github.com/questive-tools/questive/releases/download/v0.5.0/qvc-v0.5.0-aarch64-unknown-linux-gnu.tar.gz) or [32-bit x86](https://github.com/questive-tools/questive/releases/download/v0.5.0/qvc-v0.5.0-i686-unknown-linux-gnu.tar.gz); unpack it and put `qvc` on your `PATH`
* [Everything in this release](https://github.com/questive-tools/questive/releases/tag/v0.5.0)

On other systems, such as macOS, or to build it yourself, use [Rust](https://www.rust-lang.org/tools/install) and Git. This does not need a checkout of the Questive repository, and can be run from any directory:

```sh
cargo install --git https://github.com/questive-tools/questive --rev ee99de39ecf547362cf38eab6d89f076dca8d879 --locked
```

## Project files

[questive-the-lamplighter.zip](/examples/the-lamplighter/questive-the-lamplighter.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-lamplighter/docs/examples/the-lamplighter`.

[questive-the-lamplighter-agi.zip](/examples/the-lamplighter/questive-the-lamplighter-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-lamplighter-agi/lamplighter` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)

The files are:

* [lamplighter.qv](/examples/the-lamplighter/lamplighter.qv)

Generated from [Questive v0.5.0](https://github.com/questive-tools/questive/tree/v0.5.0/docs/examples/the-lamplighter).
