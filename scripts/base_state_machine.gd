## base_state_machine.gd
## Shared base for StateMachine (player) and EnemyStateMachine.
## Handles the core process/physics/input loop and state transitions.
## Subclasses only need to implement initialize() to seed the first state
## and wire up any actor-specific references.
class_name BaseStateMachine extends Node

var current_state: Node   ## State or EnemyState — typed as Node to stay generic
var previous_state: Node

func _process(delta: float) -> void:
	if current_state == null:
		return
	change_state(current_state.process(delta))

func _physics_process(delta: float) -> void:
	if current_state == null:
		return
	change_state(current_state.physics(delta))

func _unhandled_input(event: InputEvent) -> void:
	if current_state == null:
		return
	change_state(current_state.handle_input(event))

## Call from a subclass initialize() after setting current_state.
func _enter_initial_state() -> void:
	current_state.enter()

## Transition to new_state. Passing null is a no-op (stay in current state).
func change_state(new_state: Node) -> void:
	if new_state == null:
		return
	current_state.exit()
	previous_state = current_state
	current_state = new_state
	current_state.enter()
