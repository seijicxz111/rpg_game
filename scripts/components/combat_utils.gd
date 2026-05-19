## combat_utils.gd — Autoload as "CombatUtils" (optional) or call statically.
## Shared helpers to avoid copy-pasting in boss/enemy scripts.
class_name CombatUtils

static var _hit_pause_active: bool = false

static func shake_camera(tree: SceneTree, amount: float) -> void:
	var cam := tree.get_first_node_in_group("camera")
	if cam and cam.has_method("shake"):
		cam.shake(amount)

static func hit_pause(tree: SceneTree, frames: int = 2, time_scale: float = 0.04) -> void:
	if tree == null or _hit_pause_active:
		return
	_hit_pause_active = true
	var previous_scale := Engine.time_scale
	Engine.time_scale = clampf(time_scale, 0.01, 1.0)
	var duration := float(clampi(frames, 1, 3)) / 60.0
	await tree.create_timer(duration, true, false, true).timeout
	Engine.time_scale = previous_scale
	_hit_pause_active = false

static func spawn_floating_text(
	scene: PackedScene,
	_tree: SceneTree,
	origin: Vector2,
	amount: int,
	is_crit: bool,
	offset: Vector2 = Vector2(0.0, -44.0),
	spread: float = 14.0,
	custom_text: String = ""
) -> void:
	if scene == null:
		return
	var text = scene.instantiate()
	SceneTransition.add_to_active_world(text)
	text.global_position = origin + Vector2(randf_range(-spread, spread), offset.y)
	text.setup(amount, is_crit, custom_text)

static func spawn_miss_text(
	scene: PackedScene,
	_tree: SceneTree,
	origin: Vector2,
	offset: Vector2 = Vector2(0.0, -44.0),
	spread: float = 14.0
) -> void:
	spawn_floating_text(scene, _tree, origin, 0, false, offset, spread, "MISS")

static func spawn_dodged_text(
	scene: PackedScene,
	_tree: SceneTree,
	origin: Vector2,
	offset: Vector2 = Vector2(0.0, -44.0),
	spread: float = 14.0
) -> void:
	spawn_floating_text(scene, _tree, origin, 0, false, offset, spread, "DODGED")

static func spawn_parry_text(
	scene: PackedScene,
	_tree: SceneTree,
	origin: Vector2,
	offset: Vector2 = Vector2(0.0, -44.0),
	spread: float = 10.0
) -> void:
	spawn_floating_text(scene, _tree, origin, 0, false, offset, spread, "PARRY")
