class_name HitBox extends Area2D

signal damaged(hurt_box: HurtBox, is_crit: bool, final_damage: int)
signal missed(hurt_box: HurtBox)

@export var hit_pause_min_damage: int = 10
@export var hit_pause_min_knockback: float = 300.0
@export_range(1, 3, 1) var normal_hit_pause_frames: int = 2
@export_range(1, 3, 1) var crit_hit_pause_frames: int = 3

func take_damage(hurt_box: HurtBox, is_crit: bool = false, final_damage: int = -1) -> void:
	var attacker := _resolve_actor_root(hurt_box)
	var defender := _resolve_actor_root(self)
	if defender != null and defender.is_in_group("player") and defender.has_method("can_parry_hurt_box"):
		if defender.can_parry_hurt_box(hurt_box):
			if defender.has_method("apply_successful_parry"):
				defender.apply_successful_parry(hurt_box)
			return
	if not _roll_hit_success(hurt_box):
		missed.emit(hurt_box)
		return
	var dmg := final_damage if final_damage >= 0 else hurt_box.damage
	damaged.emit(hurt_box, is_crit, dmg)
	if _should_trigger_hit_pause(attacker, defender, hurt_box, is_crit, dmg):
		CombatUtils.hit_pause(get_tree(), crit_hit_pause_frames if is_crit else normal_hit_pause_frames)

func _should_hit_pause(hurt_box: HurtBox, is_crit: bool, damage: int) -> bool:
	return is_crit or hurt_box.knockback_force >= hit_pause_min_knockback or damage >= hit_pause_min_damage

func _should_trigger_hit_pause(attacker: Node, defender: Node, hurt_box: HurtBox, is_crit: bool, damage: int) -> bool:
	if not _should_hit_pause(hurt_box, is_crit, damage):
		return false
	if attacker != null and attacker.is_in_group("player"):
		return true
	if defender != null and defender.is_in_group("player"):
		return true
	return false

func _roll_hit_success(hurt_box: HurtBox) -> bool:
	var attacker := _resolve_actor_root(hurt_box)
	var defender := _resolve_actor_root(self)
	var hit_chance := 0.93

	if attacker != null and attacker.is_in_group("player"):
		hit_chance += PlayerStats.get_accuracy_bonus()
	if defender != null and defender.is_in_group("player"):
		hit_chance -= PlayerStats.get_evasion_bonus()

	hit_chance = clampf(hit_chance, 0.10, 0.995)
	return randf() <= hit_chance

func _resolve_actor_root(node: Node) -> Node:
	var current := node
	while current != null:
		if current.is_in_group("player") or current.is_in_group("enemies"):
			return current
		current = current.get_parent()
	return null
