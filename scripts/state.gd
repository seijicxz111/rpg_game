## state.gd
## Player state base. Holds static refs to the player and its state machine
## so all concrete player states can access them without @export wiring.
class_name State extends BaseState

static var player: Player
static var state_machine: StateMachine

# process / physics / handle_input return State for type clarity.
# BaseState declares them as -> Node; GDScript allows narrowing return types
# in overrides, so concrete states can keep -> State signatures.
func process(_delta: float) -> State:
	return null

func physics(_delta: float) -> State:
	return null

func handle_input(_event: InputEvent) -> State:
	return null
