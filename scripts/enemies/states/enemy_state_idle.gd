class_name EnemyStateIdle extends EnemyState

@onready var state_chase = $"../EnemyStateChase"
@onready var state_wander = $"../EnemyStateWander"
@export var detection_range: float = 150.0
var player

func enter():
	player = get_tree().get_first_node_in_group("player")
	# Play idle ONCE on enter only — not every frame.
	# idle_down/side/up are non-looping so calling play() every frame
	# in physics() was firing animation_finished repeatedly, which consumed
	# the attack state's ONE_SHOT signal connection before _expected_anim was set.
	enemy.play_anim("idle")

func physics(_delta: float) -> EnemyState:
	enemy.velocity = Vector2.ZERO
	return null

func process(_delta: float) -> EnemyState:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return null
	var distance = enemy.global_position.distance_to(player.global_position)
	if distance < detection_range:
		return state_chase
	return null
