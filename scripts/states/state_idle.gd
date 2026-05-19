class_name StateIdle extends State

@onready var state_walk: State = $"../StateWalk"
@onready var state_run: State = $"../StateRun"
@onready var state_attack: State = $"../StateAttack"
@onready var state_dodge_roll = $"../StateDodgeRoll"
@onready var state_parry = $"../StateParry"

func enter() -> void:
	player.update_animation("idle")

func process(delta: float) -> State:
	if player.direction != Vector2.ZERO:
		return state_run if player.is_trying_to_run() else state_walk
	player.decelerate_to_stop(delta)
	player.update_animation("idle")
	return null

func handle_input(_event: InputEvent) -> State:
	if state_parry.is_parry_pressed(_event) and state_parry.can_parry():
		return state_parry
	if state_dodge_roll.is_roll_pressed(_event) and state_dodge_roll.can_roll():
		return state_dodge_roll
	if _event.is_action_pressed("attack"):
		return state_attack
	return null
