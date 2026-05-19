class_name HurtBox extends Area2D

signal critical_hit(damage: int, hit_position: Vector2)

@export var damage: int = 1
@export var knockback_force: float = 200.0
@export var crit_chance: float = 0.15  # 15% base crit chance
@export var crit_damage_multiplier: float = 2.0
@export var force_next_crit: bool = false

var _areas_hit_this_activation: Array[Area2D] = []
var _was_monitoring: bool = false

func _ready() -> void:
	area_entered.connect(area_entered_handler)
	_was_monitoring = monitoring

func _physics_process(_delta: float) -> void:
	if monitoring and not _was_monitoring:
		call_deferred("_hit_current_overlaps")
	elif not monitoring and _was_monitoring:
		_areas_hit_this_activation.clear()
	_was_monitoring = monitoring

func area_entered_handler(area: Area2D) -> void:
	if area is HitBox:
		if _areas_hit_this_activation.has(area):
			return
		_areas_hit_this_activation.append(area)
		var is_crit := force_next_crit or randf() < crit_chance
		force_next_crit = false
		var final_damage := maxi(1, roundi(float(damage) * crit_damage_multiplier)) if is_crit else damage
		area.take_damage(self, is_crit, final_damage)
		if is_crit:
			critical_hit.emit(final_damage, global_position)

func _hit_current_overlaps() -> void:
	if not monitoring:
		return
	for area in get_overlapping_areas():
		area_entered_handler(area)
