class_name TechDef
extends Resource
## One technology in the research tree (res://data/technologies/*.tres).

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Money paid when research starts.
@export var cost: int = 0
## Research points needed to finish.
@export var points: float = 100.0
## Technologies that must be finished first.
@export var requires: Array[StringName] = []
## Permanent modifiers applied when finished, e.g. {"electricity_production": 1.25}.
@export var effects: Dictionary = {}
@export var color: Color = Color.WHITE
