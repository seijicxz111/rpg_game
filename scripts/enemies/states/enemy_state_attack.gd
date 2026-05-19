class_name EnemyStateAttack extends EnemyState

@onready var state_chase: EnemyState = $"../EnemyStateChase"

@export var attack_range: float = 34.0
@export var attack_cooldown: float = 0.5
@export var hurt_box_active_frame: int = 3
@export var hurt_box_deactive_frame: int = 6
@export var debug_prints: bool = false

var _animation_finished: bool = false
var _hurt_box: HurtBox
var player: Node2D
var _original_collision_mask: int = 0

func enter() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		_debug_print("warning: no player found on enter")
	if enemy.has_node("EnemyAttackHost/HurtBox"):
		_hurt_box = enemy.get_node("EnemyAttackHost/HurtBox")
	else:
		_hurt_box = enemy.get_node("HurtBox")
	if _hurt_box == null:
		_debug_print("error: no hurt box found")
	_original_collision_mask = enemy.collision_mask
	enemy.velocity = Vector2.ZERO
	_animation_finished = false
	_face_player()
	_do_attack()
	_debug_print("attack started")

func exit() -> void:
	_deactivate_hurt_box()
	enemy.collision_mask = _original_collision_mask
	if enemy.anim_sprite.animation_finished.is_connected(_on_animation_finished):
		enemy.anim_sprite.animation_finished.disconnect(_on_animation_finished)

func process(_delta: float) -> EnemyState:
	enemy.velocity = Vector2.ZERO

	if not _animation_finished:
		_sync_hurt_box()
		return null

	_deactivate_hurt_box()
	enemy.collision_mask = _original_collision_mask
	if state_chase.has_method("start_attack_cooldown"):
		state_chase.start_attack_cooldown(attack_cooldown)
	_debug_print("attack done, returning to chase with cooldown %.2f" % attack_cooldown)
	return state_chase

func _face_player() -> void:
	if player == null:
		return
	var to_player: Vector2 = player.global_position - enemy.global_position
	if to_player.length_squared() <= 0.01:
		return
	var dir: Vector2 = to_player.normalized()
	var new_direction: Vector2
	var new_suffix: String
	if abs(dir.y) >= abs(dir.x):
		if dir.y < 0:
			new_direction = Vector2.UP
			new_suffix = "_up"
		else:
			new_direction = Vector2.DOWN
			new_suffix = "_down"
	else:
		new_suffix = "_side"
		new_direction = Vector2.LEFT if dir.x < 0 else Vector2.RIGHT
	enemy._last_suffix = new_suffix
	enemy._last_direction = new_direction
	enemy.anim_sprite.flip_h = new_direction == Vector2.LEFT
	enemy.facing_changed.emit(new_direction)
	if enemy.has_node("EnemyAttackHost"):
		var attack_host: Node2D = enemy.get_node("EnemyAttackHost")
		attack_host.rotation = to_player.angle() - Vector2.DOWN.angle()

func _do_attack() -> void:
	_animation_finished = false
	enemy.velocity = Vector2.ZERO
	enemy.play_anim("attack")
	if not enemy.anim_sprite.animation_finished.is_connected(_on_animation_finished):
		enemy.anim_sprite.animation_finished.connect(_on_animation_finished)

func _on_animation_finished() -> void:
	if not (enemy.anim_sprite.animation as String).begins_with("attack"):
		return
	_animation_finished = true
	_debug_print("attack animation finished, cooldown %.2f" % attack_cooldown)

func _sync_hurt_box() -> void:
	if _hurt_box == null:
		return
	var f: int = enemy.anim_sprite.frame
	_hurt_box.monitoring = f >= hurt_box_active_frame and f < hurt_box_deactive_frame

func _deactivate_hurt_box() -> void:
	if _hurt_box != null:
		_hurt_box.monitoring = false

func _debug_print(message: String) -> void:
	if debug_prints:
		var player_pos := Vector2.ZERO
		var distance := -1.0
		if player != null:
			player_pos = player.global_position
			distance = enemy.global_position.distance_to(player.global_position)
		var anim_name := ""
		var frame := -1
		if enemy != null and enemy.anim_sprite != null:
			anim_name = enemy.anim_sprite.animation
			frame = enemy.anim_sprite.frame
		print("[EnemyStateAttack:%s] %s | enemy_pos=%s velocity=%s player_pos=%s distance=%.1f anim=%s frame=%d hurtbox=%s" % [enemy.name, message, enemy.global_position, enemy.velocity, player_pos, distance, anim_name, frame, _hurt_box != null and _hurt_box.monitoring])
