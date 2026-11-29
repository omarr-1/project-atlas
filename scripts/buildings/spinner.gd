extends Node3D
## Rotates continuously (wind turbine rotor, etc.).

@export var speed: float = 1.2


func _process(delta: float) -> void:
	rotation.z += speed * delta
