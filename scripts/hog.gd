class_name Hog
extends BaseEnemy

enum HogState {
	IDLE,
	AGGRO,
	JAB,
	WINDUP,
	ROLL,
	DECELERATE,
	DAZED,
	COOLDOWN,
}

@export var aggro_range: float = 150.0
@export var jab_range: float = 34.0
@export var jab_lunge_speed: float = 150.0
@export var jab_damage: int = 7
@export var jab_cooldown: float = 1.0
@export var curl_trigger_range: float = 96.0
@export var windup_duration: float = 0.8
@export var roll_speed: float = 245.0
@export var roll_max_distance: float = 180.0
@export var reflect_damage_amount: int = 8
@export var daze_duration: float = 2.0
@export var roll_cooldown: float = 3.0
@export var walk_speed: float = 46.0
@export var wander_change_interval: float = 1.8
@export var roll_friction: float = 520.0
@export var roll_hit_knockback: float = 320.0

@export var jab_hurt_box_path: NodePath
@export var roll_hurt_box_path: NodePath
@export var body_visual_path: NodePath

var is_curled: bool = false

var _player: Node2D
var _state: HogState = HogState.IDLE
var _state_timer: float = 0.0
var _jab_cooldown_timer: float = 0.0
var _roll_cooldown_timer: float = 0.0
var _wander_timer: float = 0.0
var _wander_direction: Vector2 = Vector2.ZERO
var _locked_roll_direction: Vector2 = Vector2.RIGHT
var _roll_start_position: Vector2 = Vector2.ZERO

@onready var jab_hurt_box: HurtBox = get_node_or_null(jab_hurt_box_path) as HurtBox
@onready var roll_hurt_box: HurtBox = get_node_or_null(roll_hurt_box_path) as HurtBox
@onready var body_visual: Node2D = get_node_or_null(body_visual_path) as Node2D

func _ready() -> void:
	quest_enemy_id = "hog"
	hp_bar_offset = Vector2(0.0, -24.0)
	hp_bar_scale = Vector2(0.65, 0.65)
	_base_ready()
	_configure_hurt_boxes()
	_pick_wander_direction()
	play_anim("idle")

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_update_world_sorting()
	_player = _player if _player != null else get_tree().get_first_node_in_group("player") as Node2D
	_jab_cooldown_timer = maxf(_jab_cooldown_timer - delta, 0.0)
	_roll_cooldown_timer = maxf(_roll_cooldown_timer - delta, 0.0)
	if is_hurt:
		_tick_hurt(delta)
		_apply_enemy_separation(delta)
		move_and_slide()
		return
	_tick_state(delta)
	_apply_enemy_separation(delta)
	move_and_slide()
	_handle_roll_collisions()
	if _state != HogState.ROLL:
		_resolve_player_body_overlap()
	_debug_status_base()

func _tick_state(delta: float) -> void:
	match _state:
		HogState.IDLE:
			_process_idle(delta)
		HogState.AGGRO:
			_process_aggro()
		HogState.JAB:
			_process_jab(delta)
		HogState.WINDUP:
			_process_windup(delta)
		HogState.ROLL:
			_process_roll(delta)
		HogState.DECELERATE:
			_process_decelerate(delta)
		HogState.DAZED:
			_process_dazed(delta)
		HogState.COOLDOWN:
			_process_cooldown(delta)

func _process_idle(delta: float) -> void:
	if _player != null and global_position.distance_to(_player.global_position) <= aggro_range:
		_change_state(HogState.AGGRO)
		return
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_pick_wander_direction()
	velocity = _wander_direction * walk_speed * 0.45
	play_anim("walk" if velocity.length_squared() > 0.01 else "idle")

func _process_aggro() -> void:
	if _player == null:
		_change_state(HogState.IDLE)
		return
	var to_player := _player.global_position - global_position
	var distance := to_player.length()
	if distance > aggro_range * 1.25:
		_change_state(HogState.IDLE)
		return
	if distance <= jab_range and _jab_cooldown_timer <= 0.0:
		_start_jab(to_player)
		return
	if distance <= curl_trigger_range and _roll_cooldown_timer <= 0.0:
		_start_windup(to_player)
		return
	velocity = to_player.normalized() * walk_speed
	play_anim("walk")

func _start_jab(to_player: Vector2) -> void:
	face_toward_point(_player.global_position if _player != null else global_position + to_player)
	_change_state(HogState.JAB, 0.15)
	velocity = to_player.normalized() * jab_lunge_speed
	play_anim("walk")
	if jab_hurt_box != null:
		jab_hurt_box.damage = jab_damage
		jab_hurt_box.monitoring = true
	var visual := body_visual if body_visual != null else anim_sprite
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector2(1.16, 0.84), 0.06)
	tween.tween_property(visual, "scale", Vector2.ONE, 0.08)

func _process_jab(delta: float) -> void:
	_state_timer -= delta
	if _state_timer > 0.0:
		return
	if jab_hurt_box != null:
		jab_hurt_box.monitoring = false
	_jab_cooldown_timer = jab_cooldown
	_change_state(HogState.COOLDOWN, 0.2)

func _start_windup(to_player: Vector2) -> void:
	_locked_roll_direction = to_player.normalized() if to_player.length_squared() > 0.01 else _last_direction
	face_toward_point(global_position + _locked_roll_direction)
	velocity = Vector2.ZERO
	_change_state(HogState.WINDUP, windup_duration)
	play_anim("walk")
	var visual := body_visual if body_visual != null else anim_sprite
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector2(1.0, 0.94), 0.12)
	tween.tween_property(visual, "scale", Vector2.ONE, 0.12)

func _process_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer -= delta
	if _state_timer <= 0.0:
		_start_roll()

func _start_roll() -> void:
	is_curled = true
	_roll_start_position = global_position
	velocity = _locked_roll_direction * roll_speed
	_change_state(HogState.ROLL)
	play_anim("curl")
	if roll_hurt_box != null:
		roll_hurt_box.monitoring = true

func _process_roll(delta: float) -> void:
	var visual := body_visual if body_visual != null else anim_sprite
	visual.rotation += 14.0 * delta * signf(velocity.x if absf(velocity.x) > 0.01 else _locked_roll_direction.x)
	if global_position.distance_to(_roll_start_position) >= roll_max_distance:
		_change_state(HogState.DECELERATE)

func _process_decelerate(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, roll_friction * delta)
	if velocity.length() <= 10.0:
		_end_roll(false)

func _process_dazed(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer -= delta
	if _state_timer <= 0.0:
		_end_roll(false)

func _process_cooldown(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer -= delta
	if _state_timer <= 0.0:
		_change_state(HogState.AGGRO if _player != null and global_position.distance_to(_player.global_position) <= aggro_range else HogState.IDLE)

func _handle_roll_collisions() -> void:
	if _state != HogState.ROLL:
		return
	for area in roll_hurt_box.get_overlapping_areas() if roll_hurt_box != null else []:
		if not area is HitBox:
			continue
		var owner_node := area.get_parent()
		if owner_node != null and owner_node.is_in_group("player"):
			if not roll_hurt_box._areas_hit_this_activation.has(area):
				roll_hurt_box._areas_hit_this_activation.append(area)
				area.take_damage(roll_hurt_box, false, roll_hurt_box.damage)
			_end_roll(true)
			return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Node and not collider.is_in_group("player") and not collider.is_in_group("enemies"):
			_start_daze()
			return

func _start_daze() -> void:
	velocity = Vector2.ZERO
	_change_state(HogState.DAZED, daze_duration)
	is_curled = false
	if roll_hurt_box != null:
		roll_hurt_box.monitoring = false
	play_anim("curl")
	var visual := body_visual if body_visual != null else anim_sprite
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector2(1.18, 0.82), 0.1)
	tween.tween_property(visual, "scale", Vector2.ONE, 0.14)

func _end_roll(hit_player: bool) -> void:
	is_curled = false
	velocity = Vector2.ZERO
	_roll_cooldown_timer = roll_cooldown
	if roll_hurt_box != null:
		roll_hurt_box.monitoring = false
	var visual := body_visual if body_visual != null else anim_sprite
	visual.rotation = 0.0
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector2(1.18, 0.82), 0.08)
	tween.tween_property(visual, "scale", Vector2.ONE, 0.12)
	_change_state(HogState.COOLDOWN, 0.25 if hit_player else 0.15)
	play_anim("walk")

func _change_state(new_state: HogState, duration: float = 0.0) -> void:
	_state = new_state
	_state_timer = duration

func _configure_hurt_boxes() -> void:
	if jab_hurt_box != null:
		jab_hurt_box.damage = jab_damage
		jab_hurt_box.monitoring = false
		jab_hurt_box.monitorable = false
	if roll_hurt_box != null:
		roll_hurt_box.damage = 12
		roll_hurt_box.knockback_force = roll_hit_knockback
		roll_hurt_box.monitoring = false
		roll_hurt_box.monitorable = false

func _pick_wander_direction() -> void:
	_wander_timer = wander_change_interval
	_wander_direction = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	if _wander_direction == Vector2.ZERO:
		_wander_direction = Vector2.DOWN

func _on_hit_box_damaged(hurt_box: HurtBox, is_crit: bool, final_damage: int) -> void:
	if is_curled:
		_reflect_damage_to_player(hurt_box)
		return
	if is_dead or is_hurt:
		return
	health = maxi(health - final_damage, 0)
	_update_hp_bar()
	damaged.emit()
	_spawn_floating_text(final_damage, is_crit)
	if is_crit:
		_shake_camera(1.5)
	if health <= 0:
		_die()
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var source_position := player.global_position if player != null else hurt_box.global_position
	_start_hurt((global_position - source_position).normalized() * hurt_box.knockback_force)

func _reflect_damage_to_player(hurt_box: HurtBox) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("take_reflect_damage"):
		player.take_reflect_damage(reflect_damage_amount, global_position, hurt_box.knockback_force)
	_spawn_floating_text(reflect_damage_amount, false)
	_shake_camera(1.0)

func _start_hurt(knockback: Vector2) -> void:
	is_hurt = true
	velocity = knockback
	anim_sprite.modulate = Color(1.5, 0.3, 0.3)
	get_tree().create_timer(flash_duration).timeout.connect(_finish_hurt, CONNECT_ONE_SHOT)

func _tick_hurt(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, knockback_decay * delta * 100.0)

func _finish_hurt() -> void:
	if is_dead:
		return
	is_hurt = false
	anim_sprite.modulate = Color.WHITE

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	is_curled = false
	if hp_bar != null:
		hp_bar.force_hide()
	if jab_hurt_box != null:
		jab_hurt_box.set_deferred("monitoring", false)
	if roll_hurt_box != null:
		roll_hurt_box.set_deferred("monitoring", false)
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	var collision_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if hit_box != null:
		hit_box.set_deferred("monitoring", false)
		hit_box.set_deferred("monitorable", false)
	SaveManager.mark_enemy_defeated(self)
	_spawn_gold_drop()
	PlayerStats.add_xp(xp_reward)
	_report_quest_kill()
	SaveManager.save_game()
	var tween := create_tween()
	tween.tween_property(anim_sprite, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
