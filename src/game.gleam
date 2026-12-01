//// A game played with the lines `draw` returns.
////
//// One pen draws every line, in order of start time. Its tip is the only thing
//// that can touch a coin or a bar. Ink already drawn is not a collider. A line
//// that starts away from where the previous line ended still moves the pen
//// across that gap, and a second line that starts while the pen is busy hits.

import gleam/float
import gleam/list
import shape.{type Path, type Point, Line, Path, Point}

const step = 0.5

// How far from the tip's centre still counts as a touch, added to half the
// bar's thickness.
const tip_reach = 8.0

pub type Status {
  Playing
  Hit
  Clear
}

pub type Outcome {
  Outcome(score: Int, status: Status, hit_at: Float, collected: List(Int))
}

pub type Mark {
  Stroke(a: Point, b: Point, thickness: Float, color: String)
  Square(at: Point, half: Float, color: String)
}

pub type Coin {
  Coin(id: Int, at: Point, radius: Float)
}

pub type Obstacle {
  Obstacle(at: fn(Float) -> #(Point, Point), thickness: Float)
}

pub type Level {
  Level(
    name: String,
    blurb: String,
    horizon: Float,
    coins: List(Coin),
    obstacles: List(Obstacle),
  )
}

pub fn names() -> List(String) {
  list.map(all(), fn(level) { level.name })
}

pub fn pick(index: Int) -> Level {
  case list.drop(all(), index) {
    [level, ..] -> level
    [] -> reach()
  }
}

fn all() -> List(Level) {
  [reach(), pair(), wait(), back(), around(), column(), pincer(), circuit()]
}

// Back and forth between lo and hi, period long, starting at lo.
fn saw(t: Float, period: Float, lo: Float, hi: Float) -> Float {
  let phase = t -. period *. float.floor(t /. period)
  let half = period /. 2.0
  let span = hi -. lo
  case phase <. half {
    True -> lo +. span *. phase /. half
    False -> hi -. span *. { phase -. half } /. half
  }
}

// How far the gate has slid aside: 0 while it is shut on the coins, 1 while
// the edge is open. It ramps closed again at the end of the window.
fn open_amount(t: Float, at: Float, span: Float) -> Float {
  let u = t -. at
  let ramp = 1.5
  case u <. 0.0 || u >. span {
    True -> 0.0
    False ->
      case u <. ramp {
        True -> u /. ramp
        False ->
          case u >. span -. ramp {
            True -> { span -. u } /. ramp
            False -> 1.0
          }
      }
  }
}

// One coin, nothing else. The tip has to pass through it.
fn reach() -> Level {
  Level(
    name: "reach",
    blurb: "Pass the pen tip through the coin.",
    horizon: 12.0,
    coins: [Coin(id: 0, at: Point(0.0, -140.0), radius: 26.0)],
    obstacles: [],
  )
}

// Two coins and no bars. One line can collect both if the tip passes each.
fn pair() -> Level {
  Level(
    name: "pair",
    blurb: "One line collects every coin the tip passes through.",
    horizon: 14.0,
    coins: [
      Coin(id: 0, at: Point(-150.0, 60.0), radius: 26.0),
      Coin(id: 1, at: Point(150.0, -60.0), radius: 26.0),
    ],
    obstacles: [],
  )
}

// A bar sits on the coins, then slides away and does not come back.
fn wait() -> Level {
  Level(
    name: "wait",
    blurb: "The bar slides off the coins. Draw the line after it has left.",
    horizon: 22.0,
    coins: [
      Coin(id: 0, at: Point(0.0, 100.0), radius: 26.0),
      Coin(id: 1, at: Point(0.0, -100.0), radius: 26.0),
    ],
    obstacles: [
      Obstacle(
        at: fn(t) { #(Point(wait_x(t), -480.0), Point(wait_x(t), 480.0)) },
        thickness: 36.0,
      ),
    ],
  )
}

// Same shape as wait, but the bar returns. The line has to finish in the gap.
fn back() -> Level {
  Level(
    name: "back",
    blurb: "The bar leaves and comes back. Finish the line while it is away.",
    horizon: 26.0,
    coins: [
      Coin(id: 0, at: Point(0.0, 100.0), radius: 26.0),
      Coin(id: 1, at: Point(0.0, -100.0), radius: 26.0),
    ],
    obstacles: [
      Obstacle(
        at: fn(t) { #(Point(back_x(t), -480.0), Point(back_x(t), 480.0)) },
        thickness: 40.0,
      ),
    ],
  )
}

// A bar that never moves. The straight line is blocked, so the pen goes around
// the end in three connected lines.
fn around() -> Level {
  Level(
    name: "around",
    blurb: "The bar stays put. Go around its end with connected lines.",
    horizon: 18.0,
    coins: [Coin(id: 0, at: Point(0.0, -160.0), radius: 26.0)],
    obstacles: [
      Obstacle(
        at: fn(_t) { #(Point(-160.0, 0.0), Point(160.0, 0.0)) },
        thickness: 32.0,
      ),
    ],
  )
}

fn wait_x(t: Float) -> Float {
  case t <. 8.0 {
    True -> 0.0
    False -> 40.0 *. { t -. 8.0 }
  }
}

// Sits on the coins, slides off to the right, then comes back.
fn back_x(t: Float) -> Float {
  case t <. 5.0 {
    True -> 0.0
    False ->
      case t <. 12.0 {
        True -> 30.0 *. { t -. 5.0 }
        False ->
          case t <. 19.0 {
            True -> 210.0 -. 30.0 *. { t -. 12.0 }
            False -> 0.0
          }
      }
  }
}

// A wide wall patrols the middle. The two coins on the left can be taken while
// the wall is on the right. The right coin is past the wall, which stops short
// of the bottom of the box, so the pen has to go under it.
fn column() -> Level {
  Level(
    name: "column",
    blurb: "Take the left coins while the wall is on the right, then go under the wall.",
    horizon: 48.0,
    coins: [
      Coin(id: 0, at: Point(-120.0, -40.0), radius: 24.0),
      Coin(id: 1, at: Point(0.0, 80.0), radius: 24.0),
      Coin(id: 2, at: Point(120.0, 180.0), radius: 24.0),
    ],
    obstacles: [
      Obstacle(
        at: fn(t) {
          let x = saw(t, 24.0, -170.0, 170.0)
          #(Point(x, -220.0), Point(x, 260.0))
        },
        thickness: 150.0,
      ),
    ],
  )
}

// The lower gate and the upper gate open at opposite times. A third bar
// crosses the gap between them, so the middle coin is a separate trip.
fn pincer() -> Level {
  Level(
    name: "pincer",
    blurb: "Each gate opens once. Cross while the middle bar is away, then go around to the last coin.",
    horizon: 58.0,
    coins: [
      Coin(id: 0, at: Point(-140.0, 140.0), radius: 24.0),
      Coin(id: 1, at: Point(0.0, 0.0), radius: 24.0),
      Coin(id: 2, at: Point(140.0, -140.0), radius: 24.0),
    ],
    obstacles: [
      Obstacle(
        at: fn(t) {
          let y = 140.0 -. 180.0 *. open_amount(t, 2.0, 12.0)
          #(Point(-240.0, y), Point(40.0, y))
        },
        thickness: 28.0,
      ),
      Obstacle(
        at: fn(t) {
          let x = saw(t, 20.0, -180.0, 180.0)
          #(Point(x, -70.0), Point(x, 70.0))
        },
        thickness: 36.0,
      ),
      Obstacle(
        at: fn(t) {
          let y = -140.0 +. 180.0 *. open_amount(t, 28.0, 12.0)
          #(Point(-40.0, y), Point(240.0, y))
        },
        thickness: 28.0,
      ),
    ],
  )
}

// Each wall sits on its coins and slides inward for one window, in order:
// bottom, right, top, left. A corner is never a place to wait.
fn circuit() -> Level {
  Level(
    name: "circuit",
    blurb: "The walls open one at a time. Step in, leave before it shuts, and walk around the outside.",
    horizon: 62.0,
    coins: [
      Coin(id: 0, at: Point(0.0, 160.0), radius: 24.0),
      Coin(id: 1, at: Point(160.0, 0.0), radius: 24.0),
      Coin(id: 2, at: Point(0.0, -160.0), radius: 24.0),
      Coin(id: 3, at: Point(-160.0, 0.0), radius: 24.0),
    ],
    obstacles: [
      Obstacle(at: circuit_bottom, thickness: 28.0),
      Obstacle(at: circuit_right, thickness: 28.0),
      Obstacle(at: circuit_top, thickness: 28.0),
      Obstacle(at: circuit_left, thickness: 28.0),
    ],
  )
}

fn circuit_bottom(t: Float) -> #(Point, Point) {
  let y = 160.0 -. 220.0 *. open_amount(t, 2.0, 12.0)
  #(Point(-190.0, y), Point(190.0, y))
}

fn circuit_right(t: Float) -> #(Point, Point) {
  let x = 160.0 -. 220.0 *. open_amount(t, 16.0, 12.0)
  #(Point(x, -190.0), Point(x, 190.0))
}

fn circuit_top(t: Float) -> #(Point, Point) {
  let y = -160.0 +. 220.0 *. open_amount(t, 30.0, 12.0)
  #(Point(-190.0, y), Point(190.0, y))
}

fn circuit_left(t: Float) -> #(Point, Point) {
  let x = -160.0 +. 220.0 *. open_amount(t, 44.0, 12.0)
  #(Point(x, -190.0), Point(x, 190.0))
}

// Score the run at time t. A hit is latched at the first moment the pen tip
// meets a bar. Coins count when the tip passes them. Later contact between a
// bar and ink that is no longer the tip does not change the result.
pub fn judge(level: Level, paths: List(Path), t: Float) -> Outcome {
  let #(paths, overlap_at) = linked(paths)
  let limit = case t >. level.horizon {
    True -> level.horizon
    False -> t
  }
  let #(collected, hit_at) =
    scan(paths, level, limit, 0.0, [], -1.0)
  let hit_at = case
    overlap_at >=. 0.0 && { hit_at <. 0.0 || overlap_at <. hit_at }
  {
    True -> overlap_at
    False -> hit_at
  }
  let status = case hit_at >=. 0.0 {
    True -> Hit
    False ->
      case
        list.length(collected) == list.length(level.coins)
        && paths_done(paths, limit)
      {
        True -> Clear
        False -> Playing
      }
  }
  Outcome(score: list.length(collected), status: status, hit_at: hit_at, collected: collected)
}

// What to stroke on top of the player's lines at time t.
pub fn marks(
  level: Level,
  paths: List(Path),
  t: Float,
  collected: List(Int),
  dying: Bool,
) -> List(Mark) {
  let coins =
    list.flat_map(level.coins, fn(coin) {
      case list.contains(collected, coin.id) {
        True -> []
        False -> [Square(coin.at, 14.0, "#e6c36a")]
      }
    })
  let bars =
    list.map(level.obstacles, fn(bar) {
      let #(a, b) = bar.at(t)
      Stroke(a, b, bar.thickness, "#e07070")
    })
  let tip_color = case dying {
    True -> "#ffb4b4"
    False -> "#f7f4ea"
  }
  let tips =
    list.flat_map(paths, fn(path) {
      case tip_at(path, t) {
        Error(Nil) -> []
        Ok(at) -> plus(at, 9.0, 5.0, tip_color)
      }
    })
  list.flatten([coins, bars, tips])
}

fn scan(
  paths: List(Path),
  level: Level,
  limit: Float,
  cursor: Float,
  collected: List(Int),
  hit_at: Float,
) -> #(List(Int), Float) {
  case cursor >. limit || hit_at >=. 0.0 {
    True -> #(collected, hit_at)
    False -> {
      let next = case cursor +. step >. limit {
        True -> limit
        False -> cursor +. step
      }
      let sweeps = sweeps_between(paths, cursor, next)
      let collected =
        list.fold(level.coins, collected, fn(got, coin) {
          case list.contains(got, coin.id) {
            True -> got
            False ->
              case tip_reaches(sweeps, coin.at, coin.radius) {
                True -> [coin.id, ..got]
                False -> got
              }
          }
        })
      let hit_at = case bars_touch(sweeps, level.obstacles, next) {
        True -> next
        False -> hit_at
      }
      case next == cursor {
        True -> #(collected, hit_at)
        False -> scan(paths, level, limit, next, collected, hit_at)
      }
    }
  }
}

// One pen. Paths run in start-time order. A path that begins somewhere other
// than the previous endpoint drags the pen across the gap. Two paths active
// at once are a hit, reported as the second path's start time.
fn linked(paths: List(Path)) -> #(List(Path), Float) {
  case list.sort(paths, fn(a, b) { float.compare(a.start, b.start) }) {
    [] -> #([], -1.0)
    [first, ..rest] ->
      link_from(rest, first.end, line_end(first), [first], -1.0)
  }
}

fn link_from(
  rest: List(Path),
  prev_end: Float,
  prev_at: Point,
  acc: List(Path),
  overlap: Float,
) -> #(List(Path), Float) {
  case rest {
    [] -> #(list.reverse(acc), overlap)
    [path, ..rest] -> {
      let overlap = case path.start +. 0.001 <. prev_end && overlap <. 0.0 {
        True -> path.start
        False -> overlap
      }
      let here = line_start(path)
      let acc = case apart(prev_at, here) {
        False -> [path, ..acc]
        True -> {
          let gap_start = case path.start -. prev_end >. 0.05 {
            True -> prev_end
            False -> path.start -. 0.05
          }
          let gap =
            Path(shape: Line(prev_at, here), start: gap_start, end: path.start, thickness: 1.0)
          [path, gap, ..acc]
        }
      }
      link_from(rest, path.end, line_end(path), acc, overlap)
    }
  }
}

fn line_start(path: Path) -> Point {
  case path.shape {
    Line(a, _) -> a
  }
}

fn line_end(path: Path) -> Point {
  case path.shape {
    Line(_, b) -> b
  }
}

fn apart(a: Point, b: Point) -> Bool {
  let dx = a.x -. b.x
  let dy = a.y -. b.y
  dx *. dx +. dy *. dy >. 4.0
}

fn paths_done(paths: List(Path), t: Float) -> Bool {
  list.all(paths, fn(path) { t >=. path.start && t >=. path.end })
}

// The piece of each line the pen tip travels between two times.
fn sweeps_between(
  paths: List(Path),
  from: Float,
  to: Float,
) -> List(#(Point, Point)) {
  list.filter_map(paths, fn(path) { sweep_between(path, from, to) })
}

fn sweep_between(
  path: Path,
  from: Float,
  to: Float,
) -> Result(#(Point, Point), Nil) {
  case path.shape {
    Line(a, b) -> {
      let duration = path.end -. path.start
      case duration >. 0.0 && to >=. path.start && from <=. path.end {
        True -> {
          let start = case from <. path.start {
            True -> path.start
            False -> from
          }
          let stop = case to >. path.end {
            True -> path.end
            False -> to
          }
          Ok(#(
            along(a, b, path.start, duration, start),
            along(a, b, path.start, duration, stop),
          ))
        }
        False -> Error(Nil)
      }
    }
  }
}

fn tip_at(path: Path, t: Float) -> Result(Point, Nil) {
  case path.shape {
    Line(a, b) -> {
      let duration = path.end -. path.start
      case duration >. 0.0 && t >=. path.start && t <=. path.end {
        True -> Ok(along(a, b, path.start, duration, t))
        False -> Error(Nil)
      }
    }
  }
}

fn along(
  a: Point,
  b: Point,
  start: Float,
  duration: Float,
  t: Float,
) -> Point {
  let u = { t -. start } /. duration
  Point(a.x +. { b.x -. a.x } *. u, a.y +. { b.y -. a.y } *. u)
}

fn tip_reaches(
  sweeps: List(#(Point, Point)),
  at: Point,
  radius: Float,
) -> Bool {
  list.any(sweeps, fn(sweep) {
    let #(a, b) = sweep
    dist_point_seg(at, a, b) <=. radius
  })
}

fn bars_touch(
  sweeps: List(#(Point, Point)),
  bars: List(Obstacle),
  t: Float,
) -> Bool {
  list.any(bars, fn(bar) {
    let #(c, d) = bar.at(t)
    let reach = bar.thickness /. 2.0 +. tip_reach
    list.any(sweeps, fn(sweep) {
      let #(a, b) = sweep
      seg_dist(a, b, c, d) <=. reach
    })
  })
}

fn seg_dist(a: Point, b: Point, c: Point, d: Point) -> Float {
  case segments_cross(a, b, c, d) {
    True -> 0.0
    False ->
      dist_point_seg(a, c, d)
      |> float.min(dist_point_seg(b, c, d))
      |> float.min(dist_point_seg(c, a, b))
      |> float.min(dist_point_seg(d, a, b))
  }
}

fn segments_cross(a: Point, b: Point, c: Point, d: Point) -> Bool {
  let o1 = cross(a, b, c)
  let o2 = cross(a, b, d)
  let o3 = cross(c, d, a)
  let o4 = cross(c, d, b)
  o1 *. o2 <. 0.0 && o3 *. o4 <. 0.0
}

fn cross(a: Point, b: Point, c: Point) -> Float {
  { b.x -. a.x } *. { c.y -. a.y } -. { b.y -. a.y } *. { c.x -. a.x }
}

fn dist_point_seg(p: Point, a: Point, b: Point) -> Float {
  let abx = b.x -. a.x
  let aby = b.y -. a.y
  let len2 = abx *. abx +. aby *. aby
  case len2 <=. 0.0 {
    True -> dist(p, a)
    False -> {
      let raw = { { p.x -. a.x } *. abx +. { p.y -. a.y } *. aby } /. len2
      let u = case raw <. 0.0 {
        True -> 0.0
        False ->
          case raw >. 1.0 {
            True -> 1.0
            False -> raw
          }
      }
      dist(p, Point(a.x +. abx *. u, a.y +. aby *. u))
    }
  }
}

fn dist(a: Point, b: Point) -> Float {
  let dx = a.x -. b.x
  let dy = a.y -. b.y
  float.square_root(dx *. dx +. dy *. dy)
  |> result_float
}

fn result_float(value: Result(Float, Nil)) -> Float {
  case value {
    Ok(n) -> n
    Error(Nil) -> 0.0
  }
}

fn plus(at: Point, arm: Float, thickness: Float, color: String) -> List(Mark) {
  [
    Stroke(
      Point(at.x -. arm, at.y),
      Point(at.x +. arm, at.y),
      thickness,
      color,
    ),
    Stroke(
      Point(at.x, at.y -. arm),
      Point(at.x, at.y +. arm),
      thickness,
      color,
    ),
  ]
}
