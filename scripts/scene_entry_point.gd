class_name SceneEntryPoint
extends Marker2D

@export var entry_id: String = ""

func _ready() -> void:
	add_to_group("scene_entry_point")
