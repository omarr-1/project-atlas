class_name ResourceDef
extends Resource
## One city resource (electricity, water, food, materials...). One .tres per resource in res://data/resources/.

@export var id: StringName
@export var display_name: String = ""
@export var unit: String = ""
## Can surplus be stored (food, materials) or is it use-it-or-lose-it (electricity)?
@export var storable: bool = false
@export var color: Color = Color.WHITE
@export_multiline var description: String = ""
