# Questive examples

Small, complete games which each show one thing. They stand on their own, but assume that you can build and play a game as the [tutorial](/tutorial/) describes.

* [Keyboard shortcuts](/examples/keyboard-shortcuts/): On the lighthouse keeper's island, F6 changes who the player is, the keeper, a gull or a crab, wherever the player is, and F8 changes something about the place the player is in. This example shows on key, which runs a room's or an area's own code when the player presses a function key, without typing a command and without stopping ego.
* [Postcards from the island](/examples/postcards/): The lighthouse keeper's island, seen as four postcards: the beach, the cove, the mouth of the caves and the pool inside them, each a room with a picture of its own. F2 shows the next one, and the keeper stays where he stands, as if he had stepped into the next picture. This example shows ego.move\_to, which moves the player to a room without walking off an edge, from a key or from taking an object.
* [The crab: something that knocks the player over](/examples/the-crab/): A crab scuttles to and fro across the beach. If it touches the sailor, he falls over, away from it, and gets up by himself. This example shows on touch, which runs when ego and another object begin to touch.
* [The gull's feather: changing ego's view](/examples/the-gulls-feather/): The lighthouse keeper finds a gull's feather on the shore, and while he carries it, he is a gull. This example shows ego.set\_view, which gives ego another view as the game runs, both at once in an object's handler and as a room is drawn.
* [The keeper's chest: verbs of your own](/examples/the-keepers-chest/): An old chest lies on the shore, and the player can look at it, and try to unlock it. This example shows verb, which adds commands to a game beyond the built-in take, drop and inventory.
* [The lighthouse keeper: views drawn as PNG frames](/examples/lighthouse-keeper/): This example is a single room whose characters are drawn as PNG images, one file per frame, rather than in an AGI view editor. qvc reads the frames, checks them and builds the AGI views itself. It shows the workflow for an artist who draws in an ordinary paint program, such as Aseprite, GIMP or Krita.
* [The squall: a reaction the player cannot walk out of](/examples/the-squall/): A squall is coming in, and a gust of wind blows a sailor off his feet. He is pushed back, falls, gets up, and only then can the player walk him again. This example shows a scripted reaction: ego.walk and ego.play move and animate ego at the same time, inside with ego.suspend\_control, which gives control back by itself. Meanwhile a gull flies to and fro overhead, with walk\_to and on walk\_end.
* [The stowaway: a standing pose outside the walk](/examples/the-stowaway/): A sailor slips ashore. He walks with a swing of his arms, stands with his hands on his hips, and hides in a barrel. This example shows walk\_from, which keeps the pose ego stands in out of its walk.

---

[Source on GitHub](https://github.com/questive-tools/questive/tree/v0.4.0/docs/examples)
