## Autoload as "SaveManager"
extends Node

signal game_saved
signal game_loaded

const SAVE_PATH := "user://save_data.cfg"
const SAVE_VERSION := 1
const AUTOSAVE_INTERVAL := 60.0

var _autosave_timer: float = 0.0
var _player_cache: Node = null
var _respawn_point: Vector2 = Vector2.ZERO
var _has_respawn_point: bool = false
var _respawn_scene_path: String = "res://scenes/world.tscn"
var _active_checkpoint_id: String = ""
var _world_flags: Dictionary = {}
var _room_drops: Dictionary = {}
var _defeated_room_enemies: Dictionary = {}

var _pending_player_data: Dictionary = {}
var _current_scene_path: String = "res://scenes/world.tscn"
var _saved_scene_path: String = ""
var _has_loaded_once: bool = false

func _ready() -> void:
	get_tree().set_auto_accept_quit(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()

func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		_player_cache = player

	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		save_game()

func register_player(player: Node) -> void:
	_player_cache = player

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_respawn_point = Vector2.ZERO
	_has_respawn_point = false
	_respawn_scene_path = "res://scenes/world.tscn"
	_active_checkpoint_id = ""
	_world_flags.clear()
	_room_drops.clear()
	_defeated_room_enemies.clear()
	_pending_player_data.clear()
	_current_scene_path = "res://scenes/world.tscn"
	_saved_scene_path = ""
	_has_loaded_once = false
	print("[SaveManager] Save deleted.")

func set_respawn_point(point: Vector2, checkpoint_id: String = "") -> void:
	_respawn_point = point
	_has_respawn_point = true
	_respawn_scene_path = _current_scene_path
	if checkpoint_id != "":
		_active_checkpoint_id = checkpoint_id
		set_world_flag("checkpoint:%s:activated" % checkpoint_id, true)

func get_respawn_point(default_point: Vector2) -> Vector2:
	if _has_respawn_point:
		return _respawn_point
	return default_point

func get_respawn_scene_path() -> String:
	return _respawn_scene_path

func get_active_checkpoint_id() -> String:
	return _active_checkpoint_id

func set_world_flag(flag_name: String, value: Variant = true) -> void:
	if flag_name == "":
		return
	_world_flags[flag_name] = value

func get_world_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return _world_flags.get(flag_name, default_value)

func get_world_flags() -> Dictionary:
	return _world_flags.duplicate(true)

func register_room_drop(drop: Node, saved_position: Variant = null) -> void:
	if drop == null or _current_scene_path == "":
		return
	var drop_id := ""
	if "persistent_drop_id" in drop:
		drop_id = str(drop.persistent_drop_id)
	if drop_id == "":
		drop_id = "drop_%d_%d" % [Time.get_ticks_usec(), randi()]
		if "persistent_drop_id" in drop:
			drop.persistent_drop_id = drop_id

	var drop_position: Vector2 = drop.global_position
	if saved_position is Vector2:
		drop_position = saved_position

	var drops: Array = _room_drops.get(_current_scene_path, [])
	var data := {
		"id": drop_id,
		"item_id": str(drop.item_id),
		"quantity": int(drop.quantity),
		"pos_x": drop_position.x,
		"pos_y": drop_position.y,
	}
	for i in drops.size():
		if str(drops[i].get("id", "")) == drop_id:
			drops[i] = data
			_room_drops[_current_scene_path] = drops
			return
	drops.append(data)
	_room_drops[_current_scene_path] = drops

func unregister_room_drop(drop: Node) -> void:
	if drop == null or _current_scene_path == "":
		return
	var drop_id := ""
	if "persistent_drop_id" in drop:
		drop_id = str(drop.persistent_drop_id)
	if drop_id == "":
		return
	var drops: Array = _room_drops.get(_current_scene_path, [])
	for i in range(drops.size() - 1, -1, -1):
		if str(drops[i].get("id", "")) == drop_id:
			drops.remove_at(i)
	_room_drops[_current_scene_path] = drops

func get_room_drops(scene_path: String) -> Array:
	var drops: Array = _room_drops.get(scene_path, [])
	return drops.duplicate(true)

func mark_enemy_defeated(enemy: Node) -> void:
	if enemy == null or _current_scene_path == "":
		return
	var enemy_key := _enemy_persistence_key(enemy)
	if enemy_key == "":
		return
	var defeated: Array = _defeated_room_enemies.get(_current_scene_path, [])
	if not defeated.has(enemy_key):
		defeated.append(enemy_key)
	_defeated_room_enemies[_current_scene_path] = defeated

func is_enemy_defeated(scene_path: String, enemy: Node) -> bool:
	if enemy == null:
		return false
	var enemy_key := _enemy_persistence_key(enemy)
	if enemy_key == "":
		return false
	var defeated: Array = _defeated_room_enemies.get(scene_path, [])
	return defeated.has(enemy_key)

func get_defeated_enemies(scene_path: String) -> Array:
	var defeated: Array = _defeated_room_enemies.get(scene_path, [])
	return defeated.duplicate(true)

func mark_room_interactable_used(interactable: Node) -> void:
	if interactable == null:
		return
	set_world_flag(_room_interactable_flag(interactable), true)

func is_room_interactable_used(interactable: Node) -> bool:
	if interactable == null:
		return false
	if "persistent_id" in interactable and str(interactable.persistent_id) != "":
		var persistent_key := ":%s:used" % str(interactable.persistent_id)
		for flag_name in _world_flags.keys():
			if str(flag_name).begins_with("interactable:") and str(flag_name).ends_with(persistent_key):
				return bool(_world_flags[flag_name])
	return bool(get_world_flag(_room_interactable_flag(interactable), false))

func set_current_scene_path(scene_path: String) -> void:
	if scene_path == "":
		return
	_current_scene_path = scene_path

func get_current_scene_path() -> String:
	return _current_scene_path

func get_saved_scene_path() -> String:
	return _saved_scene_path

func has_loaded_once() -> bool:
	return _has_loaded_once

func stage_runtime_player_state(player: Node, include_position: bool = true) -> void:
	if player == null:
		return
	_pending_player_data = {
		"health": player.health,
		"base_health": player.base_health,
		"stamina": player.stamina,
		"pos_x": player.global_position.x if include_position else -1.0,
		"pos_y": player.global_position.y if include_position else -1.0,
	}

func save_game() -> void:
	var cfg := ConfigFile.new()

	_write_meta(cfg)
	_write_player_stats(cfg)
	_write_player(cfg)
	_write_inventory(cfg)
	_write_quests(cfg)
	_write_world(cfg)

	var err := cfg.save(SAVE_PATH)
	if err == OK:
		print("[SaveManager] Game saved.")
		game_saved.emit()
	else:
		push_error("[SaveManager] Save failed - error %d" % err)

func load_game() -> void:
	if not has_save():
		push_warning("[SaveManager] No save file found.")
		return

	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		push_error("[SaveManager] Load failed - error %d" % err)
		return

	_read_player_stats(cfg)
	_read_player(cfg)
	_read_inventory(cfg)
	_read_quests(cfg)
	_read_world(cfg)

	_has_loaded_once = true
	print("[SaveManager] Game loaded.")
	game_loaded.emit()

func consume_pending_player_data() -> Dictionary:
	var data := _pending_player_data.duplicate(true)
	_pending_player_data.clear()
	return data

func _write_meta(cfg: ConfigFile) -> void:
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("meta", "saved_unix_time", Time.get_unix_time_from_system())

func _write_player_stats(cfg: ConfigFile) -> void:
	var stats_data := PlayerStats.get_save_data()
	for key in stats_data.keys():
		cfg.set_value("player_stats", key, stats_data[key])

func _write_player(cfg: ConfigFile) -> void:
	var player := _get_player()
	if player == null:
		return
	cfg.set_value("player", "health", player.health)
	cfg.set_value("player", "base_health", player.base_health)
	cfg.set_value("player", "stamina", player.stamina)
	cfg.set_value("player", "pos_x", player.global_position.x)
	cfg.set_value("player", "pos_y", player.global_position.y)
	cfg.set_value("player", "has_respawn_point", _has_respawn_point)
	cfg.set_value("player", "respawn_x", _respawn_point.x)
	cfg.set_value("player", "respawn_y", _respawn_point.y)
	cfg.set_value("player", "respawn_scene_path", _respawn_scene_path)
	cfg.set_value("player", "active_checkpoint_id", _active_checkpoint_id)
	cfg.set_value("player", "scene_path", _current_scene_path)

func _write_inventory(cfg: ConfigFile) -> void:
	var inv_data := Inventory.get_save_data()
	for key in inv_data.keys():
		cfg.set_value("inventory", key, inv_data[key])

func _write_quests(cfg: ConfigFile) -> void:
	var quest_data := QuestManager.get_save_data()
	for key in quest_data.keys():
		cfg.set_value("quests", key, quest_data[key])

func _write_world(cfg: ConfigFile) -> void:
	cfg.set_value("world", "flags", _world_flags.duplicate(true))
	cfg.set_value("world", "room_drops", _room_drops.duplicate(true))
	cfg.set_value("world", "defeated_room_enemies", _defeated_room_enemies.duplicate(true))

func _read_player_stats(cfg: ConfigFile) -> void:
	PlayerStats.apply_save_data({
		"level": cfg.get_value("player_stats", "level", 1),
		"xp": cfg.get_value("player_stats", "xp", 0),
		"stat_points": cfg.get_value("player_stats", "stat_points", 0),
		"str": cfg.get_value("player_stats", "str", 1),
		"agi": cfg.get_value("player_stats", "agi", 1),
		"vit": cfg.get_value("player_stats", "vit", 1),
		"dex": cfg.get_value("player_stats", "dex", 1),
		"int": cfg.get_value("player_stats", "int", 1),
		"weapon_upgrade_level": cfg.get_value("player_stats", "weapon_upgrade_level", 0),
	})

func _read_player(cfg: ConfigFile) -> void:
	_pending_player_data = {
		"health": cfg.get_value("player", "health", 100),
		"base_health": cfg.get_value("player", "base_health", 100),
		"stamina": cfg.get_value("player", "stamina", 100.0),
		"pos_x": cfg.get_value("player", "pos_x", -1.0),
		"pos_y": cfg.get_value("player", "pos_y", -1.0),
	}
	_has_respawn_point = bool(cfg.get_value("player", "has_respawn_point", false))
	_respawn_point = Vector2(
		float(cfg.get_value("player", "respawn_x", 0.0)),
		float(cfg.get_value("player", "respawn_y", 0.0))
	)
	_respawn_scene_path = str(cfg.get_value("player", "respawn_scene_path", "res://scenes/world.tscn"))
	_active_checkpoint_id = str(cfg.get_value("player", "active_checkpoint_id", ""))
	_saved_scene_path = str(cfg.get_value("player", "scene_path", "res://scenes/world.tscn"))

func _read_inventory(cfg: ConfigFile) -> void:
	Inventory.apply_save_data({
		"slots": cfg.get_value("inventory", "slots", []),
		"gold": cfg.get_value("inventory", "gold", 0),
	})

func _read_quests(cfg: ConfigFile) -> void:
	QuestManager.apply_save_data({
		"active_quests": cfg.get_value("quests", "active_quests", {}),
		"completed_quests": cfg.get_value("quests", "completed_quests", {}),
		"tracked_quest_id": cfg.get_value("quests", "tracked_quest_id", ""),
	})

func _read_world(cfg: ConfigFile) -> void:
	var flags = cfg.get_value("world", "flags", {})
	_world_flags = flags.duplicate(true) if flags is Dictionary else {}
	var room_drops = cfg.get_value("world", "room_drops", {})
	_room_drops = room_drops.duplicate(true) if room_drops is Dictionary else {}
	var defeated_enemies = cfg.get_value("world", "defeated_room_enemies", {})
	_defeated_room_enemies = defeated_enemies.duplicate(true) if defeated_enemies is Dictionary else {}

func _get_player() -> Node:
	if _player_cache != null and is_instance_valid(_player_cache):
		return _player_cache
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		_player_cache = player
	return player

func _enemy_persistence_key(enemy: Node) -> String:
	if enemy == null:
		return ""
	var world := SceneTransition.get_active_world() if has_node("/root/SceneTransition") else null
	if world != null and world.is_ancestor_of(enemy):
		return str(world.get_path_to(enemy))
	return str(enemy.get_path())

func _room_interactable_flag(interactable: Node) -> String:
	var scene_path := _current_scene_path
	var world := SceneTransition.get_active_world() if has_node("/root/SceneTransition") else null
	var node_key := str(interactable.get_path())
	if "persistent_id" in interactable and str(interactable.persistent_id) != "":
		node_key = str(interactable.persistent_id)
	elif world != null and world.is_ancestor_of(interactable):
		node_key = str(world.get_path_to(interactable))
	return "interactable:%s:%s:used" % [scene_path, node_key]
