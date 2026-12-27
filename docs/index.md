# Questive

## An adventure game language for classic interpreters

**Questive** is a programming language and compiler for parser-driven
graphical adventure games, the kind where you walk a character around
the screen and type commands like `look at the fish`. It takes its
inspiration from Inform 6 and from Sierra's classic adventure games.

Instead of juggling interpreter variables, flags and resource numbers by
hand, you describe the rooms, objects, characters and grammar of your
game in `.qv` source files. The compiler, `qvc`, turns them into game
files that run on the original interpreters, including Sierra's DOS
interpreter on vintage PCs.

### Example

This is the game from chapter 2 of the
[tutorial](/tutorial/),
[A Room of Your Own](/tutorial/02-a-room-of-your-own/):
a beach with a picture and a message.

<pre class="sh_questive">// Chapter 2 of the tutorial: the first room of the island adventure.

object ego {
    location = beach;
}

picture beach_picture {
    file = "art/beach.agp";
}

room beach {
    picture = beach_picture;

    on enter {
        print("You are on a sandy beach on Gull Island. Above you, the old lighthouse stands on its headland.");
        quit();
    }
}
</pre>

Compiled with `qvc island.qv -o island`, it runs on Sierra's original AGI
interpreter, as in the screenshot at the top of this page.

### Status

Questive is in early development. There are
[early releases](https://github.com/questive-tools/questive/releases), and
the [tutorial](/tutorial/) and [examples](/examples/) say
[how to install](/tutorial/#before-you-start) the version they need. You can
also play and edit each game in its page, with nothing to install.

The compiler builds AGI 2 games with:

* rooms with pictures, which the player walks between, grouped into areas
* characters drawn in an AGI editor, or as PNG frames in a paint program
* variables and conditions, shown in messages
* objects to take, drop and list by typing commands
* something to happen when `ego` touches another character
* function keys which run the game's own code
* scripted movement and animation, for `ego` and other characters

A game can also declare typed commands of its own, each with a default
response. Objects, rooms and areas can respond in their own way, such as to
`look at the fish` above.

The games run in ScummVM and on Sierra's original DOS interpreter. Simple
ones have been run on an XT-class PC.

The language syntax and command-line interface are not stable yet. More
information will be posted here as the compiler matures.

### Plans

* **AGI 2** is the first target.
* **AGI 3** and other compatible platforms are planned next.
* **SCI0** is a possibility for the longer term.

Questive is about typed commands. Point-and-click adventure authoring is
outside its scope.

### Source

Questive is written in Rust and developed in the open at
[github.com/questive-tools](https://github.com/questive-tools) under the
MIT license. The [design document](https://github.com/questive-tools/questive/blob/main/docs/DESIGN.md)
describes the project's goals and roadmap.
