class_name BlacksmithUI extends CanvasLayer

signal blacksmith_closed

const BASE_SIZE := Vector2(300, 196)
const MAX_UI_SCALE := 3.0

@export var gold_costs: Array[int] = [25, 50, 90, 140, 210]
@export var bone_costs: Array[int] = [2, 4, 7, 10, 14]
@export var fang_costs: Array[int] = [0, 1, 2, 3, 5]
@export var bone_item_id: String = "orc_bone"
@export var fang_item_id: String = "orc_fang"

@onready var root: Control = $Root
@onready var level_label: Label = $Root/Panel/LevelLabel
@onready var damage_label: Label = $Root/Panel/DamageLabel
@onready var cost_label: Label = $Root/Panel/CostLabel
@onready var material_label: Label = $Root/Panel/MaterialLabel
@onready var remaining_label: Label = $Root/Panel/RemainingLabel
@onready var feedback_label: Label = $Root/Panel/FeedbackLabel
@onready var upgrade_button: Button = $Root/Panel/UpgradeButton
@onready var close_button: Button = $Root/Panel/CloseButton

var _blacksmith: Node = null

func _ready() -> void:
	add_to_group("blacksmith_ui")
	visible = false
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	close_button.pressed.connect(close_blacksmith)
	if not Inventory.inventory_changed.is_connected(_refresh):
		Inventory.inventory_changed.connect(_refresh)
	if not Inventory.gold_changed.is_connected(_on_gold_changed):
		Inventory.gold_changed.connect(_on_gold_changed)
	if not PlayerStats.weapon_upgrade_changed.is_connected(_on_weapon_upgrade_changed):
		PlayerStats.weapon_upgrade_changed.connect(_on_weapon_upgrade_changed)
	get_viewport().size_changed.connect(_position_root)
	_position_root()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel"):
		close_blacksmith()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and not upgrade_button.disabled:
		_on_upgrade_pressed()
		get_viewport().set_input_as_handled()

func open_blacksmith(blacksmith: Node) -> void:
	_blacksmith = blacksmith
	feedback_label.text = ""
	_position_root()
	visible = true
	_refresh()

func close_blacksmith() -> void:
	if not visible:
		return
	visible = false
	if _blacksmith != null and _blacksmith.has_method("notify_blacksmith_closed"):
		_blacksmith.notify_blacksmith_closed()
	_blacksmith = null
	blacksmith_closed.emit()

func _position_root() -> void:
	if root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var available := viewport_size - Vector2(16, 16)
	var scale_value := floorf(minf(MAX_UI_SCALE, minf(available.x / BASE_SIZE.x, available.y / BASE_SIZE.y)))
	scale_value = maxf(scale_value, 1.0)
	root.scale = Vector2(scale_value, scale_value)
	root.position = ((viewport_size - BASE_SIZE * scale_value) * 0.5).round()

func _refresh() -> void:
	if not visible or level_label == null:
		return
	var level := PlayerStats.get_weapon_upgrade_level()
	var max_level := PlayerStats.MAX_WEAPON_UPGRADE_LEVEL
	var current_damage := PlayerStats.get_weapon_damage_bonus()
	level_label.text = "Weapon +%d / +%d" % [level, max_level]
	damage_label.text = "Damage bonus: +%d" % current_damage
	var validation_error := _material_validation_error()
	if validation_error != "":
		cost_label.text = "Invalid material setup"
		material_label.text = ""
		remaining_label.text = ""
		feedback_label.text = validation_error
		upgrade_button.disabled = true
		upgrade_button.text = "LOCKED"
		return
	if level >= max_level:
		cost_label.text = "Max upgrade reached"
		material_label.text = ""
		remaining_label.text = ""
		upgrade_button.disabled = true
		upgrade_button.text = "MAXED"
		return
	var costs := _cost_for_level(level)
	var next_damage := current_damage + PlayerStats.WEAPON_UPGRADE_DAMAGE_PER_LEVEL
	damage_label.text = "Damage bonus: +%d -> +%d" % [current_damage, next_damage]
	cost_label.text = "Gold: %d / %d" % [Inventory.gold, int(costs["gold"])]
	material_label.text = "Bone %d/%d   Fang %d/%d" % [
		Inventory.count_item(bone_item_id),
		int(costs["bone"]),
		Inventory.count_item(fang_item_id),
		int(costs["fang"]),
	]
	remaining_label.text = _remaining_cost_text(level)
	upgrade_button.disabled = not _can_pay(costs)
	upgrade_button.text = "UPGRADE"
	if upgrade_button.disabled and feedback_label.text == "":
		feedback_label.text = _missing_cost_text(costs)
	elif not upgrade_button.disabled and feedback_label.text.begins_with("Need "):
		feedback_label.text = ""

func _on_upgrade_pressed() -> void:
	var level := PlayerStats.get_weapon_upgrade_level()
	if level >= PlayerStats.MAX_WEAPON_UPGRADE_LEVEL:
		feedback_label.text = "Already maxed."
		_refresh()
		return
	var costs := _cost_for_level(level)
	if not _can_pay(costs):
		feedback_label.text = "Need more materials."
		_refresh()
		return
	if not Inventory.spend_gold(int(costs["gold"])):
		feedback_label.text = "Need more gold."
		_refresh()
		return
	if not Inventory.remove_item(bone_item_id, int(costs["bone"])):
		Inventory.add_gold(int(costs["gold"]))
		feedback_label.text = "Need more bone."
		_refresh()
		return
	if int(costs["fang"]) > 0 and not Inventory.remove_item(fang_item_id, int(costs["fang"])):
		Inventory.add_gold(int(costs["gold"]))
		Inventory.add_item(bone_item_id, int(costs["bone"]))
		feedback_label.text = "Need more fang."
		_refresh()
		return
	if not PlayerStats.upgrade_weapon():
		Inventory.add_gold(int(costs["gold"]))
		Inventory.add_item(bone_item_id, int(costs["bone"]))
		if int(costs["fang"]) > 0:
			Inventory.add_item(fang_item_id, int(costs["fang"]))
		feedback_label.text = "Cannot upgrade."
		_refresh()
		return
	if _blacksmith != null and _blacksmith.has_method("play_upgrade_feedback"):
		_blacksmith.play_upgrade_feedback()
	feedback_label.text = "Weapon upgraded."
	SaveManager.save_game()
	_refresh()

func _cost_for_level(level: int) -> Dictionary:
	return {
		"gold": _value_at(gold_costs, level),
		"bone": _value_at(bone_costs, level),
		"fang": _value_at(fang_costs, level),
	}

func _value_at(values: Array[int], index: int) -> int:
	if values.is_empty():
		return 0
	return values[clampi(index, 0, values.size() - 1)]

func _can_pay(costs: Dictionary) -> bool:
	return Inventory.gold >= int(costs["gold"]) \
		and Inventory.count_item(bone_item_id) >= int(costs["bone"]) \
		and Inventory.count_item(fang_item_id) >= int(costs["fang"])

func _on_gold_changed(_new_gold: int) -> void:
	_refresh()

func _on_weapon_upgrade_changed(_new_level: int) -> void:
	_refresh()

func _remaining_cost_text(level: int) -> String:
	var gold_total := 0
	var bone_total := 0
	var fang_total := 0
	for cost_level in range(level, PlayerStats.MAX_WEAPON_UPGRADE_LEVEL):
		var costs := _cost_for_level(cost_level)
		gold_total += int(costs["gold"])
		bone_total += int(costs["bone"])
		fang_total += int(costs["fang"])
	return "To max: %dG  Bone %d  Fang %d" % [gold_total, bone_total, fang_total]

func _material_validation_error() -> String:
	if ItemDatabase.get_item(bone_item_id).is_empty():
		return "Missing item id: %s" % bone_item_id
	if fang_item_id != "" and ItemDatabase.get_item(fang_item_id).is_empty():
		return "Missing item id: %s" % fang_item_id
	return ""

func _missing_cost_text(costs: Dictionary) -> String:
	if Inventory.gold < int(costs["gold"]):
		return "Need %d more gold." % (int(costs["gold"]) - Inventory.gold)
	if Inventory.count_item(bone_item_id) < int(costs["bone"]):
		return "Need %d more bone." % (int(costs["bone"]) - Inventory.count_item(bone_item_id))
	if Inventory.count_item(fang_item_id) < int(costs["fang"]):
		return "Need %d more fang." % (int(costs["fang"]) - Inventory.count_item(fang_item_id))
	return ""
