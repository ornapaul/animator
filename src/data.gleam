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

pub fn default_drawings() -> List(Drawing) {
  examples.all
}

pub fn load_library() -> #(String, List(Drawing)) {
  let fallback = default_drawings()
  let default_active = case fallback {
    [#(first_name, _), ..] -> first_name
    [] -> "default"
  }

  case storage_get(storage_key) {
    Error(Nil) -> #(default_active, fallback)
    Ok(raw) -> decode_library(raw, default_active, fallback)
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