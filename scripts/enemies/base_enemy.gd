## base_enemy.gd
## Shared base for all standard enemies (Orc, Slime, etc.).
## Handles: HP bar, hurt/flash/die flow, floating text, camera shake,
##          facing logic, animation resolution, and debug printing.
class_name BaseEnemy extends CharacterBody2D

const ENEMY_HP_BAR_SCRIPT := preload("res://scripts/components/enemy_hp_bar.gd")
const ITEM_DROP_SCENE := preload("res://scenes/item_drop.tscn")

signal damaged
signal facing_changed(direction: Vector2)

# ── Overridable config (set in subclass or Inspector) ────────
@export var max_health: int = 50
@export var quest_enemy_id: String = ""
@export var xp_reward: int = 0
@export var knockback_decay: float = 10.0
@export var flash_duration: float = 0.12
@export var floating_text_scene: PackedScene
@export var debug_prints: bool = false
@export var gold_drop_chance: float = 0.9
@export var gold_min: int = 2
@export var gold_max: int = 8
@export var player_separation_distance: float = 18.0
@export var enemy_separation_enabled: bool = true
@export var enemy_separation_radius: float = 28.0
@export var enemy_separation_strength: float = 72.0
@export var enemy_separation_position_push: float = 0.45

# ── HP bar offsets (override in subclass _ready before calling super) ─
@export var hp_bar_offset: Vector2 = Vector2(0.0, -42.0)
@export var hp_bar_scale: Vector2 = Vector2(0.8, 0.8)

# ── State ────────────────────────────────────────────────────
var health: int
var is_dead: bool = false
var is_hurt: bool = false
var hp_bar
var _last_suffix: String = "_down"
var _last_direction: Vector2 = Vector2.DOWN
var _last_debug_status_frame: int = -1000

# ── References (subclass sets these in _ready) ───────────────
@onready var anim_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
@onready var hit_box: HitBox = get_node_or_null("HitBox") as HitBox
@onready var state_machine: EnemyStateMachine = get_node_or_null("EnemyStateMachine") as EnemyStateMachine

func get_facing_direction() -> Vector2:
	return _last_direction

func _base_ready() -> void:
	health = max_health
	_setup_hp_bar()
	if hit_box != null:
		hit_box.damaged.connect(_on_hit_box_damaged)
		hit_box.missed.connect(_on_hit_box_missed)

# ── Animation helpers ─────────────────────────────────────────

func _resolve_anim(prefix: String, suffix: String) -> String:
	var anim_name := prefix + suffix
	if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(anim_name):
		return anim_name
	return prefix + "_down"

func play_anim(prefix: String) -> void:
	if is_dead or is_hurt:
		return
	_update_facing()
	if velocity.length() > 0.0:
		anim_sprite.flip_h = velocity.x < 0.0
	var anim_name := _resolve_anim(prefix, _last_suffix)
	if anim_sprite.animation != anim_name or not anim_sprite.is_playing():
		anim_sprite.play(anim_name)

func face_toward_point(point: Vector2) -> void:
	var to_point := point - global_position
	if to_point.length_squared() <= 0.01:
		return
	var dir := to_point.normalized()
	var new_direction: Vector2
	var new_suffix: String
	if abs(dir.y) >= abs(dir.x):
		if dir.y < 0.0:
			new_direction = Vector2.UP
			new_suffix = "_up"
		else:
			new_direction = Vector2.DOWN
			new_suffix = "_down"
	else:
		new_suffix = "_side"
		new_direction = Vector2.LEFT if dir.x < 0.0 else Vector2.RIGHT
	_last_suffix = new_suffix
	if new_direction != _last_direction:
		_last_direction = new_direction
		facing_changed.emit(_last_direction)
	anim_sprite.flip_h = new_direction == Vector2.LEFT

func play_anim_facing_point(prefix: String, point: Vector2) -> void:
	if is_dead or is_hurt:
		return
	face_toward_point(point)
	var anim_name := _resolve_anim(prefix, _last_suffix)
	if anim_sprite.animation != anim_name or not anim_sprite.is_playing():
		anim_sprite.play(anim_name)

func _update_facing() -> void:
	if velocity == Vector2.ZERO:
		return
	var dir := velocity.normalized()
	var new_direction: Vector2
	var new_suffix: String
	if abs(dir.y) > abs(dir.x) + 0.1:
		new_direction = Vector2.UP if dir.y < 0.0 else Vector2.DOWN
		new_suffix = "_up" if dir.y < 0.0 else "_down"
	else:
		new_direction = Vector2.LEFT if dir.x < 0.0 else Vector2.RIGHT
		new_suffix = "_side"
	_last_suffix = new_suffix
	if new_direction != _last_direction:
		_last_direction = new_direction
		facing_changed.emit(_last_direction)

# ── Damage / combat ───────────────────────────────────────────

func _on_hit_box_damaged(hurt_box: HurtBox, is_crit: bool, final_damage: int) -> void:
	if is_dead or is_hurt:
		_debug_print("ignored damage=%d dead=%s hurt=%s pos=%s" % [final_damage, is_dead, is_hurt, global_position])
		return
	_debug_print("took damage=%d crit=%s hp_before=%d pos=%s hurt_box=%s hurt_box_pos=%s" % [final_damage, is_crit, health, global_position, hurt_box.name, hurt_box.global_position])
	health = maxi(health - final_damage, 0)
	_update_hp_bar()
	damaged.emit()
	_spawn_floating_text(final_damage, is_crit)
	var player := get_tree().get_first_node_in_group("player")
	var knockback_source: Vector2 = player.global_position if player else hurt_box.global_position
	var knockback_dir := (global_position - knockback_source).normalized()
	if is_crit:
		_shake_camera(2.0)
	if health <= 0:
		_die()
	else:
		_play_hurt(knockback_dir * hurt_box.knockback_force)

func _play_hurt(knockback: Vector2 = Vector2.ZERO) -> void:
	is_hurt = true
	state_machine.set_process(false)
	state_machine.set_physics_process(false)
	velocity = knockback
	anim_sprite.play(_resolve_anim("hurt", _last_suffix))
	_debug_print("hurt start pos=%s knockback=%s health=%d" % [global_position, knockback, health])
	_flash_hit()
	anim_sprite.animation_finished.connect(_on_hurt_finished, CONNECT_ONE_SHOT)

func apply_parry_stagger(from_position: Vector2, force: float = 180.0) -> void:
	if is_dead or is_hurt:
		return
	var knockback := (global_position - from_position).normalized() * force
	if knockback == Vector2.ZERO:
		knockback = _last_direction * force
	_play_hurt(knockback)

func _flash_hit() -> void:
	anim_sprite.modulate = Color(1.5, 0.3, 0.3)
	get_tree().create_timer(flash_duration).timeout.connect(
		func() -> void:
			if is_instance_valid(self) and not is_dead:
				anim_sprite.modulate = Color.WHITE,
		CONNECT_ONE_SHOT
	)

func _on_hurt_finished() -> void:
	is_hurt = false
	anim_sprite.modulate = Color.WHITE
	state_machine.set_process(true)
	state_machine.set_physics_process(true)
	# Find the chase state by type rather than a hardcoded path so this works
	# for any enemy regardless of scene structure.
	var chase_state: EnemyState = null
	for child in state_machine.get_children():
		if child is EnemyStateChase:
			chase_state = child
			break
	if chase_state != null:
		state_machine.change_state(chase_state)
	else:
		# Fallback: re-enter whatever state is current (already resumed above).
		state_machine.current_state.enter()
	_debug_print("hurt finished pos=%s velocity=%s" % [global_position, velocity])

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	if hp_bar != null:
		hp_bar.force_hide()
	state_machine.set_process(false)
	state_machine.set_physics_process(false)
	set_physics_process(false)
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	$CollisionShape2D.set_deferred("disabled", true)
	hit_box.set_deferred("monitoring", false)
	hit_box.set_deferred("monitorable", false)
	if anim_sprite.animation_finished.is_connected(_on_hurt_finished):
		anim_sprite.animation_finished.disconnect(_on_hurt_finished)
	anim_sprite.play(_resolve_anim("death", _last_suffix))
	_debug_print("death pos=%s xp=%d" % [global_position, xp_reward])
	SaveManager.mark_enemy_defeated(self)
	_spawn_gold_drop()
	_on_die_extra()
	PlayerStats.add_xp(xp_reward)
	_report_quest_kill()
	SaveManager.save_game()
	anim_sprite.animation_finished.connect(queue_free, CONNECT_ONE_SHOT)

## Override in subclass to add drop spawning, etc.
func _on_die_extra() -> void:
	pass

func _spawn_gold_drop() -> void:
	if gold_drop_chance <= 0.0 or randf() > gold_drop_chance:
		return
	var amount := randi_range(maxi(gold_min, 0), maxi(gold_max, gold_min))
	if amount <= 0:
		return
	var drop_node = ITEM_DROP_SCENE.instantiate()
	var world := SceneTransition.get_active_world()
	if world == null:
		return
	world.call_deferred("add_child", drop_node)
	drop_node.set_drop_global_position(global_position + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)))
	drop_node.item_id = "gold"
	drop_node.quantity = amount
	drop_node.persist_in_current_room()

func _report_quest_kill() -> void:
	var enemy_id := quest_enemy_id
	if enemy_id == "":
		enemy_id = name.to_snake_case()
	QuestManager.report_kill(enemy_id)

# ── HP bar ───────────────────────────────────────────────────

func _setup_hp_bar() -> void:
	hp_bar = ENEMY_HP_BAR_SCRIPT.new()
	var hp_bar_anchor := get_node_or_null("HpBarAnchor") as Node2D
	if hp_bar_anchor != null:
		hp_bar.bar_offset = hp_bar_anchor.position
		hp_bar.bar_scale = hp_bar_anchor.scale
	else:
		hp_bar.bar_offset = hp_bar_offset
		hp_bar.bar_scale = hp_bar_scale
	add_child(hp_bar)
	hp_bar.set_health(health, max_health)

func _update_hp_bar() -> void:
	if hp_bar != null:
		hp_bar.set_health(health, max_health)

# ── Utilities ────────────────────────────────────────────────

func _spawn_floating_text(amount: int, is_crit: bool) -> void:
	if floating_text_scene == null:
		return
	var ft := floating_text_scene.instantiate()
	SceneTransition.add_to_active_world(ft)
	ft.global_position = global_position + Vector2(randf_range(-10.0, 10.0), -20.0)
	ft.setup(amount, is_crit)

func _on_hit_box_missed(_hurt_box: HurtBox) -> void:
	if floating_text_scene == null:
		return
	CombatUtils.spawn_miss_text(floating_text_scene, get_tree(), global_position, Vector2(0.0, -20.0), 10.0)

func _shake_camera(amount: float) -> void:
	var cam := get_tree().get_first_node_in_group("camera")
	if cam and cam.has_method("shake"):
		cam.shake(amount)

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[%s:%s] %s" % [get_class(), name, message])

func _debug_status_base() -> void:
	if not debug_prints or anim_sprite == null:
		return
	if Engine.get_physics_frames() < _last_debug_status_frame + 45:
		return
	_last_debug_status_frame = Engine.get_physics_frames()
	var state_name := "none"
	if state_machine != null and state_machine.current_state != null:
		state_name = state_machine.current_state.name
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var player_pos: Vector2 = player.global_position if player != null else Vector2.ZERO
	var distance: float = global_position.distance_to(player_pos) if player != null else -1.0
	_debug_print("pos=%s velocity=%s hp=%d/%d state=%s anim=%s direction=%s suffix=%s player_pos=%s distance=%.1f hurt=%s" % [global_position, velocity, health, max_health, state_name, anim_sprite.animation, _last_direction, _last_suffix, player_pos, distance, is_hurt])

func _resolve_player_body_overlap() -> void:
	if is_dead:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var minimum_distance := maxf(player_separation_distance, 1.0)
	var to_enemy := global_position - player.global_position
	var distance := to_enemy.length()
	if distance >= minimum_distance:
		return
	var push_direction := to_enemy.normalized() if distance > 0.001 else Vector2.DOWN
	var overlap := (minimum_distance - distance) + 0.75
	global_position += push_direction * overlap
	var inward_speed := velocity.dot(-push_direction)
	if inward_speed > 0.0:
		velocity += push_direction * inward_speed

func _apply_enemy_separation(delta: float) -> void:
	if not enemy_separation_enabled or is_dead:
		return
	var radius := maxf(enemy_separation_radius, 1.0)
	var radius_squared := radius * radius
	var separation := Vector2.ZERO
	var position_push := Vector2.ZERO
	var neighbors := 0
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not other is Node2D:
			continue
		if "is_dead" in other and other.is_dead:
			continue
		var other_node := other as Node2D
		var away := global_position - other_node.global_position
		var distance_squared := away.length_squared()
		if distance_squared <= 0.001 or distance_squared >= radius_squared:
			continue
		var distance := sqrt(distance_squared)
		var direction := away / distance
		var weight := (radius - distance) / radius
		weight *= _enemy_separation_weight_against(other)
		separation += direction * weight
		position_push += direction * weight * enemy_separation_position_push
		neighbors += 1
	if neighbors <= 0:
		return
	separation /= float(neighbors)
	position_push /= float(neighbors)
	velocity += separation.limit_length(1.0) * enemy_separation_strength
	if position_push.length_squared() > 0.0001:
		global_position += position_push * maxf(delta * 60.0, 1.0)

func _enemy_separation_weight_against(other: Node) -> float:
	var self_is_boss := is_in_group("boss")
	var other_is_boss := other.is_in_group("boss")
	if self_is_boss and not other_is_boss:
		return 0.35
	if not self_is_boss and other_is_boss:
		return 1.8
	if self_is_boss and other_is_boss:
		return 1.2
	return 1.0
