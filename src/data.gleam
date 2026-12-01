//// The library of saved drawings. A drawing is a name and the source of its draw
//// function.

import examples
import gleam/dynamic/decode
import gleam/json
import gleam/list

// — localStorage (data_ffi.mjs) ———————————————————————————————————————————

/// The string stored in localStorage under key, or an Error if there isn't one.
@external(javascript, "./data_ffi.mjs", "storageGet")
pub fn storage_get(key: String) -> Result(String, Nil)

/// Store value in localStorage under key, replacing anything already there. If this
/// isn't possible, this logs the reason to the browser console.
@external(javascript, "./data_ffi.mjs", "storageSet")
pub fn storage_set(key: String, value: String) -> Nil

// — The new-drawing prompt (data_ffi.mjs) —————————————————————————————————————

/// Prompt the user to name a new drawing; "" (empty string) means they
/// cancelled or left it blank.
@external(javascript, "./data_ffi.mjs", "promptDrawingName")
pub fn prompt_drawing_name() -> String

// — Library helpers ———————————————————————————————————————————————————————————

pub type Drawing =
  #(String, String)

const storage_key = "animator_drawing_library_v1"

/// Custom flower drawing kept out of examples.gleam so Problem 14's video can
/// feature it as something different from the starter samples.
const flower_code = "fn draw(shape_slider: Int) -> List(Path) {
  let petals = 6 + shape_slider / 20
  let radius = 120 + shape_slider * 2
  list.flatten([
    stem(),
    bloom(0, petals, Point(radius, 0)),
    eye(0, 10, 22 + shape_slider / 8),
  ])
}

fn stem() -> List(Path) {
  [
    Path(Line(Point(0, 80), Point(0, 360)), 0, 6, 4),
    Path(Line(Point(0, 220), Point(-70, 160)), 2, 8, 3),
    Path(Line(Point(0, 250), Point(75, 180)), 3, 9, 3),
  ]
}

fn bloom(i: Int, n: Int, tip: Point) -> List(Path) {
  case i == n {
    True -> []
    False -> {
      let width = Point(0 - tip.y / 5, tip.x / 5)
      list.append(petal(tip, width, 8 + i * 5), bloom(i + 1, n, turn(tip, n)))
    }
  }
}

fn petal(tip: Point, width: Point, t: Int) -> List(Path) {
  let origin = Point(0, 0)
  let left = Point(tip.x * 2 / 5 + width.x, tip.y * 2 / 5 + width.y)
  let right = Point(tip.x * 2 / 5 - width.x, tip.y * 2 / 5 - width.y)
  [
    Path(Line(origin, left), t, t + 2, 3),
    Path(Line(left, tip), t + 2, t + 4, 3),
    Path(Line(tip, right), t + 4, t + 6, 3),
    Path(Line(right, origin), t + 6, t + 8, 3),
  ]
}

fn turn(p: Point, n: Int) -> Point {
  let c = cos_approx(n)
  let s = sin_approx(n)
  Point({ p.x * c - p.y * s } / 100, { p.x * s + p.y * c } / 100)
}

fn cos_approx(n: Int) -> Int {
  case n {
    5 -> 31
    6 -> 50
    7 -> 62
    8 -> 71
    9 -> 77
    10 -> 81
    _ -> 50
  }
}

fn sin_approx(n: Int) -> Int {
  case n {
    5 -> 95
    6 -> 87
    7 -> 78
    8 -> 71
    9 -> 64
    10 -> 59
    _ -> 87
  }
}

fn eye(i: Int, n: Int, r: Int) -> List(Path) {
  case i == n {
    True -> []
    False -> {
      let a = Point(r * cos8(i) / 100, r * sin8(i) / 100)
      let b = Point(r * cos8(i + 1) / 100, r * sin8(i + 1) / 100)
      [Path(Line(a, b), 50 + i, 54 + i, 4), ..eye(i + 1, n, r)]
    }
  }
}

fn cos8(i: Int) -> Int {
  let k = i % 8
  case k {
    0 -> 100
    1 -> 71
    2 -> 0
    3 -> -71
    4 -> -100
    5 -> -71
    6 -> 0
    _ -> 71
  }
}

fn sin8(i: Int) -> Int {
  let k = i % 8
  case k {
    0 -> 0
    1 -> 71
    2 -> 100
    3 -> 71
    4 -> 0
    5 -> -71
    6 -> -100
    _ -> -71
  }
}
"

pub fn default_drawings() -> List(Drawing) {
  list.append(examples.all, [#("flower", flower_code)])
}

pub fn load_library() -> #(String, List(Drawing)) {
  let fallback = default_drawings()
  let default_active = case fallback {
    [#(first_name, _), ..] -> first_name
    [] -> "default"
  }

  case storage_get(storage_key) {
    Error(Nil) -> #(default_active, fallback)
    Ok(raw) -> {
      let #(active, drawings) = decode_library(raw, default_active, fallback)
      #(active, ensure_flower(drawings))
    }
  }
}

fn ensure_flower(drawings: List(Drawing)) -> List(Drawing) {
  case list.any(drawings, fn(entry) { entry.0 == "flower" }) {
    True -> drawings
    False -> list.append(drawings, [#("flower", flower_code)])
  }
}

pub fn save_library(active: String, drawings: List(Drawing)) -> Nil {
  let encoded =
    json.object([
      #("active", json.string(active)),
      #(
        "drawings",
        json.array(drawings, fn(entry) {
          let #(name, code) = entry
          json.object([
            #("name", json.string(name)),
            #("code", json.string(code)),
          ])
        }),
      ),
    ])
    |> json.to_string
  storage_set(storage_key, encoded)
}

fn decode_library(
  raw: String,
  default_active: String,
  fallback: List(Drawing),
) -> #(String, List(Drawing)) {
  let entry_decoder = {
    use name <- decode.field("name", decode.string)
    use code <- decode.field("code", decode.string)
    decode.success(#(name, code))
  }
  let lib_decoder = {
    use active <- decode.field("active", decode.string)
    use drawings <- decode.field("drawings", decode.list(entry_decoder))
    decode.success(#(active, drawings))
  }
  case json.parse(raw, lib_decoder) {
    Ok(#(active, drawings)) ->
      case drawings {
        [] -> #(default_active, fallback)
        _ -> #(active, drawings)
      }
    Error(_) -> #(default_active, fallback)
  }
}

pub fn upsert_code(
  drawings: List(Drawing),
  target_name: String,
  code: String,
) -> List(Drawing) {
  update_or_append(drawings, target_name, code, False)
}

fn update_or_append(
  entries: List(Drawing),
  target: String,
  code: String,
  found: Bool,
) -> List(Drawing) {
  case entries {
    [] ->
      case found {
        True -> []
        False -> [#(target, code)]
      }
    [#(name, existing_code), ..tail] ->
      case name == target {
        True -> [
          #(target, code),
          ..update_or_append(tail, target, code, True)
        ]
        False -> [
          #(name, existing_code),
          ..update_or_append(tail, target, code, found),
        ]
      }
  }
}