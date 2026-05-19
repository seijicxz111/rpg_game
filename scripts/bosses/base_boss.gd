class_name BaseBoss extends BaseEnemy

const BOSS_STATE_MACHINE_SCRIPT := preload("res://scripts/bosses/boss_state_machine.gd")

signal health_changed(current: int, maximum: int)
signal defeated

@export var boss_display_name: String = "Boss"
@export var boss_floating_text_offset: Vector2 = Vector2(0.0, -44.0)
@export var boss_floating_text_spread: float = 14.0
@export var boss_flash_color: Color = Color(1.7, 0.35, 0.35)
@export var boss_flash_duration: float = 0.1

var hp_label: Label
var boss_state_machine: Node

func _boss_ready(default_max_health: int, default_xp_reward: int, display_name: String, text_offset: Vector2) -> void:
	add_to_group("boss")
	add_to_group("enemies")
	if max_health == 50:
		max_health = default_max_health
	if xp_reward == 0:
		xp_reward = default_xp_reward
	if boss_display_name == "Boss":
		boss_display_name = display_name
	if boss_floating_text_offset == Vector2(0.0, -44.0):
		boss_floating_text_offset = text_offset
	health = max_health
	hp_bar = get_node_or_null("BossHpBar")
	hp_label = get_node_or_null("BossHpBar/Label") as Label
	if hit_box != null:
		if not hit_box.damaged.is_connected(_on_hit_box_damaged):
			hit_box.damaged.connect(_on_hit_box_damaged)
		if not hit_box.missed.is_connected(_on_hit_box_missed):
			hit_box.missed.connect(_on_hit_box_missed)
	_setup_boss_hp_bar()

func _setup_boss_state_machine(state_labels: Array, starting_state: int, duration: float = 0.0) -> void:
	boss_state_machine = get_node_or_null("BossStateMachine")
	if boss_state_machine == null:
		boss_state_machine = BOSS_STATE_MACHINE_SCRIPT.new()
		boss_state_machine.name = "BossStateMachine"
		add_child(boss_state_machine)
	if boss_state_machine.has_method("initialize_boss"):
		boss_state_machine.initialize_boss(self, state_labels, starting_state, duration)

func _change_boss_state(state_id: int, duration: float = 0.0) -> void:
	if boss_state_machine != null and boss_state_machine.has_method("change_to"):
		boss_state_machine.change_to(state_id, duration)
	elif has_method("_enter_boss_state"):
		call("_enter_boss_state", state_id, duration)

func _tick_boss_state_machine(delta: float) -> void:
	if boss_state_machine != null and boss_state_machine.has_method("tick_physics"):
		boss_state_machine.tick_physics(delta)

func _setup_boss_hp_bar() -> void:
	if hp_bar == null:
		return
	hp_bar.min_value = 0
	hp_bar.max_value = max_health
	hp_bar.value = health
	_update_hp_label()
	health_changed.emit(health, max_health)

func _update_boss_health_bar() -> void:
	if hp_bar != null:
		hp_bar.value = health
	_update_hp_label()
	health_changed.emit(health, max_health)

func _update_hp_label() -> void:
	if hp_label != null:
		hp_label.text = "%s  %d / %d" % [boss_display_name, health, max_health]

func _spawn_floating_text(amount: int, is_crit: bool) -> void:
	CombatUtils.spawn_floating_text(floating_text_scene, get_tree(), global_position, amount, is_crit, boss_floating_text_offset, boss_floating_text_spread)

func _on_hit_box_missed(_hurt_box: HurtBox) -> void:
	CombatUtils.spawn_miss_text(floating_text_scene, get_tree(), global_position, boss_floating_text_offset, boss_floating_text_spread)

func _flash_hit() -> void:
	var target := _boss_flash_target()
	if target == null:
		return
	target.modulate = boss_flash_color
	get_tree().create_timer(boss_flash_duration).timeout.connect(
		func() -> void:
			if is_instance_valid(self) and not is_dead and is_instance_valid(target):
				target.modulate = Color.WHITE,
		CONNECT_ONE_SHOT
	)

func _boss_flash_target() -> CanvasItem:
	if anim_sprite != null:
		return anim_sprite
	return get_node_or_null("Visual") as CanvasItem

func _shake_camera(amount: float) -> void:
	CombatUtils.shake_camera(get_tree(), amount)

func apply_parry_stagger(_from_position: Vector2, _force: float = 180.0) -> void:
	if is_dead:
		return
	_flash_hit()
	_shake_camera(0.7)

func _begin_boss_death() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	var body_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_shape != null:
		body_shape.set_deferred("disabled", true)
	var blocker_shape := get_node_or_null("BodyBlocker/CollisionShape2D") as CollisionShape2D
	if blocker_shape != null:
		blocker_shape.set_deferred("disabled", true)
	if hit_box != null:
		hit_box.set_deferred("monitoring", false)
		hit_box.set_deferred("monitorable", false)
	if hp_bar != null:
		hp_bar.visible = false

func _finish_boss_defeat() -> void:
	SaveManager.mark_enemy_defeated(self)
	PlayerStats.add_xp(xp_reward)
	defeated.emit()
	SaveManager.save_game()
	_debug_print("death pos=%s xp=%d" % [global_position, xp_reward])
