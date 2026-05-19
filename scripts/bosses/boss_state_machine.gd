class_name BossStateMachine extends EnemyStateMachine

const BOSS_METHOD_STATE_SCRIPT := preload("res://scripts/bosses/boss_method_state.gd")

var _states_by_id: Dictionary = {}
var _pending_duration: float = 0.0

func _process(_delta: float) -> void:
	pass

func _physics_process(_delta: float) -> void:
	pass

func _unhandled_input(_event: InputEvent) -> void:
	pass

func initialize_boss(owner_enemy: CharacterBody2D, state_labels: Array, starting_state: int, duration: float = 0.0) -> void:
	enemy = owner_enemy
	_states_by_id.clear()
	for child in get_children():
		child.queue_free()
	for i in state_labels.size():
		var state: Node = BOSS_METHOD_STATE_SCRIPT.new()
		state.name = str(state_labels[i])
		state.state_id = i
		state.state_label = str(state_labels[i])
		state.enemy = owner_enemy
		state.state_machine = self
		add_child(state)
		_states_by_id[i] = state
	_pending_duration = duration
	current_state = _states_by_id.get(starting_state)
	_enter_initial_state()

func change_to(state_id: int, duration: float = 0.0) -> void:
	if not _states_by_id.has(state_id):
		push_warning("[BossStateMachine] Missing boss state id %d" % state_id)
		return
	_pending_duration = duration
	change_state(_states_by_id[state_id])

func consume_pending_duration() -> float:
	var duration := _pending_duration
	_pending_duration = 0.0
	return duration

func tick_physics(delta: float) -> void:
	if current_state == null:
		return
	change_state(current_state.physics(delta))
