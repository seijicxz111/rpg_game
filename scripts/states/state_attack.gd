class_name StateAttack extends State

@onready var state_idle = $"../StateIdle"
@onready var state_walk = $"../StateWalk"
@onready var state_run = $"../StateRun"
@onready var state_dodge_roll = $"../StateDodgeRoll"
@onready var hurt_box: HurtBox = $"../../PlayerInteractionsHost/HurtBox"

@export var hit1_damage: int = 1
@export var hit1_knockback: float = 150.0

@export var hit2_damage: int = 1
@export var hit2_knockback: float = 150.0

@export var hit3_damage: int = 3
@export var hit3_knockback: float = 400.0
@export var hit3_stamina_cost: float = 25.0

@export var hit_frame: int = 2
@export var hit_active_frame_count: int = 2
@export var startup_lock_duration: float = 0.06
@export var recovery_duration: float = 0.20
@export var base_attack_animation_speed_scale: float = 0.84
@export var walk_attack_speed: float = 132.0
@export var run_attack_speed: float = 144.0
@export var debug_prints: bool = false

var _combo_step: int = 0
var _is_attacking: bool = false
var _next_buffered: bool = false
var _dodge_buffered: bool = false
var _startup_timer: float = 0.0
var _recovery_timer: float = 0.0
var _enter_frame: int = -1
var _last_attack_pressed: bool = false
var _attack_move_prefix: String = "punch"
var _attack_direction: Vector2 = Vector2.DOWN
var _attack_cardinal_direction: Vector2 = Vector2.DOWN
var _last_third_move_print_frame: int = -1000

func enter() -> void:
	_combo_step = 0
	_next_buffered = false
	_dodge_buffered = false
	_startup_timer = 0.0
	_recovery_timer = 0.0
	_is_attacking = true
	_enter_frame = Engine.get_process_frames()
	_last_attack_pressed = Input.is_action_pressed("attack")
	_debug_print("ENTER attack state, input_dir=%s, stamina=%.1f" % [Input.get_vector("move_left", "move_right", "move_up", "move_down"), player.stamina])
	_start_punch(1)

func process(_delta: float) -> State:
	# Ignore input for 2 frames after enter to avoid catching the triggering keypress
	var attack_pressed := Input.is_action_pressed("attack")
	var attack_just_pressed := attack_pressed and not _last_attack_pressed
	_last_attack_pressed = attack_pressed
	if Engine.get_process_frames() > _enter_frame + 1 and (Input.is_action_just_pressed("attack") or attack_just_pressed) and _combo_step < 3:
		_next_buffered = true
		_debug_print("BUFFER combo input in process, step=%d, moving=%s" % [_combo_step, player.direction != Vector2.ZERO])
	if _is_roll_just_pressed() and state_dodge_roll.can_roll():
		_dodge_buffered = true
		_debug_print("BUFFER dodge in process, step=%d" % _combo_step)

	if _is_attacking:
		if _startup_timer > 0.0:
			_startup_timer = maxf(_startup_timer - _delta, 0.0)
			player.decelerate_to_stop(_delta)
			return null
		_update_attack_movement()
		return null
	if _recovery_timer > 0.0:
		_recovery_timer = maxf(_recovery_timer - _delta, 0.0)
		player.decelerate_to_stop(_delta)
		return null
	if player.direction == Vector2.ZERO:
		return state_idle
	return state_run if player.is_trying_to_run() else state_walk

func handle_input(_event: InputEvent) -> State:
	if Engine.get_process_frames() > _enter_frame + 1 and _event.is_action_pressed("attack") and _combo_step < 3:
		_next_buffered = true
		_debug_print("BUFFER combo input event, step=%d, event=%s" % [_combo_step, _event.as_text()])
	if state_dodge_roll.is_roll_pressed(_event) and state_dodge_roll.can_roll():
		_dodge_buffered = true
		_debug_print("BUFFER dodge input event, step=%d, event=%s" % [_combo_step, _event.as_text()])
	return null

func exit() -> void:
	_is_attacking = false
	_next_buffered = false
	_dodge_buffered = false
	_startup_timer = 0.0
	_recovery_timer = 0.0
	_combo_step = 0
	_last_attack_pressed = false
	hurt_box.monitoring = false
	_debug_print("EXIT attack state")
	_safe_disconnect()

func _start_punch(step: int) -> void:
	_safe_disconnect()
	_combo_step = step
	_is_attacking = true
	var riposte_crit := false
	if step == 1 and player.has_method("consume_riposte_crit"):
		riposte_crit = player.consume_riposte_crit()
	_startup_timer = startup_lock_duration
	_lock_attack_direction()
	_update_attack_movement()
	hurt_box.monitoring = false
	_debug_print("START combo step %d, input_dir=%s, anim_prefix=%s, stamina=%.1f" % [step, player.direction, _select_attack_animation(), player.stamina])

	match step:
		1:
			_apply_attack_stats(hit1_damage, hit1_knockback)
		2:
			_apply_attack_stats(hit2_damage, hit2_knockback)
		3:
			if player.stamina < hit3_stamina_cost:
				_debug_print("ERROR third hit started with low stamina %.1f / %.1f" % [player.stamina, hit3_stamina_cost])
			_debug_print("THIRD HIT spending stamina %.1f, direction=%s" % [hit3_stamina_cost, player.direction])
			_apply_attack_stats(hit3_damage, hit3_knockback)
			player.stamina = maxf(player.stamina - hit3_stamina_cost, 0.0)
			player.stamina_timer = player.stamina_regen_delay
			player.stamina_changed.emit(player.stamina)
	if riposte_crit:
		hurt_box.force_next_crit = true

	_attack_move_prefix = _select_attack_animation()
	player.play_state_audio(&"attack")
	player.animated_sprite_2d.stop()
	player.update_animation(_attack_move_prefix)
	player.animated_sprite_2d.speed_scale *= base_attack_animation_speed_scale * (1.0 + PlayerStats.get_attack_speed_bonus())
	_sync_attack_hflip()

	player.animated_sprite_2d.frame_changed.connect(_on_frame_changed)
	player.animated_sprite_2d.animation_finished.connect(_on_anim_finished, CONNECT_ONE_SHOT)

func _on_frame_changed() -> void:
	if not _is_attack_animation_active():
		hurt_box.monitoring = false
		_debug_print("STOP hurtbox because player animation changed to %s" % player.animated_sprite_2d.animation)
		return
	if _startup_timer > 0.0:
		hurt_box.monitoring = false
		return
	var frame: int = player.animated_sprite_2d.frame
	hurt_box.monitoring = frame >= hit_frame and frame < hit_frame + hit_active_frame_count
	if hurt_box.monitoring:
		_debug_print("HURTBOX active, step=%d, frame=%d, damage=%d, anim=%s" % [_combo_step, frame, hurt_box.damage, player.animated_sprite_2d.animation])

func _on_anim_finished() -> void:
	_debug_print("ANIM finished, step=%d, buffered=%s, anim=%s, stamina=%.1f" % [_combo_step, _next_buffered, player.animated_sprite_2d.animation, player.stamina])
	if player.animated_sprite_2d.frame_changed.is_connected(_on_frame_changed):
		player.animated_sprite_2d.frame_changed.disconnect(_on_frame_changed)
	hurt_box.monitoring = false

	if _dodge_buffered and state_dodge_roll.can_roll():
		_is_attacking = false
		state_machine.change_state(state_dodge_roll)
		return

	if _next_buffered:
		_next_buffered = false
		if _combo_step == 1:
			_debug_print("CHAIN step 1 -> step 2")
			_start_punch(2)
			return
		elif _combo_step == 2 and player.stamina >= hit3_stamina_cost:
			_debug_print("CHAIN step 2 -> step 3")
			_start_punch(3)
			return
		elif _combo_step == 2:
			_debug_print("ERROR step 3 blocked, stamina %.1f / %.1f" % [player.stamina, hit3_stamina_cost])

	_is_attacking = false
	_recovery_timer = _get_recovery_duration()

func _update_attack_movement() -> void:
	var input_direction := player.get_movement_input()
	player.direction = input_direction
	if _attack_cardinal_direction != player.cardinal_direction:
		player.cardinal_direction = _attack_cardinal_direction
		player.direction_changed.emit(player.cardinal_direction)
	_sync_attack_hflip()
	if input_direction == Vector2.ZERO:
		player.velocity = Vector2.ZERO
		return
	var speed := run_attack_speed if _should_use_run_attack() else walk_attack_speed
	player.velocity = _attack_direction * speed
	if _combo_step == 3 and Engine.get_process_frames() >= _last_third_move_print_frame + 15:
		_last_third_move_print_frame = Engine.get_process_frames()
		_debug_print("THIRD HIT movement, speed=%.1f, velocity=%s, anim_prefix=%s" % [speed, player.velocity, _attack_move_prefix])
	var next_prefix := _select_attack_animation()
	if next_prefix != _attack_move_prefix:
		_attack_move_prefix = next_prefix
		player.update_animation(_attack_move_prefix)
		_sync_attack_hflip()
		_debug_print("SWITCH attack anim prefix -> %s, step=%d, direction=%s" % [_attack_move_prefix, _combo_step, player.cardinal_direction])

func _select_attack_animation() -> String:
	if _attack_direction == Vector2.ZERO:
		return "punch"
	return "run_attack" if _should_use_run_attack() else "walk_attack"

func _apply_attack_stats(base_damage: int, base_knockback: float) -> void:
	var damage_multiplier := 1.0 + PlayerStats.get_damage_bonus()
	var knockback_multiplier := 1.0 + PlayerStats.get_knockback_bonus()
	var str_flat_bonus := PlayerStats.get_flat_damage_bonus()
	var level_flat_bonus := PlayerStats.get_level_damage_bonus()
	var weapon_flat_bonus := PlayerStats.get_weapon_damage_bonus()
	var final_damage := maxi(1, roundi(float(base_damage) * damage_multiplier) + str_flat_bonus + level_flat_bonus + weapon_flat_bonus)
	hurt_box.damage = final_damage
	hurt_box.knockback_force = base_knockback * knockback_multiplier
	hurt_box.crit_chance = minf(0.08 + PlayerStats.get_crit_chance_bonus(), 0.50)
	hurt_box.crit_damage_multiplier = 1.5 + PlayerStats.get_crit_damage_bonus()
	_debug_print("APPLY attack stats base=%d level=%d level_flat=%d weapon_flat=%d str=%d str_pct=%.2f str_flat=%d final=%d crit=%.2f crit_mult=%.2f" % [base_damage, PlayerStats.level, level_flat_bonus, weapon_flat_bonus, PlayerStats.str_stat, PlayerStats.get_damage_bonus(), str_flat_bonus, hurt_box.damage, hurt_box.crit_chance, hurt_box.crit_damage_multiplier])

func _lock_attack_direction() -> void:
	var input_direction := player.get_movement_input()
	if input_direction == Vector2.ZERO:
		_attack_direction = player.cardinal_direction
	else:
		_attack_direction = input_direction
	if abs(_attack_direction.y) > abs(_attack_direction.x):
		_attack_cardinal_direction = Vector2.DOWN if _attack_direction.y > 0.0 else Vector2.UP
	elif abs(_attack_direction.x) > 0.0:
		_attack_cardinal_direction = Vector2.RIGHT if _attack_direction.x > 0.0 else Vector2.LEFT
	else:
		_attack_cardinal_direction = player.cardinal_direction
	player.cardinal_direction = _attack_cardinal_direction
	player.direction_changed.emit(player.cardinal_direction)

func _sync_attack_hflip() -> void:
	if player.cardinal_direction == Vector2.LEFT:
		player.animated_sprite_2d.flip_h = true
	elif player.cardinal_direction == Vector2.RIGHT:
		player.animated_sprite_2d.flip_h = false

func _is_attack_animation_active() -> bool:
	var anim := player.animated_sprite_2d.animation as String
	return anim.begins_with("punch_") or anim.begins_with("walk_attack_") or anim.begins_with("run_attack_")

func _should_use_run_attack() -> bool:
	return _combo_step == 3 or (player.is_trying_to_run() and _attack_direction != Vector2.ZERO)

func _get_recovery_duration() -> float:
	return recovery_duration / (1.0 + PlayerStats.get_attack_speed_bonus())

func _is_roll_just_pressed() -> bool:
	for action in StateDodgeRoll.ROLL_ACTIONS:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[StateAttack] %s | player_pos=%s velocity=%s direction=%s cardinal=%s anim=%s stamina=%.1f step=%d attack_dir=%s attack_cardinal=%s" % [message, player.global_position, player.velocity, player.direction, player.cardinal_direction, player.animated_sprite_2d.animation, player.stamina, _combo_step, _attack_direction, _attack_cardinal_direction])

func _safe_disconnect() -> void:
	if player.animated_sprite_2d.frame_changed.is_connected(_on_frame_changed):
		player.animated_sprite_2d.frame_changed.disconnect(_on_frame_changed)
	# animation_finished is connected with CONNECT_ONE_SHOT so it self-removes
	# after firing. Only disconnect manually if it hasn't fired yet (i.e. the
	# state is exiting mid-animation).
	if player.animated_sprite_2d.animation_finished.is_connected(_on_anim_finished):
		player.animated_sprite_2d.animation_finished.disconnect(_on_anim_finished)
