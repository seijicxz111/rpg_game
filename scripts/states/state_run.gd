class_name StateRun extends State

@onready var state_idle: State = $"../StateIdle"
@onready var state_walk: State = $"../StateWalk"
@onready var state_attack: State = $"../StateAttack"
@onready var state_dodge_roll = $"../StateDodgeRoll"
@onready var state_parry = $"../StateParry"

func enter() -> void:
	player.update_animation("run")
	player.start_sprint_audio()

func exit() -> void:
	player.finish_sprint_audio()

func process(delta: float) -> State:
	if player.direction == Vector2.ZERO:
		player.decelerate_to_stop(delta)
		if player.is_nearly_stopped():
			return state_idle
		player.update_animation("run")
		return null
	if not player.is_trying_to_run():
		return state_walk
	if not player.consume_sprint_stamina(delta):
		return state_walk
	player.move_toward_direction(delta, player.get_run_speed())
	player.set_cardinal_direction()
	player.update_animation("run")
	if player.sprint_audio != null and not player.sprint_audio.is_playing():
		player.start_sprint_audio()
	return null

func handle_input(_event: InputEvent) -> State:
	if state_parry.is_parry_pressed(_event) and state_parry.can_parry():
		return state_parry
	if state_dodge_roll.is_roll_pressed(_event) and state_dodge_roll.can_roll():
		return state_dodge_roll
	if _event.is_action_pressed("attack"):
		return state_attack
	return null
