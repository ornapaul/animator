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

/// Sorting prompts inspired by classic Hogwarts quizzes — lightly reworded,
/// with one answer mapped to each house.
pub fn questions() -> List(Question) {
  [
    Question(
      "You would be most stung if someone called you…",
      [
        Choice("Weak", Gryffindor),
        Choice("Ignorant", Ravenclaw),
        Choice("Unkind", Hufflepuff),
        Choice("Boring", Slytherin),
      ],
    ),
    Question(
      "Which Dumbledore line settles deepest in you?",
      [
        Choice(
          "\"Pity the living, and above all those who live without love.\"",
          Hufflepuff,
        ),
        Choice(
          "\"Words are, in my not-so-humble opinion, our most inexhaustible source of magic.\"",
          Ravenclaw,
        ),
        Choice(
          "\"It matters not what someone is born, but what they grow to be.\"",
          Gryffindor,
        ),
        Choice(
          "\"It does not do to dwell on dreams and forget to live.\"",
          Slytherin,
        ),
      ],
    ),
    Question(
      "At end-of-year exams you spot a classmate using an enchanted quill. You still finish first; they come second. What do you do?",
      [
        Choice(
          "Tell the professor at once — cheating is cheating.",
          Gryffindor,
        ),
        Choice(
          "Stay quiet… but if they had beaten me, I would have spoken up.",
          Slytherin,
        ),
        Choice(
          "Pull them aside and urge them to confess themselves.",
          Hufflepuff,
        ),
        Choice(
          "Quiet high-five — sneaking that quill in took nerve and brains.",
          Ravenclaw,
        ),
      ],
    ),
    Question(
      "Fifth year, and a Howler arrives from home. What earned it?",
      [
        Choice(
          "Sneaking into the Forbidden Forest at night on a dare",
          Gryffindor,
        ),
        Choice(
          "Getting caught cheating on my Divination O.W.L.",
          Slytherin,
        ),
        Choice(
          "Detention for being in the library long after hours",
          Ravenclaw,
        ),
        Choice(
          "Nothing — I would never give them a reason to send one",
          Hufflepuff,
        ),
      ],
    ),
    Question(
      "Locked in a duel, your opponent casts an unknown spell. You shout…",
      [
        Choice("Expelliarmus!", Gryffindor),
        Choice("Protego!", Hufflepuff),
        Choice("Stupefy!", Ravenclaw),
        Choice("Crucio!", Slytherin),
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
