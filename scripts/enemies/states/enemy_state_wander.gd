class_name EnemyStateWander extends EnemyState

@onready var state_chase = $"../EnemyStateChase"
@export var move_speed: float = 40.0
@export var detection_range: float = 150.0
@export var wander_time: float = 2.0
var player
var wander_direction: Vector2
var timer: float = 0.0

func enter():
	player = get_tree().get_first_node_in_group("player")
	wander_direction = Vector2(randf_range(-1, 1),randf_range(-1, 1)).normalized()
	timer = wander_time
	
func physics(_delta: float) -> EnemyState:
	enemy.velocity = wander_direction * move_speed
	enemy.play_anim("walk")
	return null

func process(delta: float) -> EnemyState:
	timer -= delta
	if timer <= 0:
		timer = wander_time
		wander_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()

	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return null

	if enemy.global_position.distance_to(player.global_position) < detection_range:
		return state_chase
	return null
