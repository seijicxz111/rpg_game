class_name Player extends CharacterBody2D

signal direction_changed(new_direction: Vector2)
signal health_changed(new_health: int)
signal stamina_changed(new_stamina: float)

const ANIM_FRAME_SIZE: Vector2i = Vector2i(64, 64)
const ANIM_ROWS: Dictionary = {
	"down": 0,
	"side": 2,
	"up": 3,
}

var direction: Vector2 = Vector2.ZERO
var cardinal_direction: Vector2 = Vector2.DOWN
var is_invincible: bool = false
var is_dead: bool = false
var is_hurt: bool = false
var is_stunned: bool = false
var is_dodge_rolling: bool = false
var is_parrying: bool = false
var pending_stun_duration: float = 0.0
var pending_stun_knockup_force: float = 0.0
@export var debug_collision_prints: bool = false
@export var debug_status_prints: bool = false
@export var debug_combat_prints: bool = false
@export var invulnerability_flash_speed: float = 18.0
@export var invulnerability_flash_color: Color = Color(2.2, 2.2, 2.2, 1.0)
var _last_enemy_collision_print_frame: int = -1000
var _last_status_print_frame: int = -1000
var _last_dodged_feedback_frame: int = -1000
var _initial_spawn_position: Vector2 = Vector2.ZERO
var _slow_ratio: float = 1.0
var _slow_timer: float = 0.0
var _poison_timer: float = 0.0
var _poison_interval: float = 0.0
var _poison_damage: int = 0
var _poison_ticks: int = 0

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var state_machine: StateMachine = $StateMachine
@onready var hit_box: HitBox = $HitBox
@onready var attack_audio: AudioStreamPlayer2D = get_node_or_null("StateAudio/AttackAudio") as AudioStreamPlayer2D
@onready var critical_audio: AudioStreamPlayer2D = get_node_or_null("StateAudio/CriticalAudio") as AudioStreamPlayer2D
@onready var dodge_audio: AudioStreamPlayer2D = get_node_or_null("StateAudio/DodgeAudio") as AudioStreamPlayer2D
@onready var hurt_audio: AudioStreamPlayer2D = get_node_or_null("StateAudio/HurtAudio") as AudioStreamPlayer2D
@onready var sprint_audio: AudioStreamPlayer2D = get_node_or_null("StateAudio/SprintAudio") as AudioStreamPlayer2D
@onready var sprint_audio_component: Node = get_node_or_null("StateAudio/SprintAudioComponent")
@onready var parry_component: Node = get_node_or_null("ParryComponent")
@onready var poison_body_particles: GPUParticles2D = get_node_or_null("PoisonBodyParticles") as GPUParticles2D

const BASE_HEALTH: int = 100     # starting max HP at level 1
const FLOATING_TEXT_SCENE := preload("res://scenes/floating_text.tscn")
var base_health: int = BASE_HEALTH
var health: int = BASE_HEALTH
@export var base_move_speed: float = 200.0
@export_range(0.0, 0.5, 0.01) var movement_input_deadzone: float = 0.14
@export var run_speed_multiplier: float = 1.35
@export var move_acceleration: float = 1800.0
@export var move_deceleration: float = 2200.0
@export var move_turn_acceleration: float = 2400.0
@export var stop_velocity_threshold: float = 8.0
@export var idle_animation_speed_scale: float = 1.0
@export var min_walk_animation_speed_scale: float = 0.9
@export var max_walk_animation_speed_scale: float = 1.2
@export var min_run_animation_speed_scale: float = 1.05
@export var max_run_animation_speed_scale: float = 1.4
@export var max_stamina: float = 100.0
var stamina: float = 100.0
@export var stamina_regen_rate: float = 20.0
@export var stamina_regen_delay: float = 1.0
@export var sprint_stamina_cost_per_second: float = 16.0
var stamina_timer: float = 0.0

@export var hurt_duration: float = 0.4
@export var invincibility_duration: float = 0.45
@export var knockback_decay: float = 10.0

func _ready() -> void:
	add_to_group("player")
	SaveManager.register_player(self)
	_initial_spawn_position = global_position
	_ensure_run_animations()
	_ensure_attack_move_animations()
	State.player = self
	State.state_machine = state_machine
	state_machine.initialize($StateMachine/StateIdle)
	hit_box.damaged.connect(_on_hit_box_damaged)
	hit_box.missed.connect(_on_hit_box_missed)
	var player_hurt_box := get_node_or_null("PlayerInteractionsHost/HurtBox") as HurtBox
	if player_hurt_box != null and not player_hurt_box.critical_hit.is_connected(_on_player_critical_hit):
		player_hurt_box.critical_hit.connect(_on_player_critical_hit)
	PlayerStats.leveled_up.connect(_on_leveled_up)
	if not PlayerStats.stats_changed.is_connected(_on_stats_changed):
		PlayerStats.stats_changed.connect(_on_stats_changed)

	# Auto-load only once on boot. Scene transitions hand off runtime state directly.
	if SaveManager.has_save() and not SaveManager.has_loaded_once():
		SaveManager.load_game()

	var saved := SaveManager.consume_pending_player_data()
	if not saved.is_empty():
		# Rebase saved health onto the current level/VIT max HP.
		var saved_base_health := maxi(int(saved.get("base_health", BASE_HEALTH)), 1)
		var saved_health := clampi(int(saved.get("health", saved_base_health)), 0, saved_base_health)
		var saved_health_ratio := float(saved_health) / float(saved_base_health)
		base_health = _current_max_health_from_stats()
		health = clampi(roundi(float(base_health) * saved_health_ratio), 0, base_health)
		stamina = saved["stamina"]
		if saved["pos_x"] >= 0.0:
			global_position = Vector2(saved["pos_x"], saved["pos_y"])
		health_changed.emit(health)
		stamina_changed.emit(stamina)
		apply_stat_bonuses()
	else:
		# Fresh start — no save file
		base_health = _current_max_health_from_stats()
		health = base_health
		health_changed.emit(health)

func _process(_delta: float) -> void:
	_update_world_sorting()
	_update_invulnerability_flash()
	_process_status_effects(_delta)
	if is_stunned:
		direction = Vector2.ZERO
		return
	direction = get_movement_input()
	set_cardinal_direction()
	if stamina_timer > 0:
		stamina_timer -= _delta
	else:
		var old_stamina = stamina
		stamina += stamina_regen_rate * _delta
		stamina = clamp(stamina, 0, max_stamina)
		if stamina != old_stamina:
			stamina_changed.emit(stamina)

func _physics_process(_delta: float) -> void:
	_update_world_sorting()
	_update_invulnerability_flash()
	if is_hurt or is_stunned:
		velocity = velocity.move_toward(Vector2.ZERO, knockback_decay * _delta * 100)
	move_and_slide()
	_debug_status()
	_debug_enemy_collision()

func set_cardinal_direction() -> void:
	if direction == Vector2.ZERO:
		return
	var new_direction: Vector2
	if direction.y > 0:
		new_direction = Vector2.DOWN
	elif direction.y < 0:
		new_direction = Vector2.UP
	elif direction.x > 0:
		new_direction = Vector2.RIGHT
	else:
		new_direction = Vector2.LEFT
	if new_direction != cardinal_direction:
		cardinal_direction = new_direction
		direction_changed.emit(cardinal_direction)
	if cardinal_direction == Vector2.LEFT:
		animated_sprite_2d.flip_h = true
	elif cardinal_direction == Vector2.RIGHT:
		animated_sprite_2d.flip_h = false

func get_movement_input() -> Vector2:
	var raw_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var strength := raw_input.length()
	if strength <= movement_input_deadzone:
		return Vector2.ZERO
	var shaped_strength := inverse_lerp(movement_input_deadzone, 1.0, minf(strength, 1.0))
	return raw_input.normalized() * shaped_strength

func get_move_speed() -> float:
	return base_move_speed * (1.0 + PlayerStats.get_speed_bonus())

func get_run_speed() -> float:
	return get_move_speed() * run_speed_multiplier

func is_sprint_pressed() -> bool:
	if InputMap.has_action("sprint"):
		return Input.is_action_pressed("sprint")
	return Input.is_key_pressed(KEY_SHIFT)

func is_trying_to_run() -> bool:
	return direction != Vector2.ZERO and is_sprint_pressed() and stamina > 0.0

func consume_sprint_stamina(delta: float) -> bool:
	if sprint_stamina_cost_per_second <= 0.0:
		return true
	if stamina <= 0.0:
		stamina = 0.0
		stamina_changed.emit(stamina)
		return false
	var old_stamina := stamina
	stamina = maxf(stamina - sprint_stamina_cost_per_second * delta, 0.0)
	stamina_timer = stamina_regen_delay
	if stamina != old_stamina:
		stamina_changed.emit(stamina)
	return stamina > 0.0

func move_toward_direction(delta: float, speed: float = -1.0) -> void:
	var target_speed := speed if speed > 0.0 else get_move_speed_with_slow()
	var desired_velocity := direction * target_speed
	var accel := move_acceleration
	if direction == Vector2.ZERO:
		accel = move_deceleration
	elif velocity != Vector2.ZERO and desired_velocity.dot(velocity.normalized()) < 0.4:
		accel = move_turn_acceleration
	velocity = velocity.move_toward(desired_velocity, accel * delta)
	if direction == Vector2.ZERO and velocity.length() < stop_velocity_threshold:
		velocity = Vector2.ZERO

func decelerate_to_stop(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, move_deceleration * delta)
	if velocity.length() < stop_velocity_threshold:
		velocity = Vector2.ZERO

func _debug_enemy_collision() -> void:
	if not debug_collision_prints:
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Node and collider.is_in_group("enemies"):
			if Engine.get_physics_frames() >= _last_enemy_collision_print_frame + 20:
				_last_enemy_collision_print_frame = Engine.get_physics_frames()
				print("[PlayerCollision] touching enemy=%s normal=%s player_velocity=%s enemy_pos=%s player_pos=%s" % [collider.name, collision.get_normal(), velocity, collider.global_position, global_position])
			return

func _debug_status() -> void:
	if not debug_status_prints:
		return
	if Engine.get_physics_frames() < _last_status_print_frame + 30:
		return
	_last_status_print_frame = Engine.get_physics_frames()
	var state_name := "none"
	if state_machine != null and state_machine.current_state != null:
		state_name = state_machine.current_state.name
	print("[PlayerDebug] pos=%s velocity=%s direction=%s cardinal=%s anim=%s state=%s hp=%d/%d stamina=%.1f invincible=%s hurt=%s stunned=%s" % [global_position, velocity, direction, cardinal_direction, animated_sprite_2d.animation, state_name, health, base_health, stamina, is_invincible, is_hurt, is_stunned])

func update_animation(state: String) -> void:
	var anim_name := state + "_" + anim_direction()
	if animated_sprite_2d.sprite_frames != null and animated_sprite_2d.sprite_frames.has_animation(anim_name):
		if animated_sprite_2d.animation != anim_name or not animated_sprite_2d.is_playing():
			animated_sprite_2d.play(anim_name)
	else:
		var fallback_anim := "punch_" + anim_direction()
		if animated_sprite_2d.animation != fallback_anim or not animated_sprite_2d.is_playing():
			animated_sprite_2d.play(fallback_anim)
	_update_locomotion_animation_speed(state)

func anim_direction() -> String:
	if cardinal_direction == Vector2.DOWN:
		return "down"
	elif cardinal_direction == Vector2.UP:
		return "up"
	else:
		return "side"

func _update_locomotion_animation_speed(state: String) -> void:
	if animated_sprite_2d == null:
		return
	if state == "walk":
		var speed_ratio := clampf(velocity.length() / maxf(get_move_speed(), 1.0), 0.0, 1.0)
		animated_sprite_2d.speed_scale = lerpf(min_walk_animation_speed_scale, max_walk_animation_speed_scale, speed_ratio)
	elif state == "run":
		var run_speed_ratio := clampf(velocity.length() / maxf(get_run_speed(), 1.0), 0.0, 1.0)
		animated_sprite_2d.speed_scale = lerpf(min_run_animation_speed_scale, max_run_animation_speed_scale, run_speed_ratio)
	elif state == "idle":
		animated_sprite_2d.speed_scale = idle_animation_speed_scale
	else:
		animated_sprite_2d.speed_scale = 1.0

func is_nearly_stopped() -> bool:
	return velocity.length() <= stop_velocity_threshold

func play_state_audio(audio_name: StringName, restart: bool = true) -> void:
	var audio := _get_state_audio(audio_name)
	if audio == null or not is_instance_valid(audio) or not audio.is_inside_tree():
		return
	if audio.playing:
		if not restart:
			return
		audio.stop()
	audio.play()

func stop_state_audio(audio_name: StringName) -> void:
	var audio := _get_state_audio(audio_name)
	if audio != null and is_instance_valid(audio) and audio.is_inside_tree():
		audio.stop()

func start_sprint_audio() -> void:
	if sprint_audio_component != null:
		sprint_audio_component.start()

func finish_sprint_audio() -> void:
	if sprint_audio_component != null:
		sprint_audio_component.stop()

func _get_state_audio(audio_name: StringName) -> AudioStreamPlayer2D:
	match audio_name:
		&"attack":
			return attack_audio
		&"critical":
			return critical_audio
		&"dodge":
			return dodge_audio
		&"hurt":
			return hurt_audio
		&"sprint":
			return sprint_audio
	return null

# ── Updated: accepts new crit parameters (player attacks don't crit player, so ignored) ──
func _on_hit_box_damaged(hurt_box: HurtBox, _is_crit: bool, final_damage: int) -> void:
	if is_invincible or is_dead:
		if is_dodge_rolling:
			_show_dodged_feedback()
		_debug_combat("ignored damage=%d invincible=%s dead=%s pos=%s hurt_box=%s" % [final_damage, is_invincible, is_dead, global_position, hurt_box.name])
		return
	var reduced_damage := maxi(1, roundi(float(final_damage) * (1.0 - PlayerStats.get_damage_reduction())))
	_debug_combat("took damage=%d reduced=%d from=%s player_pos=%s source_pos=%s hp_before=%d" % [final_damage, reduced_damage, hurt_box.name, global_position, hurt_box.global_position, health])
	health -= reduced_damage
	health_changed.emit(health)
	if health <= 0:
		_die()
		return
	var cam = get_tree().get_first_node_in_group("camera")
	if cam and cam.has_method("shake"):
		cam.shake(1.0)
	# Use orc position (hurt_box parent) not the HurtBox node position
	var knockback_dir = (global_position - hurt_box.get_parent().global_position).normalized()
	_play_hurt(knockback_dir * hurt_box.knockback_force)

func take_reflect_damage(amount: int, source_position: Vector2, knockback_force: float = 180.0) -> void:
	if is_dead:
		return
	var reflected_damage := maxi(amount, 1)
	health = maxi(health - reflected_damage, 0)
	health_changed.emit(health)
	_debug_combat("reflected damage=%d source=%s hp=%d" % [reflected_damage, source_position, health])
	if health <= 0:
		_die()
		return
	var cam = get_tree().get_first_node_in_group("camera")
	if cam and cam.has_method("shake"):
		cam.shake(1.0)
	var knockback_dir := (global_position - source_position).normalized()
	_play_hurt(knockback_dir * knockback_force)

func _on_player_critical_hit(_damage: int, _hit_position: Vector2) -> void:
	play_state_audio(&"critical")

func _on_hit_box_missed(_hurt_box: HurtBox) -> void:
	CombatUtils.spawn_miss_text(FLOATING_TEXT_SCENE, get_tree(), global_position, Vector2(0.0, -24.0), 8.0)

func _show_dodged_feedback() -> void:
	var frame := Engine.get_physics_frames()
	if frame <= _last_dodged_feedback_frame + 6:
		return
	_last_dodged_feedback_frame = frame
	CombatUtils.spawn_dodged_text(FLOATING_TEXT_SCENE, get_tree(), global_position, Vector2(0.0, -28.0), 8.0)

func can_parry_hurt_box(hurt_box: HurtBox) -> bool:
	return parry_component != null and parry_component.can_parry_hurt_box(hurt_box)

func try_parry_direct_attack(source: Node2D) -> bool:
	return parry_component != null and parry_component.try_parry_direct_attack(source)

func apply_successful_parry(hurt_box: HurtBox) -> void:
	if parry_component != null:
		parry_component.apply_successful_parry(hurt_box)

func consume_riposte_crit() -> bool:
	return parry_component != null and parry_component.consume_riposte_crit()

func has_active_riposte_window() -> bool:
	return parry_component != null and parry_component.has_active_riposte_window()

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	is_invincible = true
	state_machine.set_process(false)
	state_machine.set_physics_process(false)
	velocity = Vector2.ZERO
	hit_box.monitoring = false
	animated_sprite_2d.play("death_" + anim_direction())
	await animated_sprite_2d.animation_finished
	heal_to_full()
	var respawn_point := SaveManager.get_respawn_point(_initial_spawn_position)
	var respawn_scene_path := SaveManager.get_respawn_scene_path()
	var current_scene_path := SaveManager.get_current_scene_path()
	if respawn_scene_path != "" and respawn_scene_path != current_scene_path:
		global_position = respawn_point
		SceneTransition.transition_to_scene(respawn_scene_path)
		return
	global_position = respawn_point
	SaveManager.save_game()
	get_tree().reload_current_scene()

func heal_to_full() -> void:
	health = base_health
	stamina = max_stamina
	health_changed.emit(health)
	stamina_changed.emit(stamina)

func _play_hurt(knockback: Vector2 = Vector2.ZERO) -> void:
	if is_hurt or is_dead:
		_debug_combat("ignored hurt hurt=%s dead=%s pos=%s knockback=%s" % [is_hurt, is_dead, global_position, knockback])
		return
	if state_machine.current_state != null:
		state_machine.current_state.exit()
	is_hurt = true
	is_invincible = true
	play_state_audio(&"hurt")
	velocity = knockback
	state_machine.set_process(false)
	state_machine.set_physics_process(false)
	state_machine.set_process_unhandled_input(false)
	hit_box.monitoring = false
	animated_sprite_2d.play("hurt_" + anim_direction())
	_debug_combat("hurt start pos=%s knockback=%s health=%d invincible=%s" % [global_position, knockback, health, is_invincible])
	# Flash red like the orc does
	animated_sprite_2d.modulate = Color(1.5, 0.3, 0.3)
	get_tree().create_timer(hurt_duration).timeout.connect(_on_hurt_finished, CONNECT_ONE_SHOT)

func apply_knockup_stun(knockup_force: float, stun_duration: float) -> void:
	if is_dodge_rolling:
		_debug_combat("stun ignored dodge_roll pos=%s force=%.1f duration=%.2f" % [global_position, knockup_force, stun_duration])
		return
	if is_dead or is_hurt or is_stunned:
		_debug_combat("stun ignored dead=%s hurt=%s stunned=%s pos=%s force=%.1f duration=%.2f" % [is_dead, is_hurt, is_stunned, global_position, knockup_force, stun_duration])
		return
	_debug_combat("stun apply pos=%s force=%.1f duration=%.2f" % [global_position, knockup_force, stun_duration])
	pending_stun_knockup_force = knockup_force
	pending_stun_duration = stun_duration
	state_machine.change_state($StateMachine/StateStun)

func apply_slow(ratio: float, duration: float) -> void:
	if is_dead:
		return
	var clamped_ratio := clampf(ratio, 0.1, 1.0)
	if clamped_ratio < _slow_ratio or _slow_timer <= 0.0:
		_slow_ratio = clamped_ratio
	_slow_timer = maxf(_slow_timer, duration)
	_refresh_status_modulate()
	_debug_combat("slow applied ratio=%.2f duration=%.2f" % [_slow_ratio, duration])

func apply_poison(dot_damage: int, interval: float, ticks: int) -> void:
	if is_dead:
		return
	_poison_damage = maxi(dot_damage, _poison_damage)
	_poison_interval = maxf(interval, 0.1)
	_poison_ticks = maxi(ticks, _poison_ticks)
	_poison_timer = minf(_poison_timer if _poison_timer > 0.0 else _poison_interval, _poison_interval)
	_refresh_status_modulate()
	_set_poison_body_particles(true)
	_debug_combat("poison applied dmg=%d interval=%.2f ticks=%d" % [_poison_damage, _poison_interval, _poison_ticks])

func get_move_speed_with_slow() -> float:
	return get_move_speed() * clampf(_slow_ratio, 0.1, 1.0)

func _process_status_effects(delta: float) -> void:
	if is_dead:
		return
	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_ratio = 1.0
			_refresh_status_modulate()
	if _poison_ticks <= 0:
		_set_poison_body_particles(false)
		return
	_poison_timer -= delta
	if _poison_timer > 0.0:
		return
	_poison_ticks -= 1
	_poison_timer = _poison_interval
	health = maxi(health - _poison_damage, 0)
	health_changed.emit(health)
	_spawn_status_floating_text(_poison_damage)
	_debug_combat("poison tick dmg=%d hp=%d ticks_left=%d" % [_poison_damage, health, _poison_ticks])
	if health <= 0:
		_die()
	elif _poison_ticks <= 0:
		_refresh_status_modulate()
		_set_poison_body_particles(false)

func _spawn_status_floating_text(amount: int) -> void:
	CombatUtils.spawn_floating_text(FLOATING_TEXT_SCENE, get_tree(), global_position, amount, false, Vector2(0.0, -28.0), 8.0)

func _refresh_status_modulate() -> void:
	if animated_sprite_2d == null or is_invincible or is_hurt or is_stunned or is_dead:
		return
	if _poison_ticks > 0:
		animated_sprite_2d.modulate = Color(0.62, 0.88, 0.18, 1.0)
	elif _slow_timer > 0.0:
		animated_sprite_2d.modulate = Color(0.55, 0.78, 0.35, 1.0)
	else:
		animated_sprite_2d.modulate = Color.WHITE

func _set_poison_body_particles(enabled: bool) -> void:
	if poison_body_particles == null:
		return
	poison_body_particles.visible = enabled
	poison_body_particles.emitting = enabled

func _on_hurt_finished() -> void:
	is_hurt = false
	_debug_combat("hurt finished pos=%s velocity=%s invincible=%s" % [global_position, velocity, is_invincible])
	state_machine.set_process(true)
	state_machine.set_physics_process(true)
	state_machine.set_process_unhandled_input(true)
	state_machine.change_state($StateMachine/StateIdle)
	get_tree().create_timer(invincibility_duration).timeout.connect(_on_invincibility_ended, CONNECT_ONE_SHOT)

func _on_invincibility_ended() -> void:
	if is_dead:
		return
	is_invincible = false
	hit_box.monitoring = true
	_refresh_status_modulate()
	_debug_combat("invincible ended pos=%s health=%d" % [global_position, health])

func _update_invulnerability_flash() -> void:
	if not is_invincible or is_dead or is_hurt or is_stunned:
		return
	var flash_amount := 0.5 + sin(Time.get_ticks_msec() * 0.001 * invulnerability_flash_speed) * 0.5
	animated_sprite_2d.modulate = Color.WHITE.lerp(invulnerability_flash_color, flash_amount)

func _on_leveled_up(_new_level: int, grants: Dictionary) -> void:
	var hp_gain: int = grants.get("health", 0)
	if hp_gain > 0:
		base_health += hp_gain
		health = mini(health + hp_gain, base_health)
		health_changed.emit(health)
		_debug_combat("level %d hp=%d/%d xp_next=%d" % [PlayerStats.level, health, base_health, PlayerStats.xp_needed_this_level()])
	apply_stat_bonuses()

func _on_stats_changed() -> void:
	apply_stat_bonuses()

func _current_max_health_from_stats() -> int:
	return BASE_HEALTH + (PlayerStats.level - 1) * PlayerStats.HEALTH_PER_LEVEL + PlayerStats.get_hp_bonus()

# ── Apply live stat bonuses from PlayerStats ──────────────────
func apply_stat_bonuses() -> void:
	# VIT — update max HP (base_health already includes level-up grants)
	var new_max := _current_max_health_from_stats()
	var diff    := new_max - base_health
	base_health  = new_max
	health       = mini(health + maxi(diff, 0), base_health)
	health_changed.emit(health)

	# AGI — update stamina max and regen
	max_stamina        = 100.0 + PlayerStats.get_stamina_bonus()
	stamina_regen_rate = 20.0  + PlayerStats.get_stamina_regen_bonus()
	stamina = minf(stamina, max_stamina)
	stamina_changed.emit(stamina)

func _debug_combat(message: String) -> void:
	if debug_combat_prints:
		print("[PlayerCombat] %s" % message)

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)

func _ensure_attack_move_animations() -> void:
	if animated_sprite_2d.sprite_frames == null:
		return
	_add_directional_sheet_animations(
		"walk_attack",
		"res://assets/swordsman_default/Swordsman_lvl1/With_shadow/Swordsman_lvl1_Walk_Attack_with_shadow.png",
		10.0
	)
	_add_directional_sheet_animations(
		"run_attack",
		"res://assets/swordsman_default/Swordsman_lvl1/With_shadow/Swordsman_lvl1_Run_Attack_with_shadow.png",
		12.0
	)

func _ensure_run_animations() -> void:
	if animated_sprite_2d.sprite_frames == null:
		return
	_add_directional_sheet_animations(
		"run",
		"res://assets/swordsman_default/Swordsman_lvl1/With_shadow/Swordsman_lvl1_Run_with_shadow.png",
		12.0
	)

func _add_directional_sheet_animations(prefix: String, path: String, speed: float) -> void:
	var frames := animated_sprite_2d.sprite_frames
	var texture: Texture2D = load(path)
	if texture == null:
		push_warning("[Player] Missing animation sheet: %s" % path)
		return
	var frame_count := floori(float(texture.get_width()) / float(ANIM_FRAME_SIZE.x))
	for direction_name in ANIM_ROWS.keys():
		var anim_name := "%s_%s" % [prefix, direction_name]
		if frames.has_animation(anim_name):
			continue
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, speed)
		frames.set_animation_loop(anim_name, false)
		for i in frame_count:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * ANIM_FRAME_SIZE.x, ANIM_ROWS[direction_name] * ANIM_FRAME_SIZE.y, ANIM_FRAME_SIZE.x, ANIM_FRAME_SIZE.y)
			frames.add_frame(anim_name, atlas)
