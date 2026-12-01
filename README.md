# Animator

Made by Raymond Mak for the CS61A Fa26 final project.

A small drawing app. You write a `draw` function, and the canvas plays the lines it returns. Times in that function are tenths of a second. The box is 1000 units wide, centered on the origin, with +x to the right and +y down.

Live site: https://raymondymmak.github.io/animator/

To run locally:

```sh
gleam dev
```

Then open http://localhost:8000.

## Game

Play, at the top right of the canvas, switches from the sketch to a game. Sketch switches back. The lines from `draw` are the pen. Only the tip collects coins or hits a bar. Ink that is already drawn does not collide, so a bar can cross an old line. One pen draws the paths in order of start time. A path that starts away from the previous endpoint still moves the pen across that gap.

Coins are filled squares. A run clears when every coin is collected and every path has finished. A hit freezes the clock and shows the time in seconds.

The first levels teach one idea each: touch a coin, collect two with one line, wait for a bar to leave, finish before it comes back, and go around a bar that never moves. Column, pincer, and circuit are harder. Each level has a one-line hint. Cleared levels stay marked in this browser, and Next replays the following level with the same drawing. A solution for each level is in the library under `solve_` plus the level name.
