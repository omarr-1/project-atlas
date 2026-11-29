class_name RivalDef
extends Resource
## A neighbouring AI civilization (res://data/rivals/*.tres).

@export var id: StringName
@export var city_name: String = ""
@export var leader: String = ""
## merchant (trade-loving), warlord (aggressive), builder (wonder racer)
@export var personality: StringName = &"merchant"
@export var color: Color = Color.WHITE
## Direction of the rival city from yours (degrees, 0 = north, clockwise).
@export var angle: float = 0.0
@export var start_population: int = 800
@export var military: int = 40
@export_multiline var description: String = ""
