//// Convert each shape into a list of points called a RenderPath.

import shape.{type Path, type Point, Line}

/// One path as canvas.mjs setDrawing consumes it (field by field): the
/// polyline, stroke colour/width, and the start and end times (in tenths of a second)
/// between which the reveal runs — so the renderer's clock needs no shape
/// knowledge.
pub type RenderPath {
  RenderPath(
    points: List(Point),
    thickness: Float,
    color: String,
    start: Float,
    end: Float,
  )
}

// ── The canvas (canvas.mjs) ───────────────────────────────────────────────────

/// Replace the drawing being animated in the page's
/// `<canvas id="animation-canvas">` element. If that element doesn't appear within
/// about 10 seconds, this logs an error to the browser console. This keeps the
/// current time, so a drawing that replaces a finished one appears complete. To
/// animate it from the start, also call reset_clock.
@external(javascript, "./canvas.mjs", "setDrawing")
pub fn set_drawing(paths: List(RenderPath)) -> Nil

/// Set the animation's speed, as a multiple of its normal speed: 1.0 is normal and
/// is where it starts, 0.0 pauses, and a negative rate plays it backward.
/// Time stops at the start of the drawing and when its last path finishes, so
/// playing a finished drawing again takes a call to reset_clock.
@external(javascript, "./canvas.mjs", "setSpeed")
pub fn set_speed(rate: Float) -> Nil

/// Jump the animation back to its start, where the canvas is empty.
@external(javascript, "./canvas.mjs", "resetClock")
pub fn reset_clock() -> Nil

/// A game mark drawn in full each frame. `fill` paints the box between the
/// first two points; otherwise the points are stroked.
pub type Actor {
  Actor(points: List(Point), thickness: Float, color: String, fill: Bool)
}

/// Replace the game strokes (bar, coins, pen tip) drawn in full each frame.
@external(javascript, "./canvas.mjs", "setActors")
pub fn set_actors(paths: List(Actor)) -> Nil

/// How long a game run lasts, in tenths of a second. A negative value clears it
/// so the sketch clock stops when the last path finishes again.
@external(javascript, "./canvas.mjs", "setHorizon")
pub fn set_horizon(end: Float) -> Nil

/// While true, the canvas reports the clock through watch_clock.
@external(javascript, "./canvas.mjs", "setPlaying")
pub fn set_playing(on: Bool) -> Nil

@external(javascript, "./canvas.mjs", "holdClock")
pub fn hold_clock(hold: Bool) -> Nil

/// Freeze the run at `t` tenths of a second, where the pen tip touched the bar.
@external(javascript, "./canvas.mjs", "setClock")
pub fn set_clock(t: Float) -> Nil

/// Called with the clock, in tenths of a second, when it changes during a game.
@external(javascript, "./canvas.mjs", "watchClock")
pub fn watch_clock(on_clock: fn(Float) -> Nil) -> Nil

pub fn render_path(path: Path, color: String) -> RenderPath {
  case path.shape {
    Line(a, b) ->
      RenderPath([a, b], path.thickness, color, path.start, path.end)
  }
}
