## QuestManager.gd
## Autoload as "QuestManager".

extends Node

signal quest_started(quest_id: String)
signal quest_progressed(quest_id: String, current: int, required: int)
signal quest_completed(quest_id: String)
signal active_quest_changed(quest_id: String)

const QUESTS: Dictionary = {
	"clear_slimes": {
		"title": "Clear the Slimes",
		"description": "Defeat slimes near the camp.",
		"objective_type": "kill",
		"target_id": "slime",
		"required": 3,
		"reward_gold": 25,
		"reward_xp": 40,
	},
	"gather_bones": {
		"title": "Gather Bones",
		"description": "Collect bones from orcs.",
		"objective_type": "collect",
		"target_id": "orc_bone",
		"required": 3,
		"reward_gold": 20,
		"reward_xp": 35,
	},
}

var active_quests: Dictionary = {}
var completed_quests: Dictionary = {}
var tracked_quest_id: String = ""

func _ready() -> void:
	Inventory.item_added.connect(report_collected)

func get_save_data() -> Dictionary:
	return {
		"active_quests": active_quests.duplicate(true),
		"completed_quests": completed_quests.duplicate(true),
		"tracked_quest_id": tracked_quest_id,
	}

func apply_save_data(data: Dictionary) -> void:
	active_quests = _sanitize_quest_state(data.get("active_quests", {}))
	completed_quests = _sanitize_completed_state(data.get("completed_quests", {}))
	tracked_quest_id = str(data.get("tracked_quest_id", ""))
	if tracked_quest_id == "" or not active_quests.has(tracked_quest_id):
		tracked_quest_id = _first_active_quest_id()
	active_quest_changed.emit(tracked_quest_id)

func start_quest(quest_id: String) -> void:
	if not QUESTS.has(quest_id) or active_quests.has(quest_id) or completed_quests.has(quest_id):
		return
	active_quests[quest_id] = {
		"current": 0,
		"completed": false,
	}
	if tracked_quest_id == "":
		tracked_quest_id = quest_id
		active_quest_changed.emit(tracked_quest_id)
	quest_started.emit(quest_id)

func is_quest_active(quest_id: String) -> bool:
	return active_quests.has(quest_id)

func is_quest_completed(quest_id: String) -> bool:
	return completed_quests.has(quest_id)

func get_quest_progress_text(quest_id: String) -> String:
	var quest: Dictionary = QUESTS.get(quest_id, {})
	var state: Dictionary = active_quests.get(quest_id, {})
	if quest.is_empty() or state.is_empty():
		return ""
	var current: int = int(state.get("current", 0))
	var required: int = int(quest.get("required", 1))
	return "%d / %d" % [mini(current, required), required]

func report_kill(enemy_id: String, amount: int = 1) -> void:
	_report_progress("kill", enemy_id, amount)

func report_collected(item_id: String, amount: int = 1) -> void:
	_report_progress("collect", item_id, amount)

func get_tracked_quest_text() -> String:
	if tracked_quest_id == "" or not active_quests.has(tracked_quest_id):
		return ""
	var quest: Dictionary = QUESTS.get(tracked_quest_id, {})
	var state: Dictionary = active_quests.get(tracked_quest_id, {})
	if quest.is_empty() or state.is_empty():
		return ""
	var current: int = int(state.get("current", 0))
	var required: int = int(quest.get("required", 1))
	return "%s\n%d / %d" % [quest.get("title", tracked_quest_id), mini(current, required), required]

func get_quest_log_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for quest_id in active_quests.keys():
		var quest: Dictionary = QUESTS.get(quest_id, {})
		if quest.is_empty():
			continue
		var state: Dictionary = active_quests.get(quest_id, {})
		entries.append({
			"id": quest_id,
			"title": quest.get("title", quest_id),
			"description": quest.get("description", ""),
			"status": "Active",
			"progress": get_quest_progress_text(quest_id),
			"reward_gold": int(quest.get("reward_gold", 0)),
			"reward_xp": int(quest.get("reward_xp", 0)),
			"tracked": quest_id == tracked_quest_id,
		})
	for quest_id in completed_quests.keys():
		var quest: Dictionary = QUESTS.get(quest_id, {})
		if quest.is_empty():
			continue
		entries.append({
			"id": quest_id,
			"title": quest.get("title", quest_id),
			"description": quest.get("description", ""),
			"status": "Completed",
			"progress": "Done",
			"reward_gold": int(quest.get("reward_gold", 0)),
			"reward_xp": int(quest.get("reward_xp", 0)),
			"tracked": false,
		})
	return entries

func _report_progress(objective_type: String, target_id: String, amount: int) -> void:
	if amount <= 0:
		return
	for quest_id in active_quests.keys():
		var quest: Dictionary = QUESTS.get(quest_id, {})
		if quest.get("objective_type", "") != objective_type:
			continue
		if quest.get("target_id", "") != target_id:
			continue
		var state: Dictionary = active_quests[quest_id]
		if bool(state.get("completed", false)):
			continue
		var required: int = int(quest.get("required", 1))
		var current: int = mini(int(state.get("current", 0)) + amount, required)
		state["current"] = current
		active_quests[quest_id] = state
		quest_progressed.emit(quest_id, current, required)
		if current >= required:
			_complete_quest(quest_id)

func _complete_quest(quest_id: String) -> void:
	if not active_quests.has(quest_id):
		return
	var quest: Dictionary = QUESTS.get(quest_id, {})
	active_quests.erase(quest_id)
	completed_quests[quest_id] = true
	var reward_gold: int = int(quest.get("reward_gold", 0))
	var reward_xp: int = int(quest.get("reward_xp", 0))
	if reward_gold > 0:
		Inventory.add_gold(reward_gold)
	if reward_xp > 0:
		PlayerStats.add_xp(reward_xp)
	quest_completed.emit(quest_id)
	if tracked_quest_id == quest_id:
		tracked_quest_id = _first_active_quest_id()
		active_quest_changed.emit(tracked_quest_id)

func _sanitize_quest_state(raw_state: Variant) -> Dictionary:
	var clean: Dictionary = {}
	if not (raw_state is Dictionary):
		return clean
	for quest_id in raw_state.keys():
		if not QUESTS.has(quest_id):
			continue
		var raw_entry = raw_state[quest_id]
		if not (raw_entry is Dictionary):
			continue
		clean[quest_id] = {
			"current": maxi(int(raw_entry.get("current", 0)), 0),
			"completed": bool(raw_entry.get("completed", false)),
		}
	return clean

func _sanitize_completed_state(raw_state: Variant) -> Dictionary:
	var clean: Dictionary = {}
	if not (raw_state is Dictionary):
		return clean
	for quest_id in raw_state.keys():
		if QUESTS.has(quest_id) and bool(raw_state[quest_id]):
			clean[quest_id] = true
	return clean

func _first_active_quest_id() -> String:
	for quest_id in active_quests.keys():
		return str(quest_id)
	return ""
