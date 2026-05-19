extends CanvasLayer

signal scene_changed(scene_path: String, player: Player)

const DEFAULT_SCENE_PATH := "res://scenes/world.tscn"
const ITEM_DROP_SCENE := preload("res://scenes/item_drop.tscn")

var _is_transitioning: bool = false

@onready var fade_rect: ColorRect = ColorRect.new()

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	fade_rect.color = Color.BLACK
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.modulate.a = 0.0
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fade_rect)
	call_deferred("restore_saved_scene_if_needed")

func transition_to_scene(scene_path: String, entry_id: String = "") -> void:
	if _is_transitioning or scene_path == "":
		return
	call_deferred("_run_transition", scene_path, entry_id)

func restore_saved_scene_if_needed() -> void:
	var saved_scene_path := SaveManager.get_saved_scene_path()
	if saved_scene_path == "":
		var active_scene_path := _get_active_scene_path()
		SaveManager.set_current_scene_path(active_scene_path)
		_remove_used_room_interactables(get_active_world())
		_remove_defeated_room_enemies(get_active_world(), active_scene_path)
		_restore_room_drops(get_active_world(), active_scene_path)
		return
	if saved_scene_path == _get_active_scene_path():
		SaveManager.set_current_scene_path(saved_scene_path)
		_remove_used_room_interactables(get_active_world())
		_remove_defeated_room_enemies(get_active_world(), saved_scene_path)
		_restore_room_drops(get_active_world(), saved_scene_path)
		return
	transition_to_scene(saved_scene_path)

func get_active_world() -> Node:
	var main := get_tree().root.get_node_or_null("main")
	if main == null:
		return null
	return main.get_node_or_null("World")

func add_to_active_world(node: Node) -> void:
	if node == null:
		return
	var world := get_active_world()
	if world != null:
		world.add_child(node)

func _run_transition(scene_path: String, entry_id: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	await _fade_to(1.0)

	var main := get_tree().root.get_node_or_null("main")
	if main == null:
		_is_transitioning = false
		await _fade_to(0.0)
		return

	var packed_scene := load(scene_path) as PackedScene
	if packed_scene == null:
		push_error("[SceneTransition] Failed to load scene: %s" % scene_path)
		_is_transitioning = false
		await _fade_to(0.0)
		return

	var old_world := main.get_node_or_null("World")
	var old_player := _find_player(old_world)
	if old_player != null:
		SaveManager.stage_runtime_player_state(old_player, entry_id == "")

	if old_world != null:
		main.remove_child(old_world)
		old_world.queue_free()

	var new_world := packed_scene.instantiate()
	new_world.name = "World"
	SaveManager.set_current_scene_path(scene_path)
	main.add_child(new_world)
	main.move_child(new_world, main.get_child_count() - 1)

	await get_tree().process_frame

	var player := _find_player(new_world)
	var entry_point := _find_entry_point(new_world, entry_id)
	if player != null and entry_point != null:
		player.global_position = entry_point.global_position

	SaveManager.register_player(player)
	SaveManager.set_current_scene_path(scene_path)
	_remove_used_room_interactables(new_world)
	_remove_defeated_room_enemies(new_world, scene_path)
	_restore_room_drops(new_world, scene_path)
	SaveManager.save_game()
	scene_changed.emit(scene_path, player)

	await _fade_to(0.0)
	_is_transitioning = false

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", alpha, 0.2)
	await tween.finished

func _find_player(root: Node) -> Player:
	if root == null:
		return null
	for child in root.find_children("*", "Node", true, false):
		if child is Player:
			return child
	return null

func _find_entry_point(root: Node, entry_id: String) -> SceneEntryPoint:
	if root == null or entry_id == "":
		return null
	for node in get_tree().get_nodes_in_group("scene_entry_point"):
		if node is SceneEntryPoint and root.is_ancestor_of(node) and node.entry_id == entry_id:
			return node
	return null

func _restore_room_drops(world: Node, scene_path: String) -> void:
	if world == null:
		return
	for drop_data in SaveManager.get_room_drops(scene_path):
		if not drop_data is Dictionary:
			continue
		var drop_id := str(drop_data.get("id", ""))
		if _world_has_persistent_drop(world, drop_id):
			continue
		var drop = ITEM_DROP_SCENE.instantiate()
		drop.persistent_drop_id = drop_id
		drop.item_id = str(drop_data.get("item_id", ""))
		drop.quantity = int(drop_data.get("quantity", 1))
		drop.pickup_delay = 0.15
		world.add_child(drop)
		drop.set_drop_global_position(Vector2(
			float(drop_data.get("pos_x", 0.0)),
			float(drop_data.get("pos_y", 0.0))
		))

func _remove_defeated_room_enemies(world: Node, scene_path: String) -> void:
	if world == null:
		return
	for node in world.find_children("*", "Node", true, false):
		if node is BaseEnemy or node is FrogBoss or node is OrcBoss:
			if SaveManager.is_enemy_defeated(scene_path, node):
				node.queue_free()

func _remove_used_room_interactables(world: Node) -> void:
	if world == null:
		return
	for node in world.find_children("*", "Node", true, false):
		if node.has_method("_open") and SaveManager.is_room_interactable_used(node):
			node.queue_free()

func _world_has_persistent_drop(world: Node, drop_id: String) -> bool:
	if drop_id == "":
		return false
	for node in world.find_children("*", "Area2D", true, false):
		if "persistent_drop_id" in node and str(node.persistent_drop_id) == drop_id:
			return true
	return false

func _get_active_scene_path() -> String:
	var main := get_tree().root.get_node_or_null("main")
	if main == null:
		return DEFAULT_SCENE_PATH
	var world := main.get_node_or_null("World")
	if world == null or world.scene_file_path == "":
		return DEFAULT_SCENE_PATH
	return world.scene_file_path
