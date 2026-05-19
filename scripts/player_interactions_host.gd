class_name PlayerInteractionsHost extends Node2D

@onready var player: Player = $".."

func _ready() -> void:
	player.direction_changed.connect(update_direction)

func update_direction(new_direction: Vector2) -> void:
	if new_direction.length_squared() <= 0.01:
		return
	rotation = new_direction.angle() - Vector2.DOWN.angle()
