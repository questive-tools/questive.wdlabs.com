# The lighthouse stores: properties for objects to fill in

A chest and a locker stand on the shore, each with a lock, a key that fits it, and something inside. Both get all of their behaviour from one trait. This example shows `property`, which lets a trait say what each object has to supply.

It stands on its own, outside [the tutorial](/tutorial/), and assumes you can build and play a game as chapter 1 describes, know verbs from [chapter 10](/tutorial/10-the-keepers-logbook/), and have seen traits in [the night watch](/examples/the-night-watch/). It uses [the lighthouse keeper](/examples/lighthouse-keeper/)'s frames and beach picture, through `..` in their paths, which are relative to the source file as always.

```sh
qvc stores.qv -o build
```

Type `examine chest`, `unlock chest with iron`, `unlock chest with brass` and `empty chest`. Then open the locker, which takes more than one try.

## The game

```text
// The lighthouse stores: a trait whose properties each object fills in. It
// uses the lighthouse keeper's frames and beach picture.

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

// Something with a lock, and one thing inside. What differs from one to the
// next is a property, which has a type, and may have a value for the objects
// that give none.
trait Lockable {
    property key : object;
    property contents : object;
    property locked_text : string = "It is locked.";
    property turns : integer = 1;

    // How often the key has still to be turned.
    var $turns = self.turns;

    on examine {
        if $turns > 0 {
            print(self.locked_text);
        } else if self.contents.is_nowhere() {
            print("It is unlocked, and there is something inside.");
        } else {
            print("It is empty.");
        }
    }

    // Only the right key fits. Any other gets the verb's default.
    on unlock(self.key) {
        if $turns == 0 {
            print("It is unlocked already.");
        } else {
            $turns -= 1;

            if $turns == 0 {
                print("The lock clicks open.");
            } else {
                print("The key turns a little, and sticks.");
            }
        }
    }

    on empty {
        if $turns > 0 {
            print(self.locked_text);
        } else if self.contents.is_nowhere() {
            self.contents.move_to(ego);
            print("You take out what is inside.");
        } else {
            print("It is empty.");
        }
    }
}

object chest : Lockable {
    words = "chest";
    location = shore;
    key = brass_key;
    contents = spyglass;
}

// The locker is rusty, so it has values of its own for the other two.
object locker : Lockable {
    words = "locker";
    location = shore;
    key = iron_key;
    contents = flare;
    locked_text = "It is locked, and orange with rust.";
    turns = 3;
}

object brass_key {
    name = "a brass key";
    words = "brass";
    location = ego;
}

object iron_key {
    name = "an iron key";
    words = "iron";
    location = ego;
}

// These are nowhere until they are taken out.
object spyglass {
    name = "a spyglass";
    words = "spyglass";
}

object flare {
    name = "a flare";
    words = "flare";
}

verb examine {
    grammar = "examine <object>", "look at <object>";

    default {
        print("You see nothing special about it.");
    }
}

verb unlock {
    grammar = "unlock <object> with <held>";

    default {
        print("That doesn't fit.");
    }
}

verb empty {
    grammar = "empty <object>";

    default {
        print("There is nothing in it.");
    }
}

room shore {
    picture = shore_picture;

    on enter {
        print("A chest and a locker stand here. You have a brass key and an iron key.");
    }
}
```

## What to notice

- **`property key : object;`** in `Lockable` says that each lockable object has a `key`, which is an object. The chest gives its value with `key = brass_key;`, as it gives its `words`. Leave it out, and `qvc` says that the chest has no value for `key`.
- **`property locked_text : string = "It is locked.";`** has a value already, so the chest need not give one. The locker does.
- **The types** are `object`, `room`, `view`, `string` and `integer`. A value of another type is an error where it is written.
- **`self.locked_text`** is the value, wherever that kind of value can be written: a string to print, an object to move, or the first value of a variable. With `self.`, it cannot be mistaken for an object called `locked_text`.
- **`on unlock(self.key)`** responds to the brass key for the chest and to the iron key for the locker. With any other object, the verb's `default` runs.
- **A property never changes** as the game runs, and takes no variable. `$turns` changes, so it is a variable, and `turns` only says where it starts.

Only a trait can declare a property. An object can write the value where it is needed.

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

[questive-the-lighthouse-stores.zip](/examples/the-lighthouse-stores/questive-the-lighthouse-stores.zip) has everything needed to build this game, in the same directories as the Questive repository. Run the commands on this page from `questive-the-lighthouse-stores/docs/examples/the-lighthouse-stores`.

[questive-the-lighthouse-stores-agi.zip](/examples/the-lighthouse-stores/questive-the-lighthouse-stores-agi.zip) has the compiled game, to play without installing the compiler. Unpack it, and add `questive-the-lighthouse-stores-agi/stores` to [ScummVM](https://www.scummvm.org/).

The game uses files from these, which are in the download too:

* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/)

The files are:

* [stores.qv](/examples/the-lighthouse-stores/stores.qv)

Generated from [Questive v0.5.0](https://github.com/questive-tools/questive/tree/v0.5.0/docs/examples/the-lighthouse-stores).
