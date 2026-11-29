class_name EventDef
extends Resource
## A city event with choices (res://data/events/*.tres).
## `trigger` is checked by EventManager (e.g. "power_shortage", "random").
## Each choice: {"label", "detail", "effects": {...}, "cost": int}. Effect keys:
##   money (int), satisfaction (points), duration (days), population (int), research (points),
##   any other key = temporary modifier multiplier (e.g. "electricity_consumption": 0.85),
##   daily_cost (money per day while active), build (building id placed for free if space).

@export var id: StringName
@export var title: String = ""
@export_multiline var text: String = ""
@export var trigger: StringName = &"random"
## Chance per check (random triggers) — checked every 10 days.
@export var chance: float = 0.1
@export var min_day: int = 60
@export var cooldown_days: int = 180
@export var min_population: int = 0
@export var choices: Array[Dictionary] = []
