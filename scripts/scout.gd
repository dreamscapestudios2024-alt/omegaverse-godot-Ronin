extends RefCounted
## One scout. Identity (name, gender, outfit) never changes. Personality is the usual tendency.
## Mood and relationship change during a visit; the CURRENT attitude (hostile / neutral / friendly)
## is worked out from them, so personality and attitude stay separate.

const Config = preload("res://scripts/config.gd")

const NAMES_F = ["Maren", "Isla", "Briar", "Wren", "Tilly", "Sorrel"]
const NAMES_M = ["Rowan", "Finch", "Ash", "Tamsin", "Corin", "Hale"]

var scout_name := ""
var gender := "f"
var personality := "neutral"
var mood := 0                 # -100..100, changes quickly
var relationship := 0         # -100..100, how they feel about Ronin over time
var memory := {"visits": 0, "last_outcome": "", "trades_accepted": 0, "trades_declined": 0}

func setup(rng: RandomNumberGenerator, forced_personality: String = "") -> void:
	gender = "f" if rng.randf() < 0.5 else "m"
	var names: Array = NAMES_F if gender == "f" else NAMES_M
	scout_name = names[rng.randi() % names.size()]
	personality = forced_personality if forced_personality != "" else _weighted_personality(rng)
	mood = baseline_mood() + rng.randi_range(-5, 5)
	relationship = 0

func _weighted_personality(rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in Config.SCOUT_PERSONALITY_WEIGHTS:
		total += Config.SCOUT_PERSONALITY_WEIGHTS[k]
	var roll := rng.randi_range(1, total)
	for k in Config.SCOUT_PERSONALITY_WEIGHTS:
		roll -= Config.SCOUT_PERSONALITY_WEIGHTS[k]
		if roll <= 0:
			return k
	return "neutral"

func baseline_mood() -> int:
	return Config.SCOUT_BASE_MOOD[personality]

func score() -> float:
	return float(mood) * 0.6 + float(relationship) * 0.4 + float(Config.SCOUT_BIAS[personality])

func attitude() -> String:
	var s := score()
	if s >= Config.SCOUT_FRIENDLY_AT:
		return "friendly"
	if s <= -Config.SCOUT_FRIENDLY_AT:
		return "hostile"
	return "neutral"

func adjust(d_mood: int, d_rel: int) -> void:
	mood = clampi(mood + d_mood, -100, 100)
	relationship = clampi(relationship + d_rel, -100, 100)

## Applies an event (see Config.SCOUT_EFFECTS) using the attitude the scout has right now.
func apply_event(event: String) -> void:
	var e: Array = Config.SCOUT_EFFECTS[event][attitude()]
	adjust(e[0], e[1])

## Called at the start of each visit: moods fade halfway back to the personality's usual mood; relationship stays.
func new_visit() -> void:
	memory["visits"] += 1
	mood = int(lerpf(float(mood), float(baseline_mood()), 0.5))
