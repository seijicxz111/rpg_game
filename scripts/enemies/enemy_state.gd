## enemy_state.gd
## Enemy state base. Holds typed refs to the owning enemy and its state machine,
## wired up by EnemyStateMachine.initialize().
class_name EnemyState extends BaseState

var enemy: CharacterBody2D
var state_machine: EnemyStateMachine

func process(_delta: float) -> EnemyState:
	return null

func physics(_delta: float) -> EnemyState:
	return null

func handle_input(_event: InputEvent) -> EnemyState:
	return null
