class_name StateParry extends State

const PARRY_ACTIONS: Array[StringName] = [&"parry", &"block"]

@onready var state_idle: State = $"../StateIdle"
@onready var state_walk: State = $"../StateWalk"
@onready var state_attack: State = $"../StateAttack"

@export var active_duration: float = 0.22
@export var recovery_duration: float = 0.14
@export var cooldown: float = 0.45
@export var stamina_cost: float = 10.0
@export var parry_flash_color: Color = Color(0.65, 0.9, 1.35, 1.0)
@export var debug_prints: bool = false

var _timer: float = 0.0
var _cooldown_timer: float = 0.0

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)

func is_parry_pressed(event: InputEvent) -> bool:
	for action in PARRY_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			return true
	if event is InputEventMouseButton:
		return event.button_index == MOUSE_BUTTON_RIGHT and event.pressed
	return false

func can_parry() -> bool:
	return player != null \
		and not player.is_dead \
		and not player.is_invincible \
		and not player.is_hurt \
		and not player.is_stunned \
		and not player.is_dodge_rolling \
		and _cooldown_timer <= 0.0 \
		and player.stamina >= stamina_cost

func enter() -> void:
	if not can_parry():
		return
	_timer = active_duration + recovery_duration
	player.is_parrying = true
	player.is_invincible = false
	player.velocity = Vector2.ZERO
	player.stamina = maxf(player.stamina - stamina_cost, 0.0)
	player.stamina_timer = player.stamina_regen_delay
	player.stamina_changed.emit(player.stamina)
	player.update_animation("idle")
	player.animated_sprite_2d.modulate = parry_flash_color
	_debug_print("ENTER")

func exit() -> void:
	player.is_parrying = false
	player.is_invincible = false
	if not player.has_active_riposte_window():
		player.animated_sprite_2d.modulate = Color.WHITE
	_cooldown_timer = cooldown
	_debug_print("EXIT")

func process(delta: float) -> State:
	_timer -= delta
	player.direction = Vector2.ZERO
	player.decelerate_to_stop(delta)
	if _timer <= recovery_duration:
		player.is_parrying = false
		if not player.has_active_riposte_window():
			player.animated_sprite_2d.modulate = Color.WHITE
	if _timer <= 0.0:
		var input_direction := player.get_movement_input()
		player.direction = input_direction
		return state_walk if input_direction != Vector2.ZERO else state_idle
	return null

func physics(delta: float) -> State:
	player.decelerate_to_stop(delta)
	return null

func handle_input(_event: InputEvent) -> State:
	if _event.is_action_pressed("attack") and player.has_active_riposte_window():
		return state_attack
	return null

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[StateParry] %s | pos=%s stamina=%.1f active=%s" % [message, player.global_position, player.stamina, player.is_parrying])
