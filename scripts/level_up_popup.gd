## level_up_popup.gd
## Spawned by hud.gd on PlayerStats.leveled_up signal.
## Shows the "Lv" texture badge + level number floating above the player.

extends Node2D

@export var float_speed: float = 30.0
@export var lifetime: float    = 1.6
@export var pop_scale: float   = 2.2   # starts big, eases to normal_scale
@export var normal_scale: float = 1.4

var _timer: float = 0.0

func setup(new_level: int) -> void:
	var lbl := get_node_or_null("LevelLabel")
	if lbl:
		lbl.text = str(new_level)
	if is_inside_tree():
		scale = Vector2(pop_scale, pop_scale)

func _ready() -> void:
	scale = Vector2(pop_scale, pop_scale)

func _process(delta: float) -> void:
	_timer += delta
	position.y -= float_speed * delta

	# Pop scale eases to normal in first 0.25s
	var t := clampf(_timer / 0.25, 0.0, 1.0)
	var s: float = lerp(pop_scale, normal_scale, t)
	scale = Vector2(s, s)

	# Fade out in last 35% of lifetime
	modulate.a = 1.0 - smoothstep(lifetime * 0.65, lifetime, _timer)

	if _timer >= lifetime:
		queue_free()
