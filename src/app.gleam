//// Animator -- an application for program-generated drawings.

import builtins
import data
import drawing
import editor
import errors
import game
import gleam/float
import gleam/int
import gleam/list
import gleam/result
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import render
import shape.{type Path, Point}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://raymondymmak.github.io/animator/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = True

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url =
  "https://drive.google.com/file/d/1GKrYSjv43QjAitFoOizVxh-XI3RONqfP/view?usp=sharing"

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = True

const default_code =
  "fn draw(shape_slider: Int) -> List(Path) {\n  [Path(Line(Point(0, 0), Point(shape_slider, shape_slider)), 0, 10, 2)]\n}\n"

// ── Model ──────────────────────────────────────────────────────────────────────

pub type Model {
  Model(
    // The code in the editor.
    source: String,
    // Name and source of every drawing in the function library.
    library: List(#(String, String)),
    // Name of the drawing selected in the function library.
    drawing: String,
    // Remounts the library <select> after a cancelled "＋ new" prompt.
    menu_key: Int,
    // Whether the code editor is shown.
    code_open: Bool,
    output: String,
    // Playback rate as the speed slider reports it. 1 is normal speed.
    speed: String,
    // The shape_slider argument passed to draw, in [0, 100].
    shape: Int,
    // True while the canvas is showing the game instead of the sketch.
    playing: Bool,
    // Which level is selected while playing.
    level: Int,
    // Lines from the last successful evaluation of the editor.
    paths: List(Path),
    score: Int,
    status: game.Status,
    // Clock time of the hit, in tenths of a second. Unused unless status is Hit.
    hit_at: Float,
    // Level names cleared in this browser.
    cleared: List(String),
  )
}

pub type Msg {
  SetCode(String)

  // Layout controls
  ToggleCode

  // Load the named drawing from the function library into the editor.
  // data.new_drawing starts the create-new flow instead.
  SelectDrawing(String)

  // The speed slider's current value, a multiple of normal speed.
  SetSpeed(String)

  // Jump the animation back to an empty canvas.
  ResetClock

  // The shape slider's current value, passed to draw as shape_slider.
  SetShape(String)

  // Switch the canvas between the sketch and the game.
  TogglePlay

  // Choose a level while the game is showing.
  SelectLevel(String)

  // Restart the clock on the next level, keeping the same drawing.
  NextLevel

  // The game clock, in tenths of a second.
  Tick(Float)
}

// ── Init ───────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let library = data.load_library()
  let #(drawing, source) = starting_drawing(library)
  #(
    Model(
      source: "",
      library: library,
      drawing: drawing,
      menu_key: 0,
      code_open: True,
      output: "",
      speed: "1",
      shape: 0,
      playing: False,
      level: 0,
      paths: [],
      score: 0,
      status: game.Playing,
      hit_at: -1.0,
      cleared: data.load_cleared(),
    ),
    // Effects that happen automatically at the start go here.
    effect.batch([
      editor.mount(source, SetCode),
      effect.from(fn(dispatch) { dispatch(SetCode(source)) }),
      effect.from(fn(dispatch) {
        render.watch_clock(fn(t) { dispatch(Tick(t)) })
      }),
    ]),
  )
}

// Prefer the drawing that was open last time; otherwise the first library entry.
fn starting_drawing(library: List(#(String, String))) -> #(String, String) {
  case data.load_selected() {
    Ok(name) ->
      case list.key_find(library, name) {
        Ok(source) -> #(name, source)
        Error(Nil) -> first_drawing(library)
      }
    Error(Nil) -> first_drawing(library)
  }
}

fn first_drawing(library: List(#(String, String))) -> #(String, String) {
  case library {
    [#(name, code), ..] -> #(name, code)
    [] -> #("", default_code)
  }
}

fn parse_rate(text: String) -> Result(Float, Nil) {
  case float.parse(text) {
    Ok(rate) -> Ok(rate)
    Error(Nil) ->
      case int.parse(text) {
        Ok(n) -> Ok(int.to_float(n))
        Error(Nil) -> Error(Nil)
      }
  }
}

// Parse and evaluate a draw function at the given shape-slider value, returning
// the rendered paths on success, or a human-readable message on failure.
fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      // Convert Error(EvalError) to Error(String) with a useful error message.
      |> result.map_error(errors.error_message)
  }
}

// ── Update ─────────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleCode -> #(Model(..model, code_open: !model.code_open), effect.none())

    // Create a new drawing, or replace the editor and canvas with a library entry.
    SelectDrawing(name) ->
      case name == data.new_drawing {
        True -> create_drawing(model)
        False -> open_drawing(model, name)
      }

    // set_speed takes a multiple of normal speed: 1.0 is normal, 0 pauses,
    // and a negative rate plays the drawing backward.
    // Range endpoints often arrive as "-2" / "3"; float.parse needs a decimal,
    // so fall back to int.parse for those.
    SetSpeed(text) ->
      case parse_rate(text) {
        Ok(rate) -> #(
          Model(..model, speed: text),
          effect.from(fn(_) { render.set_speed(rate) }),
        )
        Error(Nil) -> #(model, effect.none())
      }

    ResetClock -> #(
      Model(..model, score: 0, status: game.Playing, hit_at: -1.0),
      effect.from(fn(_) { render.reset_clock() }),
    )

    // After each keystroke in the editor, evaluate user code and report errors.
    SetCode(text) -> show_drawing(model, model.shape, text)

    // Dragging the shape slider redraws at the new value and keeps the clock,
    // so a finished drawing shows the new shape complete.
    SetShape(text) ->
      case int.parse(text) {
        Ok(shape) -> show_drawing(model, shape, model.source)
        Error(_) -> #(model, effect.none())
      }

    TogglePlay ->
      case model.playing {
        True -> #(
          Model(
            ..model,
            playing: False,
            score: 0,
            status: game.Playing,
            hit_at: -1.0,
          ),
          effect.from(fn(_) {
            render.set_playing(False)
            render.set_horizon(-1.0)
            render.set_actors([])
            paint_paths(model.paths)
          }),
        )
        False -> begin_level(model, model.level)
      }

    SelectLevel(text) ->
      case int.parse(text) {
        Error(_) -> #(model, effect.none())
        Ok(index) -> begin_level(model, index)
      }

    NextLevel ->
      case model.level + 1 < list.length(game.names()) {
        True -> begin_level(model, model.level + 1)
        False -> #(model, effect.none())
      }

    Tick(t) ->
      case model.playing {
        False -> #(model, effect.none())
        True -> step_game(model, t)
      }
  }
}

// Restart the clock on `index` and show the game. The drawing stays as it is.
fn begin_level(model: Model, index: Int) -> #(Model, Effect(Msg)) {
  let level = game.pick(index)
  #(
    Model(
      ..model,
      playing: True,
      level: index,
      score: 0,
      status: game.Playing,
      hit_at: -1.0,
    ),
    effect.from(fn(_) {
      render.set_playing(True)
      render.set_horizon(level.horizon)
      render.reset_clock()
      paint_paths(model.paths)
      paint_marks(level, model.paths, 0.0, [], False)
    }),
  )
}

// Record a newly cleared level. A repeat clear leaves the saved list alone.
fn remember_clear(cleared: List(String), name: String) -> List(String) {
  case list.contains(cleared, name) {
    True -> cleared
    False -> {
      let cleared = [name, ..cleared]
      data.save_cleared(cleared)
      cleared
    }
  }
}

fn step_game(model: Model, t: Float) -> #(Model, Effect(Msg)) {
  let level = game.pick(model.level)
  let outcome = game.judge(level, model.paths, t)
  let #(shown, dying) = case outcome.status {
    game.Hit -> #(outcome.hit_at, True)
    _ -> #(t, False)
  }
  let cleared = case outcome.status {
    game.Clear -> remember_clear(model.cleared, level.name)
    _ -> model.cleared
  }
  #(
    Model(
      ..model,
      score: outcome.score,
      status: outcome.status,
      hit_at: outcome.hit_at,
      cleared: cleared,
    ),
    effect.batch([
      effect.from(fn(_) {
        paint_marks(level, model.paths, shown, outcome.collected, dying)
      }),
      case outcome.status {
        game.Hit -> effect.from(fn(_) { render.set_clock(outcome.hit_at) })
        _ -> effect.none()
      },
    ]),
  )
}

fn paint_paths(paths: List(Path)) -> Nil {
  paths
  |> list.map(render.render_path(_, "#cfe3ff"))
  |> render.set_drawing
}

fn paint_marks(
  level: game.Level,
  paths: List(Path),
  t: Float,
  collected: List(Int),
  dying: Bool,
) -> Nil {
  game.marks(level, paths, t, collected, dying)
  |> list.map(fn(mark) {
    case mark {
      game.Stroke(a, b, thickness, color) ->
        render.Actor([a, b], thickness, color, False)
      game.Square(at, half, color) ->
        render.Actor(
          [
            Point(at.x -. half, at.y -. half),
            Point(at.x +. half, at.y +. half),
          ],
          0.0,
          color,
          True,
        )
    }
  })
  |> render.set_actors
}

// Ask for a name, append a fresh drawing to the library, and open it. An empty
// name means the prompt was cancelled, so only remount the menu.
fn create_drawing(model: Model) -> #(Model, Effect(Msg)) {
  case data.prompt_drawing_name() {
    "" -> #(Model(..model, menu_key: model.menu_key + 1), effect.none())
    name ->
      case list.key_find(model.library, name) {
        // Name already taken: open that drawing instead of overwriting it.
        Ok(_) -> open_drawing(model, name)
        Error(Nil) -> {
          let library = list.append(model.library, [#(name, default_code)])
          data.save_library(library)
          open_drawing(Model(..model, library: library), name)
        }
      }
  }
}

fn open_drawing(model: Model, name: String) -> #(Model, Effect(Msg)) {
  case list.key_find(model.library, name) {
    Ok(source) -> {
      data.save_selected(name)
      let #(model, draw_effect) =
        show_drawing(
          Model(..model, drawing: name, menu_key: model.menu_key + 1),
          model.shape,
          source,
        )
      #(
        model,
        effect.batch([
          editor.mount(source, SetCode),
          draw_effect,
          effect.from(fn(_) { render.reset_clock() }),
        ]),
      )
    }
    Error(Nil) -> #(Model(..model, menu_key: model.menu_key + 1), effect.none())
  }
}

fn show_drawing(
  model: Model,
  shape: Int,
  source: String,
) -> #(Model, Effect(Msg)) {
  // Keep the selected library entry in sync with the editor, and persist it.
  let library = case model.drawing {
    "" -> model.library
    name -> list.key_set(model.library, name, source)
  }
  case library == model.library {
    True -> Nil
    False -> data.save_library(library)
  }
  let model = Model(..model, library: library)
  case run_source(shape, source) {
    // Parsed and evaluated: show the result.
    Ok(paths) -> #(
      Model(..model, output: "", source: source, shape: shape, paths: paths),
      effect.from(fn(_) { paint_paths(paths) }),
    )
    // Broken (parse or evaluation): show the error.
    Error(msg) -> #(
      Model(..model, output: msg, source: source, shape: shape),
      effect.none(),
    )
  }
}

// ── View ──────────────────────────────────────────────────────────────────
//
// Two side-by-side panes: the code editor on the left and its rendered output on
// the right. The code column can be hidden to expand the right pane.

pub fn view(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }
  // The code column still exists even when hidden (CSS collapses it) so the
  // mounted CodeMirror editor keeps its state across show/hide.
  html.div([attr.class(app_class)], [
    html.div([attr.class("code-col")], [
      editor.view_panel(
        ToggleCode,
        model.library,
        model.drawing,
        model.menu_key,
        SelectDrawing,
      ),
    ]),
    view_anim(model),
  ])
}

fn view_anim(model: Model) -> Element(Msg) {
  let area_class = case model.playing {
    True -> "canvas-area game"
    False -> "canvas-area"
  }
  html.div([attr.class(area_class)], [
    view_reveal_code(model),
    view_play(model),
    view_hud(model),
    html.div([attr.class("canvas-stage")], [
      html.canvas([attr.id("animation-canvas"), attr.class("canvas")]),
    ]),
    view_playback(model),
    view_output(model),
  ])
}

// Level and score. Hidden while the sketch is showing.
fn view_hud(model: Model) -> Element(Msg) {
  case model.playing {
    False -> element.none()
    True ->
      html.div([attr.class("game-hud")], [
        html.select(
          [
            attr.class("level-select"),
            attr.attribute("aria-label", "Level"),
            event.on_change(SelectLevel),
          ],
          list.index_map(game.names(), fn(name, index) {
            let label = case list.contains(model.cleared, name) {
              True -> name <> " ✓"
              False -> name
            }
            html.option(
              [
                attr.value(int.to_string(index)),
                attr.selected(index == model.level),
              ],
              label,
            )
          }),
        ),
        html.span([attr.class("game-score")], [
          html.text("score " <> int.to_string(model.score)),
        ]),
        view_status(model),
        view_next(model),
        html.p([attr.class("level-blurb")], [
          html.text(game.pick(model.level).blurb),
        ]),
      ])
  }
}

fn view_status(model: Model) -> Element(Msg) {
  case model.status {
    game.Playing -> element.none()
    game.Hit ->
      html.span([attr.class("game-status hit")], [
        html.text("hit at " <> format_seconds(model.hit_at) <> "s"),
      ])
    game.Clear ->
      html.span([attr.class("game-status clear")], [html.text("clear")])
  }
}

fn view_next(model: Model) -> Element(Msg) {
  let more = model.level + 1 < list.length(game.names())
  case model.status, more {
    game.Clear, True ->
      html.button(
        [
          attr.class("game-next"),
          attr.attribute("title", "Play the next level"),
          event.on_click(NextLevel),
        ],
        [html.text("Next")],
      )
    _, _ -> element.none()
  }
}

// Tenths of a second, shown as seconds. 6 tenths is "0.6", 0.5 tenths is "0.05".
fn format_seconds(tenths: Float) -> String {
  let hundredths = float.round(tenths *. 10.0)
  let whole = hundredths / 100
  let frac = hundredths % 100
  case frac {
    0 -> int.to_string(whole)
    _ -> int.to_string(whole) <> "." <> frac_digits(frac)
  }
}

fn frac_digits(frac: Int) -> String {
  case frac % 10 {
    0 -> int.to_string(frac / 10)
    _ ->
      case frac < 10 {
        True -> "0" <> int.to_string(frac)
        False -> int.to_string(frac)
      }
  }
}

// Top-right of the canvas. Play opens the game; Sketch returns to the drawing.
fn view_play(model: Model) -> Element(Msg) {
  let #(label, title) = case model.playing {
    True -> #("Sketch", "Back to the sketch")
    False -> #("Play", "Play the game")
  }
  html.button(
    [
      attr.class("play-toggle"),
      attr.attribute("title", title),
      event.on_click(TogglePlay),
    ],
    [html.text(label)],
  )
}

// shape_slider, above the speed row. Values run from 0 to 100.
fn view_shape(model: Model) -> Element(Msg) {
  html.label([attr.class("shape-control")], [
    html.span([attr.class("shape-label")], [html.text("shape")]),
    html.input([
      attr.class("shape-slider"),
      attr.type_("range"),
      attr.min("0"),
      attr.max("100"),
      attr.step("1"),
      attr.value(int.to_string(model.shape)),
      attr.attribute("data-test-id", "shape-slider"),
      attr.attribute("aria-label", "Shape"),
      event.on_input(SetShape),
    ]),
    html.span([attr.class("shape-readout")], [
      html.text(int.to_string(model.shape)),
    ]),
  ])
}

// One box. Reset sits on the speed row; the shape slider uses the same columns
// as the speed slider so the two tracks line up.
fn view_playback(model: Model) -> Element(Msg) {
  html.div([attr.class("playback")], [
    html.button(
      [
        attr.class("reset-clock"),
        attr.attribute("title", "Restart the animation"),
        event.on_click(ResetClock),
      ],
      [html.text("Reset")],
    ),
    view_shape(model),
    view_speed(model),
  ])
}

// Playback rate. The range runs from reverse (−2×) through a pause (0) to 3×
// normal speed.
fn view_speed(model: Model) -> Element(Msg) {
  html.label([attr.class("speed-control")], [
    html.span([attr.class("speed-label")], [html.text("speed")]),
    html.input([
      attr.class("speed-slider"),
      attr.type_("range"),
      attr.min("-2"),
      attr.max("3"),
      attr.step("0.1"),
      attr.value(model.speed),
      attr.attribute("data-test-id", "speed-slider"),
      attr.attribute("aria-label", "Speed"),
      event.on_input(SetSpeed),
    ]),
    html.span([attr.class("speed-readout")], [html.text(model.speed <> "×")]),
  ])
}

// The text pane is only for a parse or evaluation error. A successful drawing
// is stroked onto the canvas above.
fn view_output(model: Model) -> Element(Msg) {
  case model.output {
    "" -> element.none()
    text -> html.pre([attr.class("output")], [html.text(text)])
  }
}

// The button that brings the code column back, overlaid on the top-left of the
// right pane. Nothing is rendered while the column is already showing (its own
// header holds the button that hides it).
fn view_reveal_code(model: Model) -> Element(Msg) {
  case model.code_open {
    True -> element.none()
    False ->
      html.button(
        [
          attr.class("icon-btn reveal-code"),
          attr.attribute("title", "Show code"),
          event.on_click(ToggleCode),
        ],
        [html.text("⟩")],
      )
  }
}

// ── Main ───────────────────────────────────────────────────────────────────────

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}
