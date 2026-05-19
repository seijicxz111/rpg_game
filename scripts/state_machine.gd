## state_machine.gd
## Player state machine. Extends BaseStateMachine for the shared loop.
## All player states share the static State.player / State.state_machine refs
## set up in Player._ready().
class_name StateMachine extends BaseStateMachine

func initialize(starting_state: State) -> void:
	current_state = starting_state
	_enter_initial_state()
