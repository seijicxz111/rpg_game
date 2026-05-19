extends Camera2D

@export var shake_strength: float = 6.0
@export var decay_speed: float = 8.0
@export var follow_speed: float = 8.0

var _trauma: float = 0.0
var _rng := RandomNumberGenerator.new()
var _target: Node2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_target = get_tree().get_first_node_in_group("player") as Node2D
	make_current()

func _process(delta: float) -> void:
	if _target == null:
		_target = get_tree().get_first_node_in_group("player") as Node2D
	if _target:
		global_position = global_position.lerp(_target.global_position, follow_speed * delta).round()

	if _trauma > 0.0:
		_trauma = max(_trauma - decay_speed * delta, 0.0)
		var amount := _trauma * _trauma
		offset = Vector2(
			_rng.randf_range(-shake_strength, shake_strength) * amount,
			_rng.randf_range(-shake_strength, shake_strength) * amount
		)
	else:
		offset = Vector2.ZERO

func shake(strength_multiplier: float = 1.0) -> void:
	_trauma = min(_trauma + strength_multiplier, 1.0)
