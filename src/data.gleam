//// The library of saved drawings. A drawing is a name and the source of its draw
//// function.

import examples
import solutions
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result

/// Sentinel value for the library menu's "create new drawing" entry.
pub const new_drawing = "__new__"

const library_key = "animator-library"

const selected_key = "animator-selected"

const cleared_key = "animator-cleared"

// ── localStorage (data_ffi.mjs) ───────────────────────────────────────────────

/// The string stored in localStorage under key, or an Error if there isn't one.
@external(javascript, "./data_ffi.mjs", "storageGet")
pub fn storage_get(key: String) -> Result(String, Nil)

/// Store value in localStorage under key, replacing anything already there. If that
/// isn't possible, this logs the reason to the browser console.
@external(javascript, "./data_ffi.mjs", "storageSet")
pub fn storage_set(key: String, value: String) -> Nil

// ── The new-drawing prompt (data_ffi.mjs) ─────────────────────────────────────

/// Prompt the user to name a new drawing; "" (empty string) means they
/// cancelled or left it blank.
@external(javascript, "./data_ffi.mjs", "promptDrawingName")
pub fn prompt_drawing_name() -> String

// ── Library persistence ───────────────────────────────────────────────────────

/// The drawings to show in the library menu: whatever was last saved, or the
/// built-in examples when this browser has no saved library yet.
pub fn load_library() -> List(#(String, String)) {
  case storage_get(library_key) {
    Error(Nil) -> with_solutions(examples.all)
    Ok(text) ->
      case parse_library(text) {
        Ok([]) -> with_solutions(examples.all)
        Ok(drawings) -> with_solutions(drawings)
        Error(Nil) -> with_solutions(examples.all)
      }
  }
}

// Append any solution that this browser has not saved yet, so a new solution
// in the source shows up without replacing drawings already in the library.
fn with_solutions(
  drawings: List(#(String, String)),
) -> List(#(String, String)) {
  list.fold(solutions.all, drawings, fn(drawings, solution) {
    let #(name, _) = solution
    case list.key_find(drawings, name) {
      Ok(_) -> drawings
      Error(Nil) -> list.append(drawings, [solution])
    }
  })
}

/// Write the full library to localStorage so the next visit restores it.
pub fn save_library(drawings: List(#(String, String))) -> Nil {
  storage_set(library_key, encode_library(drawings))
}

/// The name of the drawing that was open last, if one was saved.
pub fn load_selected() -> Result(String, Nil) {
  storage_get(selected_key)
}

/// Remember which drawing is open so a reload can restore it.
pub fn save_selected(name: String) -> Nil {
  storage_set(selected_key, name)
}

/// Level names this browser has already cleared.
pub fn load_cleared() -> List(String) {
  case storage_get(cleared_key) {
    Error(Nil) -> []
    Ok(text) ->
      json.parse(text, decode.list(decode.string))
      |> result.unwrap([])
  }
}

/// Replace the saved list of cleared level names.
pub fn save_cleared(names: List(String)) -> Nil {
  names
  |> list.map(json.string)
  |> json.preprocessed_array
  |> json.to_string
  |> storage_set(cleared_key, _)
}

fn encode_library(drawings: List(#(String, String))) -> String {
  drawings
  |> list.map(fn(entry) {
    let #(name, source) = entry
    json.object([
      #("name", json.string(name)),
      #("source", json.string(source)),
    ])
  })
  |> json.preprocessed_array
  |> json.to_string
}

fn parse_library(text: String) -> Result(List(#(String, String)), Nil) {
  let drawing_decoder = {
    use name <- decode.field("name", decode.string)
    use source <- decode.field("source", decode.string)
    decode.success(#(name, source))
  }
  json.parse(text, decode.list(drawing_decoder))
  |> result.replace_error(Nil)
}
