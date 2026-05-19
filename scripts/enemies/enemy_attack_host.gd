class_name EnemyAttackHost extends Node2D
## Pivot that rotates HurtBoxes to match the entity's facing direction.
## Works for both regular enemies (via facing_changed signal) and bosses
## (via manual update_direction calls). The parent only needs to expose
## a facing_changed signal OR call update_direction() directly.

@onready var _parent: Node2D = get_parent()

func _ready() -> void:
	if _parent.has_signal("facing_changed"):
		_parent.facing_changed.connect(_on_facing_changed)
	if _parent.has_method("get_facing_direction"):
		_on_facing_changed(_parent.get_facing_direction())

func update_direction(direction: Vector2) -> void:
	_on_facing_changed(direction)

func _on_facing_changed(direction: Vector2) -> void:
	if direction.length_squared() <= 0.01:
		return
	rotation = direction.angle() - Vector2.DOWN.angle()
