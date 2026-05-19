class_name BossMethodState extends EnemyState

var state_id: int = -1
var state_label: String = ""

func enter() -> void:
	if enemy != null and enemy.has_method("_enter_boss_state"):
		var duration := 0.0
		if state_machine != null and state_machine.has_method("consume_pending_duration"):
			duration = state_machine.consume_pending_duration()
		enemy._enter_boss_state(state_id, duration)

func physics(delta: float) -> EnemyState:
	if enemy != null and enemy.has_method("_physics_boss_state"):
		enemy._physics_boss_state(state_id, delta)
	return null
