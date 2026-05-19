class_name FrogBoss
extends "res://scripts/bosses/base_boss.gd"

enum BossState {
	IDLE,
	CHASE,
	SHOTGUN_WINDUP,
	SHOTGUN_FIRE,
	POISON_WINDUP,
	POISON_FIRE,
	MUD_WINDUP,
	MUD_SLAM,
	MUD_LINGER,
	DIVE_WINDUP,
	DIVE,
	SWIM,
	RISE,
	RAGE,
	RECOVER,
	DEAD,
}

const DEFAULT_MAX_HEALTH := 380
const DEFAULT_XP_REWARD := 260
@export var aggro_range: float = 360.0
@export var chase_speed: float = 68.0
@export var phase_two_speed_bonus: float = 24.0
@export var opening_idle_duration: float = 1.0
@export var first_phase_move_delay: float = 1.6
@export var second_phase_move_delay: float = 0.7
@export var body_player_clearance: float = 48.0
@export var shotgun_damage: int = 10
@export var shotgun_projectile_count: int = 7
@export var shotgun_spread: float = 0.72
@export var phase_two_extra_shotgun_projectiles: int = 2
@export var phase_two_shotgun_spread_bonus: float = 0.16
@export var poison_damage: int = 6
@export var poison_spread: float = 0.28
@export var poison_dot_damage: int = 3
@export var poison_dot_interval: float = 0.9
@export var poison_dot_ticks: int = 5
@export var mud_damage: int = 18
@export var mud_aoe_radius_p1: float = 72.0
@export var mud_aoe_radius_p2: float = 110.0
@export var mud_linger_duration: float = 3.0
@export_range(0.1, 1.0, 0.05) var mud_slow_ratio: float = 0.45
@export_range(0.1, 1.0, 0.05) var mud_slow_ratio_p2: float = 0.28
@export var mud_slow_duration: float = 1.8
@export var first_phase_dive_aoe_radius: float = 64.0
@export var second_phase_dive_aoe_radius: float = 98.0
@export var dive_knockup_force: float = 340.0
@export var dive_stun_duration: float = 0.9
@export var second_phase_dive_lock_time: float = 0.12
@export var tadpoles_per_spawn: int = 3
@export var tadpole_spawn_interval: float = 5.0
@export var tadpole_spawn_radius: float = 96.0
@export var spit_projectile_scene: PackedScene
@export var tadpole_scene: PackedScene

@onready var body_visual: Node2D = $Visual
@onready var body_sprite: AnimatedSprite2D = $Visual/Sprite
@onready var attack_host: Node2D = $BossAttackHost
@onready var slam_box: HurtBox = $BossAttackHost/SlamHurtBox
@onready var rise_aoe: Polygon2D = $RiseAoE

var _state: BossState = BossState.IDLE
var _state_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _last_attack: String = ""
var _phase_two: bool = false
var _player: Node2D
var _last_player_position: Vector2 = Vector2.ZERO
var _player_velocity: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2.RIGHT
var _rage_started: bool = false
var _tadpole_spawn_timer: float = 0.0
var _swim_target: Vector2 = Vector2.ZERO
var _rise_has_hit: bool = false
var _mud_zone_active: bool = false
var _mud_zone_timer: float = 0.0
var _mud_zone_position: Vector2 = Vector2.ZERO
var _mud_zone_radius: float = 0.0
var _mud_player_inside: bool = false

func get_facing_direction() -> Vector2:
	return _facing

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	slam_box.damage = mud_damage
	_set_attack_boxes(false)
	_boss_ready(DEFAULT_MAX_HEALTH, DEFAULT_XP_REWARD, "Frog Boss", Vector2(0.0, -44.0))
	_setup_boss_state_machine(BossState.keys(), BossState.IDLE, opening_idle_duration)
	_refresh_visual_animation(true)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_update_world_sorting()
	_refresh_player_tracking(delta)
	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	if _phase_two and _state != BossState.RAGE:
		_tadpole_spawn_timer -= delta
		if _tadpole_spawn_timer <= 0.0:
			_spawn_tadpoles()
			_tadpole_spawn_timer = tadpole_spawn_interval
	_state_timer -= delta
	_process_mud_zone(delta)
	_update_visual(delta)
	_tick_boss_state_machine(delta)
	_keep_body_out_of_player(delta)
	if _state != BossState.SWIM and _state != BossState.DIVE:
		_apply_enemy_separation(delta)
	move_and_slide()
	_debug_status()

func _physics_boss_state(state_id: int, delta: float) -> void:
	match state_id:
		BossState.IDLE:
			_process_idle()
		BossState.CHASE:
			_process_chase()
		BossState.SHOTGUN_WINDUP:
			_process_shotgun_windup()
		BossState.SHOTGUN_FIRE:
			_process_shotgun_fire()
		BossState.POISON_WINDUP:
			_process_poison_windup()
		BossState.POISON_FIRE:
			_process_poison_fire()
		BossState.RAGE:
			_process_rage()
		BossState.MUD_WINDUP:
			_process_mud_windup()
		BossState.MUD_SLAM:
			_process_mud_slam()
		BossState.MUD_LINGER:
			_process_mud_linger()
		BossState.DIVE_WINDUP:
			_process_dive_windup()
		BossState.DIVE:
			_process_dive()
		BossState.SWIM:
			_process_swim(delta)
		BossState.RISE:
			_process_rise()
		BossState.RECOVER:
			_process_recover()

func _refresh_player_tracking(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		return
	if _last_player_position != Vector2.ZERO and delta > 0.0:
		_player_velocity = (_player.global_position - _last_player_position) / delta
	_last_player_position = _player.global_position

func _process_idle() -> void:
	velocity = Vector2.ZERO
	if _state_timer > 0.0 or _player == null:
		return
	if global_position.distance_to(_player.global_position) <= aggro_range:
		_change_boss_state(BossState.CHASE)

func _process_chase() -> void:
	if _player == null:
		_change_boss_state(BossState.IDLE, 0.4)
		return
	var to_player := _player.global_position - global_position
	var distance := to_player.length()
	_face(to_player)
	if _cooldown_timer <= 0.0 and distance <= aggro_range:
		_pick_attack(distance)
		return
	var speed := chase_speed + (phase_two_speed_bonus if _phase_two else 0.0)
	var desired_distance := 72.0 if _phase_two else 58.0
	if distance > desired_distance:
		velocity = to_player.normalized() * speed
	else:
		var strafe := to_player.normalized().orthogonal()
		velocity = strafe * speed * 0.55

func _process_shotgun_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	if _state_timer <= 0.0:
		_change_boss_state(BossState.SHOTGUN_FIRE, 0.12)

func _process_shotgun_fire() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		_fire_shotgun()
		_change_boss_state(BossState.RECOVER, 0.5 if _phase_two else 0.7)

func _process_poison_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_predict_player(0.4) - global_position)
	if _state_timer <= 0.0:
		_change_boss_state(BossState.POISON_FIRE, 0.1)

func _process_poison_fire() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		_fire_poison()
		_change_boss_state(BossState.RECOVER, 0.55 if _phase_two else 0.75)

func _process_rage() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	if _state_timer <= 0.0:
		_spawn_tadpoles()
		_tadpole_spawn_timer = tadpole_spawn_interval
		_cooldown_timer = 0.0
		_change_boss_state(BossState.CHASE)

func _process_mud_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	if _state_timer <= 0.0:
		slam_box.damage = mud_damage
		slam_box.knockback_force = 260.0
		var radius := mud_aoe_radius_p2 if _phase_two else mud_aoe_radius_p1
		slam_box.scale = Vector2(radius / 48.0, radius / 48.0)
		slam_box.monitoring = true
		_start_mud_zone()
		_shake_camera(1.8)
		_change_boss_state(BossState.MUD_SLAM, 0.22)

func _process_mud_slam() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		slam_box.monitoring = false
		slam_box.damage = mud_damage
		slam_box.knockback_force = 340.0
		slam_box.scale = Vector2.ONE
		_change_boss_state(BossState.MUD_LINGER, mud_linger_duration)

func _process_mud_linger() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		_clear_mud_zone()
		_change_boss_state(BossState.RECOVER, 0.22 if _phase_two else 0.34)

func _process_dive_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_swim_target = _predict_player(0.75 if _phase_two else 0.25)
		_face(_swim_target - global_position)
	_update_aoe_marker(_swim_target, true)
	if _state_timer <= 0.0:
		_change_boss_state(BossState.DIVE, 0.2 if _phase_two else 0.34)

func _process_dive() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		_change_boss_state(BossState.SWIM, 0.72 if _phase_two else 1.15)

func _process_swim(delta: float) -> void:
	if _phase_two and _player != null and _state_timer > second_phase_dive_lock_time:
		_swim_target = _predict_player(0.55)
	_update_aoe_marker(_swim_target, true)
	var to_target := _swim_target - global_position
	var swim_speed := 560.0 if _phase_two else 285.0
	if to_target.length() <= maxf(swim_speed * delta, 12.0) or _state_timer <= 0.0:
		global_position = _clear_position_away_from_player(_swim_target)
		velocity = Vector2.ZERO
		_change_boss_state(BossState.RISE, 0.3)
	else:
		velocity = to_target.normalized() * swim_speed

func _process_rise() -> void:
	velocity = Vector2.ZERO
	_update_aoe_marker(global_position, true)
	if not _rise_has_hit:
		_rise_has_hit = true
		_trigger_rise_aoe()
	if _state_timer <= 0.0:
		_update_aoe_marker(global_position, false)
		_change_boss_state(BossState.RECOVER, 0.34 if _phase_two else 0.46)

func _process_recover() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		_change_boss_state(BossState.CHASE)

func _pick_attack(distance: float) -> void:
	var attack := ""
	if distance <= 85.0 and _last_attack != "mud":
		attack = "mud"
	elif distance >= 200.0 and _last_attack != "dive":
		attack = "dive"
	elif distance >= 110.0 and _player_velocity.length() < 65.0 and _last_attack != "poison":
		attack = "poison"
	elif distance >= 85.0 and distance < 220.0 and _last_attack != "shotgun":
		attack = "shotgun"
	else:
		var pool := ["shotgun", "poison", "mud", "dive"]
		pool.erase(_last_attack)
		attack = pool[randi() % pool.size()]
	_last_attack = attack
	match attack:
		"shotgun":
			_change_boss_state(BossState.SHOTGUN_WINDUP, 0.3 if _phase_two else 0.45)
		"poison":
			_change_boss_state(BossState.POISON_WINDUP, 0.35 if _phase_two else 0.5)
		"mud":
			_change_boss_state(BossState.MUD_WINDUP, 0.28 if _phase_two else 0.42)
		"dive":
			_swim_target = _predict_player(0.75 if _phase_two else 0.25)
			_change_boss_state(BossState.DIVE_WINDUP, 0.34 if _phase_two else 0.95)
		_:
			_change_boss_state(BossState.SHOTGUN_WINDUP, 0.4)

func _enter_boss_state(new_state: BossState, duration: float = 0.0) -> void:
	var old_state := _state
	_state = new_state
	_state_timer = duration
	_rise_has_hit = false
	_debug_print("state %s -> %s duration=%.2f" % [BossState.keys()[old_state], BossState.keys()[new_state], duration])
	if new_state != BossState.MUD_SLAM:
		slam_box.monitoring = false
	if new_state == BossState.DIVE:
		_start_dive()
	elif new_state == BossState.SWIM:
		_set_submerged(true)
	elif new_state == BossState.RISE:
		global_position = _clear_position_away_from_player(global_position)
		_set_submerged(false)
		_shake_camera(2.4)
	elif new_state == BossState.RECOVER:
		_cooldown_timer = _move_delay()
	elif new_state != BossState.DIVE_WINDUP and new_state != BossState.MUD_LINGER:
		_update_aoe_marker(global_position, false)
	_refresh_visual_animation(true)

func _move_delay() -> float:
	return second_phase_move_delay if _phase_two else first_phase_move_delay

func _keep_body_out_of_player(delta: float) -> void:
	if _player == null or $CollisionShape2D.disabled or velocity == Vector2.ZERO:
		return
	var predicted_position := global_position + velocity * delta
	var to_player := _player.global_position - global_position
	if to_player.length_squared() <= 0.01:
		velocity = Vector2.ZERO
		return
	var current_distance := global_position.distance_to(_player.global_position)
	var predicted_distance := predicted_position.distance_to(_player.global_position)
	if predicted_distance < body_player_clearance and predicted_distance <= current_distance:
		velocity = Vector2.ZERO

func _clear_position_away_from_player(target_position: Vector2) -> Vector2:
	if _player == null:
		return target_position
	var from_player := target_position - _player.global_position
	if from_player.length() >= body_player_clearance:
		return target_position
	var direction := from_player.normalized()
	if direction == Vector2.ZERO:
		direction = -_facing.normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.DOWN
	var cleared_position := _player.global_position + direction * body_player_clearance
	return cleared_position

func _face(vector: Vector2) -> void:
	if vector.length_squared() <= 0.01:
		return
	_facing = vector.normalized()
	attack_host.update_direction(_facing)
	body_visual.scale.x = -1.0 if _facing.x < 0.0 else 1.0
	_refresh_visual_animation(false)

func _refresh_visual_animation(restart: bool = false) -> void:
	match _state:
		BossState.SHOTGUN_WINDUP, BossState.SHOTGUN_FIRE, BossState.POISON_WINDUP, BossState.POISON_FIRE:
			_play_visual_animation("tongue", restart)
		_:
			_play_visual_animation("idle", restart)

func _play_visual_animation(prefix: String, restart: bool = false) -> void:
	if body_sprite == null or body_sprite.sprite_frames == null:
		return
	var animation_name := "%s_%s" % [prefix, _visual_direction_suffix()]
	if not body_sprite.sprite_frames.has_animation(animation_name):
		animation_name = "%s_down" % prefix
	if not body_sprite.sprite_frames.has_animation(animation_name):
		return
	if restart or body_sprite.animation != animation_name:
		body_sprite.play(animation_name)

func _visual_direction_suffix() -> String:
	if absf(_facing.y) > absf(_facing.x) + 0.12:
		return "up" if _facing.y < 0.0 else "down"
	return "side"

func _predict_player(seconds: float) -> Vector2:
	if _player == null:
		return global_position
	var predicted := _player.global_position + _player_velocity.limit_length(150.0) * seconds
	return predicted

func _start_dive() -> void:
	var tween := create_tween()
	tween.tween_property(body_visual, "scale", Vector2(1.28 * signf(body_visual.scale.x), 0.22), 0.16)
	tween.parallel().tween_property(body_visual, "modulate:a", 0.25, 0.16)

func _set_submerged(submerged: bool) -> void:
	hit_box.monitoring = not submerged
	$CollisionShape2D.set_deferred("disabled", submerged)
	$BodyBlocker/CollisionShape2D.set_deferred("disabled", submerged)
	body_visual.visible = not submerged
	if submerged:
		modulate.a = 0.45
	else:
		modulate.a = 1.0
		body_visual.modulate.a = 1.0

func _update_aoe_marker(target_position: Vector2, active: bool) -> void:
	if _mud_zone_active:
		return
	rise_aoe.visible = active
	if not active:
		return
	rise_aoe.modulate = Color.WHITE
	rise_aoe.global_position = target_position
	var radius := second_phase_dive_aoe_radius if _phase_two else first_phase_dive_aoe_radius
	rise_aoe.scale = Vector2(radius, radius)

func _start_mud_zone() -> void:
	_mud_zone_active = true
	_mud_zone_timer = mud_linger_duration
	_mud_zone_position = global_position
	_mud_zone_radius = mud_aoe_radius_p2 if _phase_two else mud_aoe_radius_p1
	rise_aoe.visible = true
	rise_aoe.modulate = Color(0.42, 0.28, 0.12, 0.58)
	rise_aoe.global_position = _mud_zone_position
	rise_aoe.scale = Vector2(_mud_zone_radius, _mud_zone_radius)
	_apply_mud_slow_to_player()

func _process_mud_zone(delta: float) -> void:
	if not _mud_zone_active:
		return
	_mud_zone_timer -= delta
	_apply_mud_slow_to_player()
	if _mud_zone_timer <= 0.0:
		_clear_mud_zone()

func _apply_mud_slow_to_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("apply_slow"):
		return
	if _mud_zone_position.distance_to(player.global_position) <= _mud_zone_radius:
		_mud_player_inside = true
		player.apply_slow(mud_slow_ratio_p2 if _phase_two else mud_slow_ratio, mud_slow_duration)
	else:
		_mud_player_inside = false

func _clear_mud_zone() -> void:
	_mud_zone_active = false
	_mud_zone_timer = 0.0
	_mud_player_inside = false
	rise_aoe.visible = false
	rise_aoe.modulate = Color.WHITE

func _trigger_rise_aoe() -> void:
	_shake_camera(3.4)
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	var radius := second_phase_dive_aoe_radius if _phase_two else first_phase_dive_aoe_radius
	if distance > radius:
		return
	if player.has_method("try_parry_direct_attack") and player.try_parry_direct_attack(self):
		return
	if player.has_method("apply_knockup_stun"):
		player.apply_knockup_stun(dive_knockup_force, dive_stun_duration)

func _fire_shotgun() -> void:
	if spit_projectile_scene == null:
		return
	var base_direction := _facing.normalized()
	var angles := _shotgun_angles()
	for angle in angles:
		_spawn_spit(base_direction.rotated(angle), shotgun_damage, false)

func _fire_poison() -> void:
	if spit_projectile_scene == null:
		return
	var base_direction := _facing.normalized()
	for angle in _poison_angles():
		_spawn_spit(base_direction.rotated(angle), poison_damage, true)

func _spawn_spit(direction: Vector2, damage: int, is_poison: bool) -> void:
	var projectile = spit_projectile_scene.instantiate()
	SceneTransition.add_to_active_world(projectile)
	projectile.global_position = global_position + direction * 30.0 + Vector2(0.0, -8.0)
	if projectile.has_method("setup"):
		projectile.setup(direction, damage)
	if is_poison:
		projectile.set_meta("is_poison", true)
		projectile.set_meta("poison_dot_damage", poison_dot_damage)
		projectile.set_meta("poison_dot_interval", poison_dot_interval)
		projectile.set_meta("poison_dot_ticks", poison_dot_ticks)
	if projectile.has_method("set_poison_visual"):
		projectile.set_poison_visual(is_poison)

func _shotgun_angles() -> Array[float]:
	var angles: Array[float] = []
	var count := maxi(shotgun_projectile_count + (phase_two_extra_shotgun_projectiles if _phase_two else 0), 3)
	var denominator := maxf(float(count - 1), 1.0)
	var spread := shotgun_spread + (phase_two_shotgun_spread_bonus if _phase_two else 0.0)
	for i in count:
		var ratio := float(i) / denominator
		angles.append(lerpf(-spread, spread, ratio))
	return angles

func _poison_angles() -> Array[float]:
	if not _phase_two:
		return [0.0]
	return [-poison_spread, 0.0, poison_spread]

func _on_hit_box_damaged(hurt_box: HurtBox, is_crit: bool, final_damage: int) -> void:
	if is_dead:
		return
	var reduced_damage := final_damage
	health = maxi(health - reduced_damage, 0)
	_spawn_floating_text(reduced_damage, is_crit)
	_update_health()
	if health <= 0:
		_die()

func _update_health() -> void:
	_update_boss_health_bar()
	if not _phase_two and health <= floori(float(max_health) / 2.0):
		_start_phase_two_rage()

func _start_phase_two_rage() -> void:
	if _rage_started:
		return
	_phase_two = true
	_rage_started = true
	modulate = Color(1.28, 0.82, 0.82)
	_shake_camera(3.0)
	_change_boss_state(BossState.RAGE, 1.15)

func _set_attack_boxes(active: bool) -> void:
	slam_box.monitoring = active

func _spawn_tadpoles() -> void:
	if tadpole_scene == null or is_dead:
		return
	var count := maxi(tadpoles_per_spawn, 1)
	for i in count:
		var tadpole = tadpole_scene.instantiate()
		var world := SceneTransition.get_active_world()
		if world == null:
			continue
		world.call_deferred("add_child", tadpole)
		var angle := TAU * (float(i) / float(count)) + randf_range(-0.35, 0.35)
		var distance := randf_range(tadpole_spawn_radius * 0.55, tadpole_spawn_radius)
		tadpole.global_position = global_position + Vector2.RIGHT.rotated(angle) * distance

func _update_visual(delta: float) -> void:
	var pulse := sin(Time.get_ticks_msec() * 0.006)
	var target_scale := Vector2(1.0 + pulse * 0.025, 1.0 - pulse * 0.018)
	match _state:
		BossState.MUD_WINDUP:
			target_scale = Vector2(1.18, 0.82)
		BossState.MUD_SLAM:
			target_scale = Vector2(1.32, 0.65)
		BossState.DIVE_WINDUP:
			target_scale = Vector2(1.0, 1.18)
		BossState.RAGE:
			target_scale = Vector2(1.22 + pulse * 0.06, 1.12 - pulse * 0.04)
	if _facing.x < 0.0:
		target_scale.x = -target_scale.x
	body_visual.scale = body_visual.scale.lerp(target_scale, delta * 12.0)

func _die() -> void:
	_state = BossState.DEAD
	_begin_boss_death()
	_set_attack_boxes(false)
	_clear_mud_zone()
	_finish_boss_defeat()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.45)
	tween.tween_callback(queue_free)

func _debug_status() -> void:
	if not debug_prints:
		return
	if Engine.get_physics_frames() < _last_debug_status_frame + 30:
		return
	_last_debug_status_frame = Engine.get_physics_frames()
	var player_pos := _player.global_position if _player != null else Vector2.ZERO
	var distance := global_position.distance_to(player_pos) if _player != null else -1.0
	_debug_print("status state=%s pos=%s velocity=%s hp=%d/%d phase_two=%s cooldown=%.2f timer=%.2f player_pos=%s distance=%.1f facing=%s last_attack=%s" % [BossState.keys()[_state], global_position, velocity, health, max_health, _phase_two, _cooldown_timer, _state_timer, player_pos, distance, _facing, _last_attack])

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[FrogBossDebug:%s] %s" % [name, message])

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
