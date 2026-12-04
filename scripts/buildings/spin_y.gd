extends Node3D
## Turns around the vertical axis (level-9 gold stars).

@export var speed: float = 0.8


func _process(delta: float) -> void:
	rotation.y += speed * delta
