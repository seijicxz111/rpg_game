## enemy_state_machine.gd
## Enemy state machine. Extends BaseStateMachine for the shared loop.
## On initialize(), wires up enemy + state_machine refs on every child EnemyState.
class_name EnemyStateMachine extends BaseStateMachine

## Kept as a typed convenience accessor (owner is always a CharacterBody2D).
var enemy: CharacterBody2D

func initialize(starting_state: EnemyState) -> void:
	enemy = owner as CharacterBody2D
	for child in get_children():
		if child is EnemyState:
			child.enemy = enemy
			child.state_machine = self
	current_state = starting_state
	_enter_initial_state()
