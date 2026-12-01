//// Animator -- an application for program-generated drawings.

import builtins
import data.{type Drawing}
import drawing
import editor
import errors
import examples
import gleam/float
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import render
import shape.{type Path}
import sorting.{type Choice, type House, type Scores}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://ornapaul.github.io/animator/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = False

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url = ""

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = False

const default_code = "fn draw(shape_slider: Int) -> List(Path) {\n  [Path(Line(Point(0, 0), Point(100, 100)), 0, 10, 2)]\n}\n"

// ── Model ──────────────────────────────────────────────────────────────────────

pub type Screen {
  Animator
  Sorting
  Reveal
}

pub type Model {
  Model(
    source: String,
    code_open: Bool,
    output: String,
    shape_slider: Int,
    speed: Float,
    playing: Bool,
    current_drawing: String,
    drawings: List(Drawing),
    // Sorting Hat extension (separate quiz + reveal screens).
    screen: Screen,
    sort_question: Int,
    sort_scores: Scores,
    answers_done: Bool,
    sorted: Bool,
    sorted_house: House,
    hat_whisper: String,
    saved_shape: Int,
    saved_speed: Float,
  )
}

pub type Msg {
  SetCode(String)
  SetShapeSlider(String)
  SetSpeedSlider(String)
  SelectDrawing(String)
  NewDrawing
  ResetPlayback
  TogglePlayPause
  StartSorting
  PickAnswer(House)
  SortMe
  CancelSorting
  BackToAnimator
  Resort
  ToggleCode
}

// ── Init ───────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let #(active_name, saved_drawings) = data.load_library()
  let #(start_name, start_code) =
    find_drawing_or_default(saved_drawings, active_name)
  let initial =
    Model(
      source: start_code,
      code_open: True,
      output: "",
      shape_slider: 10,
      speed: 1.0,
      playing: True,
      current_drawing: start_name,
      drawings: saved_drawings,
      screen: Animator,
      sort_question: 0,
      sort_scores: sorting.empty_scores(),
      answers_done: False,
      sorted: False,
      sorted_house: sorting.Gryffindor,
      hat_whisper: "Hmm…",
      saved_shape: 10,
      saved_speed: 1.0,
    )

  #(
    initial,
    effect.batch([
      editor.mount(start_code, SetCode),
      effect.from(fn(dispatch) {
        render.set_speed(initial.speed)
        dispatch(SetCode(start_code))
      }),
    ]),
  )
}

fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      |> result.map_error(errors.error_message)
  }
}

fn color_for_path(model: Model, index: Int) -> String {
  case model.sorted {
    True ->
      render.house_path_color(sorting.house_id(model.sorted_house), index)
    False ->
      case model.screen {
        Reveal ->
          render.house_path_color(sorting.house_id(model.sorted_house), index)
        Sorting ->
          case sorting.total_points(model.sort_scores) {
            0 -> render.path_color(index)
            _ -> {
              let house = sorting.house_for_index(model.sort_scores, index)
              render.house_path_color(sorting.house_id(house), index)
            }
          }
        Animator -> render.path_color(index)
      }
  }
}

fn animate_paths(model: Model, paths: List(Path)) -> Effect(Msg) {
  effect.from(fn(_dispatch) {
    render.set_drawing(
      list.index_map(paths, fn(p, i) {
        render.render_path(p, color_for_path(model, i))
      }),
    )
  })
}

fn clear_drawing() -> Effect(Msg) {
  effect.from(fn(_dispatch) { render.set_drawing([]) })
}

fn effective_speed(model: Model) -> Float {
  case model.playing {
    True -> model.speed
    False -> 0.0
  }
}

fn find_drawing_or_default(
  drawings: List(Drawing),
  target_name: String,
) -> Drawing {
  case
    list.find(drawings, fn(entry) {
      let #(name, _) = entry
      name == target_name
    })
  {
    Ok(entry) -> entry
    Error(_) ->
      case drawings {
        [first, ..] -> first
        [] ->
          case data.default_drawings() {
            [first, ..] -> first
            [] -> #("default", default_code)
          }
      }
  }
}

fn handle_drawing_change(
  model: Model,
  name: String,
  code: String,
  updated_drawings: List(Drawing),
) -> #(Model, Effect(Msg)) {
  let next =
    Model(
      ..model,
      source: code,
      current_drawing: name,
      drawings: updated_drawings,
    )
  let #(output_msg, canvas_eff) = case run_source(model.shape_slider, code) {
    Ok(paths) -> #("", animate_paths(next, paths))
    Error(err_msg) -> #(err_msg, clear_drawing())
  }
  let save_eff =
    effect.from(fn(_dispatch) { data.save_library(name, updated_drawings) })
  #(
    Model(..next, output: output_msg),
    effect.batch([save_eff, editor.mount(code, SetCode), canvas_eff]),
  )
}

// ── Update ─────────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleCode -> #(Model(..model, code_open: !model.code_open), effect.none())

    SetCode(text) -> {
      let updated_drawings =
        data.upsert_code(model.drawings, model.current_drawing, text)
      let save_eff =
        effect.from(fn(_dispatch) {
          data.save_library(model.current_drawing, updated_drawings)
        })
      let next = Model(..model, source: text, drawings: updated_drawings)
      case run_source(model.shape_slider, text) {
        Ok(paths) -> #(
          Model(..next, output: ""),
          effect.batch([save_eff, animate_paths(next, paths)]),
        )
        Error(err_msg) -> #(Model(..next, output: err_msg), save_eff)
      }
    }

    SetShapeSlider(raw_val) -> {
      let next_slider = case int.parse(raw_val) {
        Ok(n) -> n
        Error(_) -> model.shape_slider
      }
      let next = Model(..model, shape_slider: next_slider)
      case run_source(next_slider, model.source) {
        Ok(paths) -> #(Model(..next, output: ""), animate_paths(next, paths))
        Error(err_msg) -> #(Model(..next, output: err_msg), effect.none())
      }
    }

    SetSpeedSlider(raw_val) -> {
      let next_speed = case float.parse(raw_val) {
        Ok(rate) -> rate
        Error(_) ->
          case int.parse(raw_val) {
            Ok(n) -> int.to_float(n)
            Error(_) -> model.speed
          }
      }
      let next = Model(..model, speed: next_speed)
      #(
        next,
        effect.from(fn(_dispatch) { render.set_speed(effective_speed(next)) }),
      )
    }

    ResetPlayback -> #(
      model,
      effect.from(fn(_dispatch) { render.reset_clock() }),
    )

    TogglePlayPause -> {
      let next = Model(..model, playing: !model.playing)
      #(
        next,
        effect.from(fn(_dispatch) { render.set_speed(effective_speed(next)) }),
      )
    }

    SelectDrawing("__new__") -> {
      let name = string.trim(data.prompt_drawing_name())
      case name {
        "" -> #(model, effect.none())
        _ -> {
          let updated_drawings =
            data.upsert_code(model.drawings, name, default_code)
          handle_drawing_change(model, name, default_code, updated_drawings)
        }
      }
    }

    SelectDrawing(name) -> {
      let #(chosen_name, chosen_code) =
        find_drawing_or_default(model.drawings, name)
      handle_drawing_change(model, chosen_name, chosen_code, model.drawings)
    }

    NewDrawing -> {
      let name = string.trim(data.prompt_drawing_name())
      case name {
        "" -> #(model, effect.none())
        _ -> {
          let updated_drawings =
            data.upsert_code(model.drawings, name, default_code)
          handle_drawing_change(model, name, default_code, updated_drawings)
        }
      }
    }

    StartSorting -> #(
      Model(
        ..model,
        screen: Sorting,
        sort_question: 0,
        sort_scores: sorting.empty_scores(),
        answers_done: False,
        hat_whisper: "Difficult… very difficult. Choose what pulls at you.",
        saved_shape: model.shape_slider,
        saved_speed: model.speed,
      ),
      effect.none(),
    )

    PickAnswer(house) -> {
      let scores = sorting.add_point(model.sort_scores, house)
      let next_q = model.sort_question + 1
      let done = next_q >= sorting.question_count()
      #(
        Model(
          ..model,
          sort_scores: scores,
          sort_question: case done {
            True -> model.sort_question
            False -> next_q
          },
          answers_done: done,
          hat_whisper: case done {
            True ->
              "I've seen enough of your choices… press Sort Me! when ready."
            False -> sorting.hat_whisper(house)
          },
        ),
        effect.none(),
      )
    }

    CancelSorting -> #(
      Model(
        ..model,
        screen: Animator,
        answers_done: False,
        sort_question: 0,
        sort_scores: sorting.empty_scores(),
        hat_whisper: "Hmm…",
      ),
      editor.mount(model.source, SetCode),
    )

    SortMe -> {
      let house = sorting.winning_house(model.sort_scores)
      let next =
        Model(
          ..model,
          screen: Reveal,
          sorted_house: house,
          hat_whisper: sorting.final_announcement(house),
        )
      let token = case run_source(model.shape_slider, model.source) {
        Ok(paths) ->
          effect.batch([
            animate_paths(next, paths),
            effect.from(fn(_dispatch) {
              render.set_speed(0.9)
              render.reset_clock()
            }),
          ])
        Error(_) ->
          effect.from(fn(_dispatch) {
            render.set_speed(0.9)
            render.reset_clock()
          })
      }
      #(next, token)
    }

    BackToAnimator -> {
      let house = model.sorted_house
      let preset = sorting.house_preset(house, model.saved_shape)
      let next =
        Model(
          ..model,
          screen: Animator,
          sorted: True,
          shape_slider: preset.shape_slider,
          speed: preset.speed,
          playing: True,
          hat_whisper: sorting.final_announcement(house),
        )
      let canvas = case run_source(preset.shape_slider, model.source) {
        Ok(paths) ->
          effect.batch([
            editor.mount(model.source, SetCode),
            animate_paths(next, paths),
            effect.from(fn(_dispatch) { render.set_speed(preset.speed) }),
          ])
        Error(_) ->
          effect.batch([
            editor.mount(model.source, SetCode),
            effect.from(fn(_dispatch) { render.set_speed(preset.speed) }),
          ])
      }
      #(next, canvas)
    }

    Resort -> {
      let next =
        Model(
          ..model,
          screen: Animator,
          sorted: False,
          answers_done: False,
          sort_question: 0,
          sort_scores: sorting.empty_scores(),
          shape_slider: model.saved_shape,
          speed: model.saved_speed,
          playing: True,
          hat_whisper: "Hmm…",
        )
      let canvas = case run_source(model.saved_shape, model.source) {
        Ok(paths) ->
          effect.batch([
            animate_paths(next, paths),
            effect.from(fn(_dispatch) {
              render.set_speed(model.saved_speed)
            }),
          ])
        Error(_) ->
          effect.from(fn(_dispatch) { render.set_speed(model.saved_speed) })
      }
      #(next, canvas)
    }
  }
}

// ── View ──────────────────────────────────────────────────────────────────

pub fn view(model: Model) -> Element(Msg) {
  case model.screen {
    Animator -> view_animator(model)
    Sorting -> view_sorting(model)
    Reveal -> view_reveal(model)
  }
}

fn view_animator(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }
  html.div([attr.class(app_class)], [
    html.div([attr.class("code-col")], [
      editor.view_panel(ToggleCode, view_drawing_menu(model)),
    ]),
    view_anim(model),
  ])
}

fn view_drawing_menu(model: Model) -> Element(Msg) {
  let example_options =
    list.map(examples.all, fn(item) {
      let #(name, _code) = item
      html.option(
        [attr.value(name), attr.selected(model.current_drawing == name)],
        name,
      )
    })
  let custom_options =
    model.drawings
    |> list.filter(fn(entry) {
      let #(name, _) = entry
      !list.any(examples.all, fn(ex) {
        let #(ex_name, _) = ex
        ex_name == name
      })
    })
    |> list.map(fn(entry) {
      let #(name, _) = entry
      html.option(
        [attr.value(name), attr.selected(model.current_drawing == name)],
        name,
      )
    })
  let new_option = html.option([attr.value("__new__")], "+ New drawing...")
  html.select(
    [
      attr.class("drawing-select"),
      attr.attribute("data-test-id", "drawing-select"),
      event.on_change(SelectDrawing),
    ],
    list.flatten([example_options, custom_options, [new_option]]),
  )
}

fn view_controls(model: Model) -> Element(Msg) {
  let play_label = case model.playing {
    True -> "⏸"
    False -> "▶"
  }
  let play_title = case model.playing {
    True -> "Pause"
    False -> "Play"
  }

  html.div([attr.class("controls")], [
    view_sort_entry(model),
    html.div([attr.class("playback-row")], [
      html.button(
        [
          attr.class("icon-btn"),
          attr.attribute("title", "Reset"),
          event.on_click(ResetPlayback),
        ],
        [html.text("Reset")],
      ),
      html.button(
        [
          attr.class("icon-btn"),
          attr.attribute("title", play_title),
          event.on_click(TogglePlayPause),
        ],
        [html.text(play_label)],
      ),
      html.label([attr.class("speed-label")], [
        html.text("Speed"),
        html.input([
          attr.attribute("data-test-id", "speed-slider"),
          attr.type_("range"),
          attr.min("-3"),
          attr.max("3"),
          attr.step("0.1"),
          attr.value(float.to_string(model.speed)),
          event.on_input(SetSpeedSlider),
        ]),
      ]),
    ]),
    html.label([attr.class("shape-label")], [
      html.text("Shape"),
      html.input([
        attr.attribute("data-test-id", "shape-slider"),
        attr.type_("range"),
        attr.min("0"),
        attr.max("100"),
        attr.step("1"),
        attr.value(int.to_string(model.shape_slider)),
        event.on_input(SetShapeSlider),
      ]),
    ]),
  ])
}

fn view_sort_entry(model: Model) -> Element(Msg) {
  case model.sorted {
    False ->
      html.button(
        [attr.class("sort-btn"), event.on_click(StartSorting)],
        [html.text("Sorting Hat")],
      )
    True ->
      html.div([attr.class("sort-panel")], [
        html.div(
          [
            attr.class(
              "house-badge house-" <> sorting.house_id(model.sorted_house),
            ),
          ],
          [
            html.span([attr.class("house-badge-name")], [
              html.text(sorting.house_name(model.sorted_house)),
            ]),
            html.span([attr.class("house-badge-trait")], [
              html.text(sorting.house_trait(model.sorted_house)),
            ]),
          ],
        ),
        html.button([attr.class("sort-btn"), event.on_click(Resort)], [
          html.text("Reset / Sort Again"),
        ]),
      ])
  }
}

fn view_anim(model: Model) -> Element(Msg) {
  let output = case model.output {
    "" -> element.none()
    msg -> html.pre([attr.class("output")], [html.text(msg)])
  }
  html.div([attr.class("canvas-area")], [
    view_reveal_code(model),
    view_controls(model),
    html.canvas([attr.id("animation-canvas"), attr.class("canvas")]),
    output,
  ])
}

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

// ── Sorting screen ─────────────────────────────────────────────────────────────

fn view_sorting(model: Model) -> Element(Msg) {
  let body = case model.answers_done {
    True ->
      html.div([attr.class("sort-card")], [
        html.p([attr.class("hat-whisper")], [html.text(model.hat_whisper)]),
        view_score_pips(model.sort_scores),
        html.button(
          [attr.class("sort-btn sort-me"), event.on_click(SortMe)],
          [html.text("Sort Me!")],
        ),
      ])
    False ->
      case sorting.get_question(model.sort_question) {
        Error(_) ->
          html.div([attr.class("sort-card")], [
            html.p([], [html.text("The Hat is confused.")]),
          ])
        Ok(q) -> {
          let choices =
            list.map(q.choices, fn(c: Choice) {
              html.button(
                [
                  attr.class("sort-choice"),
                  event.on_click(PickAnswer(c.house)),
                ],
                [html.text(c.label)],
              )
            })
          html.div([attr.class("sort-card")], [
            html.p([attr.class("sort-progress")], [
              html.text(
                "Question "
                <> int.to_string(model.sort_question + 1)
                <> " of "
                <> int.to_string(sorting.question_count()),
              ),
            ]),
            html.p([attr.class("hat-whisper")], [html.text(model.hat_whisper)]),
            html.h1([attr.class("sort-prompt")], [html.text(q.prompt)]),
            view_score_pips(model.sort_scores),
            html.div([attr.class("sort-choices")], choices),
          ])
        }
      }
  }

  html.div([attr.class("sort-page")], [
    html.div([attr.class("sort-header")], [
      html.h2([], [html.text("The Sorting Hat")]),
      html.button([attr.class("icon-btn"), event.on_click(CancelSorting)], [
        html.text("Cancel"),
      ]),
    ]),
    body,
  ])
}

fn view_score_pips(scores: Scores) -> Element(Msg) {
  let #(g, s, r, h) = scores
  html.div([attr.class("score-pips")], [
    score_pip("G", g, "gryffindor"),
    score_pip("S", s, "slytherin"),
    score_pip("R", r, "ravenclaw"),
    score_pip("H", h, "hufflepuff"),
  ])
}

fn score_pip(label: String, n: Int, house: String) -> Element(Msg) {
  html.span([attr.class("score-pip house-" <> house)], [
    html.text(label <> "·" <> int.to_string(n)),
  ])
}

fn view_reveal(model: Model) -> Element(Msg) {
  let house = model.sorted_house
  let house_key = sorting.house_id(house)
  html.div([attr.class("reveal-page reveal-" <> house_key)], [
    html.div([attr.class("reveal-banner")], [
      html.p([attr.class("reveal-eyebrow")], [
        html.text("The Sorting Hat has decided…"),
      ]),
      html.h1([attr.class("reveal-house")], [
        html.text(sorting.house_name(house)),
      ]),
      html.p([attr.class("reveal-motto")], [
        html.text(sorting.house_motto(house)),
      ]),
      html.p([attr.class("hat-whisper")], [html.text(model.hat_whisper)]),
      html.p([attr.class("reveal-trait")], [
        html.text(
          "Your drawing is now your house token — colored for "
          <> sorting.house_trait(house)
          <> ".",
        ),
      ]),
    ]),
    html.div([attr.class("reveal-token")], [
      html.p([attr.class("reveal-token-label")], [
        html.text(model.current_drawing <> " · House Token"),
      ]),
      html.canvas([
        attr.id("animation-canvas"),
        attr.class("canvas reveal-canvas"),
      ]),
    ]),
    html.button(
      [attr.class("sort-btn reveal-back"), event.on_click(BackToAnimator)],
      [html.text("Back to Animator")],
    ),
  ])
}

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}
