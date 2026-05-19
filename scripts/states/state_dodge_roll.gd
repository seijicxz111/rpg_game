class_name StateDodgeRoll extends State

const ROLL_ACTIONS: Array[StringName] = [&"dodge_roll", &"roll", &"dodge"]
const ROWS: Dictionary = {
	"down": 0,
	"side": 1,
	"up": 2,
}

@export var roll_speed: float = 220.0
@export var roll_animation_speed: float = 10.0
@export var fallback_extra_time: float = 0.12
@export var stamina_cost: float = 25.0
@export var cooldown: float = 0.65
@export var afterimage_interval: float = 0.055
@export var afterimage_lifetime: float = 0.22
@export var afterimage_color: Color = Color(1.0, 1.0, 1.0, 0.58)
@export var afterimage_z_index: int = 1
@export var debug_prints: bool = false

@onready var state_idle: State = $"../StateIdle"
@onready var state_walk: State = $"../StateWalk"
@onready var state_attack: State = $"../StateAttack"

var _roll_direction: Vector2 = Vector2.DOWN
var _timer: float = 0.0
var _afterimage_timer: float = 0.0
var _was_invincible: bool = false
var _was_hit_box_monitoring: bool = true
var _attack_buffered: bool = false
var _cooldown_timer: float = 0.0

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)

func is_roll_pressed(event: InputEvent) -> bool:
	for action in ROLL_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			return true
	return false

func can_roll() -> bool:
	return player != null \
		and not player.is_dead \
		and not player.is_hurt \
		and not player.is_stunned \
		and _cooldown_timer <= 0.0 \
		and player.stamina >= stamina_cost

func enter() -> void:
	if not can_roll():
		return
	_configure_roll_animations()
	_attack_buffered = false
	_afterimage_timer = 0.0
	_was_invincible = player.is_invincible
	_was_hit_box_monitoring = player.hit_box.monitoring
	_lock_roll_direction()
	_spend_stamina()
	player.play_state_audio(&"dodge")
	player.is_dodge_rolling = true
	player.is_invincible = true
	player.hit_box.monitoring = false
	player.velocity = _roll_direction * roll_speed
	player.update_animation("roll")
	_timer = _roll_animation_duration() + fallback_extra_time
	_sync_hflip()
	_spawn_afterimage()
	player.animated_sprite_2d.animation_finished.connect(_on_roll_finished, CONNECT_ONE_SHOT)
	_debug_print("ENTER")

func exit() -> void:
	if player.animated_sprite_2d.animation_finished.is_connected(_on_roll_finished):
		player.animated_sprite_2d.animation_finished.disconnect(_on_roll_finished)
	player.velocity = Vector2.ZERO
	player.is_dodge_rolling = false
	player.is_invincible = _was_invincible
	player.hit_box.monitoring = _was_hit_box_monitoring and not player.is_dead
	player.animated_sprite_2d.modulate = Color.WHITE
	_cooldown_timer = cooldown
	_debug_print("EXIT")

func process(delta: float) -> State:
	_timer -= delta
	_afterimage_timer -= delta
	player.direction = _roll_direction
	_sync_hflip()
	if Input.is_action_just_pressed("attack"):
		_attack_buffered = true
	if _afterimage_timer <= 0.0:
		_spawn_afterimage()
	if _timer <= 0.0:
		return _next_state_after_roll()
	return null

func physics(_delta: float) -> State:
	player.velocity = _roll_direction * roll_speed
	return null

func handle_input(_event: InputEvent) -> State:
	if _event.is_action_pressed("attack"):
		_attack_buffered = true
	return null

func _on_roll_finished() -> void:
	state_machine.change_state(_next_state_after_roll())

func _next_state_after_roll() -> State:
	if _attack_buffered or Input.is_action_pressed("attack"):
		player.direction = player.get_movement_input()
		return state_attack
	var input_direction := player.get_movement_input()
	player.direction = input_direction
	return state_walk if input_direction != Vector2.ZERO else state_idle

func _configure_roll_animations() -> void:
	var frames := player.animated_sprite_2d.sprite_frames
	if frames == null:
		return
	for direction_name in ROWS.keys():
		var anim_name := "roll_%s" % direction_name
		if frames.has_animation(anim_name):
			frames.set_animation_loop(anim_name, false)
			frames.set_animation_speed(anim_name, roll_animation_speed)

func _roll_animation_duration() -> float:
	var frames := player.animated_sprite_2d.sprite_frames
	if frames == null:
		return 0.5
	var anim := player.animated_sprite_2d.animation
	if not frames.has_animation(anim):
		return 0.5
	var speed := frames.get_animation_speed(anim)
	if speed <= 0.0:
		return 0.5
	return float(frames.get_frame_count(anim)) / speed

func _lock_roll_direction() -> void:
	var input_direction := player.get_movement_input()
	_roll_direction = input_direction if input_direction != Vector2.ZERO else player.cardinal_direction
	if abs(_roll_direction.y) > abs(_roll_direction.x):
		player.cardinal_direction = Vector2.DOWN if _roll_direction.y > 0.0 else Vector2.UP
	elif abs(_roll_direction.x) > 0.0:
		player.cardinal_direction = Vector2.RIGHT if _roll_direction.x > 0.0 else Vector2.LEFT
	player.direction_changed.emit(player.cardinal_direction)

func _spend_stamina() -> void:
	player.stamina = maxf(player.stamina - stamina_cost, 0.0)
	player.stamina_timer = player.stamina_regen_delay
	player.stamina_changed.emit(player.stamina)

func _sync_hflip() -> void:
	if player.cardinal_direction == Vector2.LEFT:
		player.animated_sprite_2d.flip_h = true
	elif player.cardinal_direction == Vector2.RIGHT:
		player.animated_sprite_2d.flip_h = false

func _spawn_afterimage() -> void:
	_afterimage_timer = afterimage_interval
	var frame_texture := _current_roll_frame_texture()
	if frame_texture == null:
		return

	var afterimage := Sprite2D.new()
	afterimage.texture = frame_texture
	afterimage.global_position = player.animated_sprite_2d.global_position
	afterimage.global_rotation = player.animated_sprite_2d.global_rotation
	afterimage.global_scale = player.animated_sprite_2d.global_scale
	afterimage.flip_h = player.animated_sprite_2d.flip_h
	afterimage.centered = player.animated_sprite_2d.centered
	afterimage.offset = player.animated_sprite_2d.offset
	afterimage.texture_filter = player.animated_sprite_2d.texture_filter
	afterimage.z_as_relative = false
	afterimage.z_index = afterimage_z_index
	afterimage.modulate = afterimage_color
	player.get_parent().add_child(afterimage)

	var tween := afterimage.create_tween()
	tween.tween_property(afterimage, "modulate:a", 0.0, afterimage_lifetime)
	tween.finished.connect(afterimage.queue_free, CONNECT_ONE_SHOT)

func _current_roll_frame_texture() -> Texture2D:
	var frames := player.animated_sprite_2d.sprite_frames
	if frames == null:
		return null
	var anim := player.animated_sprite_2d.animation
	if not frames.has_animation(anim):
		return null
	var frame_count := frames.get_frame_count(anim)
	if frame_count <= 0:
		return null
	var frame_index := clampi(player.animated_sprite_2d.frame, 0, frame_count - 1)
	return frames.get_frame_texture(anim, frame_index)

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[StateDodgeRoll] %s | pos=%s velocity=%s stamina=%.1f dir=%s" % [message, player.global_position, player.velocity, player.stamina, _roll_direction])
