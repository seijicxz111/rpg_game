class_name StateWalk extends State

@onready var state_idle = $"../StateIdle"
@onready var state_run = $"../StateRun"
@onready var state_attack = $"../StateAttack"
@onready var state_dodge_roll = $"../StateDodgeRoll"
@onready var state_parry = $"../StateParry"

func enter() -> void:
	player.update_animation("walk")
	
func process(delta: float) -> State:
	if player.direction == Vector2.ZERO:
		player.decelerate_to_stop(delta)
		if player.is_nearly_stopped():
			return state_idle
		player.update_animation("walk")
		return null
	else:
		if player.is_trying_to_run():
			return state_run
		player.move_toward_direction(delta)
		player.set_cardinal_direction()      
		player.update_animation("walk")      
		return null
		
func handle_input(_event: InputEvent) -> State:
	if state_parry.is_parry_pressed(_event) and state_parry.can_parry():
		return state_parry
	if state_dodge_roll.is_roll_pressed(_event) and state_dodge_roll.can_roll():
		return state_dodge_roll
	if _event.is_action_pressed("attack"):
		return state_attack
	return null
