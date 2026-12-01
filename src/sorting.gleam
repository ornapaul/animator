//// Sorting Hat quiz: ambiguous questions, scoring, whispers, and presets.

import gleam/int
import gleam/list

pub type House {
  Gryffindor
  Slytherin
  Ravenclaw
  Hufflepuff
}

pub type Choice {
  Choice(label: String, house: House)
}

pub type Question {
  Question(prompt: String, choices: List(Choice))
}

pub type HousePreset {
  HousePreset(speed: Float, shape_slider: Int)
}

pub fn house_id(house: House) -> String {
  case house {
    Gryffindor -> "gryffindor"
    Slytherin -> "slytherin"
    Ravenclaw -> "ravenclaw"
    Hufflepuff -> "hufflepuff"
  }
}

pub fn house_name(house: House) -> String {
  case house {
    Gryffindor -> "Gryffindor"
    Slytherin -> "Slytherin"
    Ravenclaw -> "Ravenclaw"
    Hufflepuff -> "Hufflepuff"
  }
}

pub fn house_motto(house: House) -> String {
  case house {
    Gryffindor -> "Where dwell the brave at heart"
    Slytherin -> "Those cunning folk use any means"
    Ravenclaw -> "Wit beyond measure is man's greatest treasure"
    Hufflepuff -> "Those patient Hufflepuffs are true and unafraid of toil"
  }
}

pub fn house_trait(house: House) -> String {
  case house {
    Gryffindor -> "Bravery / Boldness"
    Slytherin -> "Cunning / Precision"
    Ravenclaw -> "Wisdom / Curiosity"
    Hufflepuff -> "Loyalty / Harmony"
  }
}

pub fn hat_whisper(house: House) -> String {
  case house {
    Gryffindor -> "Hmm… something bright and restless in that choice…"
    Slytherin -> "Interesting… cool edges. You notice what others miss…"
    Ravenclaw -> "Ah… a tidy pattern. Your mind is sorting already…"
    Hufflepuff -> "Soft light… steady hands. That feels like home…"
  }
}

pub fn final_announcement(house: House) -> String {
  "Better be… " <> house_name(house) <> "!"
}

/// Cryptic, atmospheric prompts in the spirit of official Sorting quizzes —
/// original wording; choices never name houses or traits outright.
pub fn questions() -> List(Question) {
  [
    Question(
      "Four boxes sit on a table. Which do you open first?",
      [
        Choice(
          "The small battered box, with a faded note: for those who help others",
          Hufflepuff,
        ),
        Choice(
          "The gleaming silver box, carved with a serpent you almost miss",
          Slytherin,
        ),
        Choice(
          "The ornate golden box that hums when you get close",
          Gryffindor,
        ),
        Choice(
          "The plain pewter box etched with a tiny, perfect constellation",
          Ravenclaw,
        ),
      ],
    ),
    Question(
      "You enter a garden at twilight. Where do your feet take you?",
      [
        Choice("Straight into the dark trees, toward a distant shout", Gryffindor),
        Choice("Along the hedge maze, counting turns as you go", Ravenclaw),
        Choice("To the glasshouse, where rare plants sleep under cloth", Slytherin),
        Choice("To the warm kitchen garden, where someone left a lantern", Hufflepuff),
      ],
    ),
    Question(
      "Which would trouble you most to leave behind in a fire?",
      [
        Choice("A half-finished letter to someone you love", Hufflepuff),
        Choice("A notebook of ideas no one else has read", Ravenclaw),
        Choice("A token that proves you were braver than you felt", Gryffindor),
        Choice("A key to a door only you know exists", Slytherin),
      ],
    ),
    Question(
      "If you could bottle one moment forever, which would it be?",
      [
        Choice("The second before a leap, when the ground falls away", Gryffindor),
        Choice("The hush after a secret plan finally clicks into place", Slytherin),
        Choice("The spark when a puzzle's last piece turns in your hand", Ravenclaw),
        Choice("A shared meal that runs long past midnight, nobody leaving", Hufflepuff),
      ],
    ),
    Question(
      "You find a fork in an old road. Which path feels right?",
      [
        Choice("The steep path toward storm-lit cliffs", Gryffindor),
        Choice("The narrow path that slips behind the hills unseen", Slytherin),
        Choice("The long path lined with stone markers and riddles", Ravenclaw),
        Choice("The wide path where travelers share water and news", Hufflepuff),
      ],
    ),
  ]
}

pub fn question_count() -> Int {
  list.length(questions())
}

pub fn get_question(index: Int) -> Result(Question, Nil) {
  list_at(questions(), index)
}

fn list_at(items: List(a), index: Int) -> Result(a, Nil) {
  case items {
    [] -> Error(Nil)
    [head, ..tail] ->
      case index {
        0 -> Ok(head)
        _ -> list_at(tail, index - 1)
      }
  }
}

pub type Scores =
  #(Int, Int, Int, Int)

pub fn empty_scores() -> Scores {
  #(0, 0, 0, 0)
}

pub fn add_point(scores: Scores, house: House) -> Scores {
  let #(g, s, r, h) = scores
  case house {
    Gryffindor -> #(g + 1, s, r, h)
    Slytherin -> #(g, s + 1, r, h)
    Ravenclaw -> #(g, s, r + 1, h)
    Hufflepuff -> #(g, s, r, h + 1)
  }
}

pub fn total_points(scores: Scores) -> Int {
  let #(g, s, r, h) = scores
  g + s + r + h
}

pub fn house_for_index(scores: Scores, index: Int) -> House {
  let #(g, s, r, h) = scores
  let total = g + s + r + h
  case total {
    0 -> Gryffindor
    _ -> {
      let slot = index % total
      case slot < g {
        True -> Gryffindor
        False ->
          case slot < g + s {
            True -> Slytherin
            False ->
              case slot < g + s + r {
                True -> Ravenclaw
                False -> Hufflepuff
              }
          }
      }
    }
  }
}

pub fn winning_house(scores: Scores) -> House {
  let #(g, s, r, h) = scores
  let best = int.max(g, int.max(s, int.max(r, h)))
  case g == best, r == best, h == best {
    True, _, _ -> Gryffindor
    False, True, _ -> Ravenclaw
    False, False, True -> Hufflepuff
    False, False, False -> Slytherin
  }
}

pub fn house_preset(house: House, current_shape: Int) -> HousePreset {
  case house {
    Gryffindor -> HousePreset(speed: 1.6, shape_slider: current_shape)
    Slytherin -> HousePreset(speed: 0.65, shape_slider: current_shape)
    Ravenclaw ->
      HousePreset(speed: 1.05, shape_slider: int.min(100, current_shape + 18))
    Hufflepuff ->
      HousePreset(
        speed: 0.95,
        shape_slider: int.max(8, int.min(100, current_shape + 8)),
      )
  }
}
