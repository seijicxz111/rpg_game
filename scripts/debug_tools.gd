extends Node

@export var enable_debug_tools: bool = false
@export var reset_stats_now := false:
	set(value):
		if not value:
			reset_stats_now = false
			return
		reset_stats_now = false
		if not enable_debug_tools or Engine.is_editor_hint():
			return
		if not Engine.is_editor_hint():
			PlayerStats.reset_allocated_stats()
			var player := get_tree().get_first_node_in_group("player")
			if player and player.has_method("apply_stat_bonuses"):
				player.apply_stat_bonuses()
			SaveManager.save_game()
			print("[DebugTools] Player stats reset.")
