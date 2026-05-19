## base_state.gd
## Shared interface for all state nodes (player and enemy).
## Subclasses (State, EnemyState) add their actor-specific references on top.
class_name BaseState extends Node

func enter() -> void:
	pass

func exit() -> void:
	pass

## Return the next state to transition to, or null to stay in this state.
func process(_delta: float) -> Node:
	return null

func physics(_delta: float) -> Node:
	return null

func handle_input(_event: InputEvent) -> Node:
	return null
