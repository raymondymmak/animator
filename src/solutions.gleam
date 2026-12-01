//// A draw program that clears each level. Names match the level, prefixed with
//// solve_, and the library menu picks them up from here.

pub const all = [
  #(
    "solve_reach",
    "fn draw(shape_slider: Int) -> List(Path) {
  [Path(Line(Point(0, 0), Point(0, -140)), 0, 6, 4)]
}
",
  ),
  #(
    "solve_pair",
    "fn draw(shape_slider: Int) -> List(Path) {
  [Path(Line(Point(-150, 60), Point(150, -60)), 0, 8, 4)]
}
",
  ),
  #(
    "solve_wait",
    "fn draw(shape_slider: Int) -> List(Path) {
  [Path(Line(Point(0, 160), Point(0, -160)), 10, 16, 4)]
}
",
  ),
  #(
    "solve_back",
    "fn draw(shape_slider: Int) -> List(Path) {
  [Path(Line(Point(0, 160), Point(0, -160)), 9, 15, 4)]
}
",
  ),
  #(
    "solve_around",
    "fn draw(shape_slider: Int) -> List(Path) {
  [
    Path(Line(Point(0, 140), Point(240, 140)), 0, 4, 4),
    Path(Line(Point(240, 140), Point(240, -160)), 4, 8, 4),
    Path(Line(Point(240, -160), Point(0, -160)), 8, 12, 4),
  ]
}
",
  ),
  #(
    "solve_column",
    "fn draw(shape_slider: Int) -> List(Path) {
  [
    Path(Line(Point(-280, -40), Point(-120, -40)), 7, 10, 4),
    Path(Line(Point(-120, -40), Point(0, 80)), 10, 13, 4),
    Path(Line(Point(0, 80), Point(-280, 80)), 13, 15, 4),
    Path(Line(Point(-280, 80), Point(-280, 400)), 16, 18, 4),
    Path(Line(Point(-280, 400), Point(280, 400)), 18, 22, 4),
    Path(Line(Point(280, 400), Point(280, 180)), 22, 24, 4),
    Path(Line(Point(280, 180), Point(120, 180)), 24, 27, 4),
  ]
}
",
  ),
  #(
    "solve_pincer",
    "fn draw(shape_slider: Int) -> List(Path) {
  [
    Path(Line(Point(-200, 220), Point(-140, 140)), 4, 7, 4),
    Path(Line(Point(-140, 140), Point(0, 0)), 7, 11, 4),
    Path(Line(Point(0, 0), Point(0, 210)), 11, 14, 4),
    Path(Line(Point(0, 210), Point(280, 210)), 15, 18, 4),
    Path(Line(Point(280, 210), Point(280, -230)), 18, 24, 4),
    Path(Line(Point(280, -230), Point(140, -140)), 31, 35, 4),
  ]
}
",
  ),
  #(
    "solve_circuit",
    "fn draw(shape_slider: Int) -> List(Path) {
  [
    Path(Line(Point(0, 250), Point(0, 160)), 5, 8, 4),
    Path(Line(Point(0, 160), Point(0, 250)), 8, 11, 4),
    Path(Line(Point(0, 250), Point(250, 250)), 12, 15, 4),
    Path(Line(Point(250, 250), Point(250, 0)), 15, 18, 4),
    Path(Line(Point(250, 0), Point(160, 0)), 19, 23, 4),
    Path(Line(Point(160, 0), Point(250, 0)), 23, 26, 4),
    Path(Line(Point(250, 0), Point(250, -250)), 27, 30, 4),
    Path(Line(Point(250, -250), Point(0, -250)), 30, 33, 4),
    Path(Line(Point(0, -250), Point(0, -160)), 34, 37, 4),
    Path(Line(Point(0, -160), Point(0, -250)), 37, 40, 4),
    Path(Line(Point(0, -250), Point(-250, -250)), 40, 43, 4),
    Path(Line(Point(-250, -250), Point(-250, 0)), 43, 46, 4),
    Path(Line(Point(-250, 0), Point(-160, 0)), 48, 52, 4),
  ]
}
",
  ),
]
