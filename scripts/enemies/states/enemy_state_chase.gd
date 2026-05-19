class_name EnemyStateChase extends EnemyState

@onready var state_wander = $"../EnemyStateWander"
@onready var state_attack = $"../EnemyStateAttack"
@export var move_speed: float = 80.0
@export var lose_range: float = 200.0
@export var attack_range: float = 34.0
@export var attack_hold_range: float = 40.0
@export var unstuck_range: float = 24.0
@export var unstuck_push_speed: float = 52.0
@export var preferred_follow_distance: float = 26.0
@export var debug_prints: bool = false
var player
var _attack_cooldown_timer: float = 0.0
var _last_overlap_debug_frame: int = -1000

func enter():
	player = get_tree().get_first_node_in_group("player")

func start_attack_cooldown(duration: float) -> void:
	_attack_cooldown_timer = maxf(_attack_cooldown_timer, duration)

func process(_delta: float) -> EnemyState:
	return null

func physics(delta: float) -> EnemyState:
	_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			enemy.velocity = Vector2.ZERO
			_debug_print("warning: no player found, returning to wander")
			return state_wander
	var to_player: Vector2 = player.global_position - enemy.global_position
	var distance := to_player.length()
	_debug_overlap_state(distance, to_player)
	if distance > lose_range:
		return state_wander
	if distance <= maxf(unstuck_range, 1.0) and _attack_cooldown_timer > 0.0:
		var push_direction := _resolve_push_direction(to_player)
		enemy.velocity = push_direction * unstuck_push_speed
		enemy.play_anim_facing_point("run", player.global_position)
		_debug_print("unstuck push distance=%.1f push=%s" % [distance, push_direction])
		return null
	if distance <= attack_range and _attack_cooldown_timer <= 0.0:
		enemy.velocity = Vector2.ZERO
		enemy.face_toward_point(player.global_position)
		_debug_print("entered attack range at %.1f px" % distance)
		return state_attack
	if _attack_cooldown_timer <= 0.0:
		var engage_direction := to_player.normalized() if distance > 0.001 else _resolve_push_direction(to_player)
		enemy.velocity = engage_direction * move_speed
		enemy.play_anim("run")
		return null
	if distance <= attack_hold_range and _attack_cooldown_timer > 0.0:
		if distance <= preferred_follow_distance:
			var retreat_direction := _resolve_push_direction(to_player)
			enemy.velocity = retreat_direction * unstuck_push_speed
			enemy.play_anim_facing_point("run", player.global_position)
		else:
			enemy.velocity = Vector2.ZERO
			enemy.play_anim_facing_point("idle", player.global_position)
		return null
	var desired_distance: float = maxf(preferred_follow_distance, attack_hold_range)
	var approach_direction: Vector2 = to_player.normalized() if distance > 0.001 else _resolve_push_direction(to_player)
	var desired_target: Vector2 = player.global_position - approach_direction * desired_distance
	var to_target: Vector2 = desired_target - enemy.global_position
	var target_distance: float = to_target.length()
	if target_distance <= 2.0:
		enemy.velocity = Vector2.ZERO
		enemy.play_anim_facing_point("idle", player.global_position)
		return null
	var direction: Vector2 = to_target / target_distance
	enemy.velocity = direction * move_speed
	enemy.play_anim("run")
	return null

func _resolve_push_direction(to_player: Vector2) -> Vector2:
	if to_player.length_squared() > 0.001:
		return (-to_player).normalized()
	if enemy.has_method("get_facing_direction"):
		var facing: Vector2 = enemy.get_facing_direction()
		if facing != Vector2.ZERO:
			return -facing.normalized()
	return Vector2.DOWN

func _debug_print(message: String) -> void:
	if debug_prints:
		var player_pos := Vector2.ZERO
		var distance := -1.0
		if player != null:
			player_pos = player.global_position
			distance = enemy.global_position.distance_to(player.global_position)
		print("[EnemyStateChase:%s] %s | enemy_pos=%s velocity=%s player_pos=%s distance=%.1f cooldown=%.2f" % [enemy.name, message, enemy.global_position, enemy.velocity, player_pos, distance, _attack_cooldown_timer])

func _debug_overlap_state(distance: float, to_player: Vector2) -> void:
	if not debug_prints:
		return
	if distance > maxf(attack_hold_range, unstuck_range) + 8.0:
		return
	var frame := Engine.get_physics_frames()
	if frame < _last_overlap_debug_frame + 10:
		return
	_last_overlap_debug_frame = frame
	print("[EnemyOverlap:%s] enemy_pos=%s player_pos=%s to_player=%s dist=%.2f vel=%s cooldown=%.2f attack_range=%.2f hold=%.2f unstuck=%.2f preferred=%.2f" % [
		enemy.name,
		enemy.global_position,
		player.global_position if player != null else Vector2.ZERO,
		to_player,
		distance,
		enemy.velocity,
		_attack_cooldown_timer,
		attack_range,
		attack_hold_range,
		unstuck_range,
		preferred_follow_distance
	])
