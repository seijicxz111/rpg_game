extends CanvasLayer

@onready var close_btn: Button = $Root/Panel/Buttons/CloseButton
@onready var panel: Control = $Root/Panel

@onready var level_label: Label = $Root/Panel/Values/LevelValueLabel
@onready var hp_bar: TextureProgressBar = $Root/Panel/Values/HpBar
@onready var hp_label: Label = $Root/Panel/Values/HpValueLabel
@onready var xp_bar: TextureProgressBar = $Root/Panel/Values/XpBar
@onready var exp_label: Label = $Root/Panel/Values/ExpValueLabel
@onready var sta_bar: TextureProgressBar = $Root/Panel/Values/StaBar
@onready var sta_label: Label = $Root/Panel/Values/StaValueLabel
@onready var available_points_label: Label = $Root/Panel/Values/AvailablePointsLabel

@onready var str_value_label: Label = $Root/Panel/Values/StrValueLabel
@onready var agi_value_label: Label = $Root/Panel/Values/AgiValueLabel
@onready var vit_value_label: Label = $Root/Panel/Values/VitValueLabel
@onready var dex_value_label: Label = $Root/Panel/Values/DexValueLabel
@onready var int_value_label: Label = $Root/Panel/Values/IntValueLabel

@onready var description_label: Label = $Root/Panel/Values/DescriptionLabel
@onready var derived_crit_label: Label = $Root/Panel/Values/DerivedCritLabel
@onready var derived_attack_label: Label = $Root/Panel/Values/DerivedAttackLabel
@onready var derived_attack_speed_label: Label = $Root/Panel/Values/DerivedAttackSpdLabel
@onready var derived_evasion_label: Label = $Root/Panel/Values/DerivedEvasionLabel
@onready var derived_accuracy_label: Label = $Root/Panel/Values/DerivedAccuracyLabel2

@onready var str_plus_btn: Button = $Root/Panel/Buttons/StrPlusBtn
@onready var agi_plus_btn: Button = $Root/Panel/Buttons/AgiPlusBtn
@onready var vit_plus_btn: Button = $Root/Panel/Buttons/VitPlusBtn
@onready var dex_plus_btn: Button = $Root/Panel/Buttons/DexPlusBtn
@onready var int_plus_btn: Button = $Root/Panel/Buttons/IntPlusBtn

var _tracked_player: Player = null
var _base_panel_offsets := {
	"left": 0.0,
	"top": 0.0,
	"right": 0.0,
	"bottom": 0.0,
}

const STAT_DESCRIPTIONS := {
	"str": "STR\nDamage and knockback.",
	"agi": "AGI\nMove speed, stamina, regen.",
	"vit": "VIT\nMax HP and mitigation.",
	"dex": "DEX\nAttack speed, crit,\naccuracy, evasion.",
	"int": "INT\nReserved for mage path.",
}

func _ready() -> void:
	visible = false
	_cache_panel_offsets()

	close_btn.pressed.connect(_close_menu)
	str_plus_btn.pressed.connect(func(): _spend("str"))
	agi_plus_btn.pressed.connect(func(): _spend("agi"))
	vit_plus_btn.pressed.connect(func(): _spend("vit"))
	dex_plus_btn.pressed.connect(func(): _spend("dex"))
	int_plus_btn.pressed.connect(func(): _spend("int"))

	_bind_stat_hover("str", str_plus_btn, str_value_label)
	_bind_stat_hover("agi", agi_plus_btn, agi_value_label)
	_bind_stat_hover("vit", vit_plus_btn, vit_value_label)
	_bind_stat_hover("dex", dex_plus_btn, dex_value_label)
	_bind_stat_hover("int", int_plus_btn, int_value_label)

	if not PlayerStats.stats_changed.is_connected(_refresh):
		PlayerStats.stats_changed.connect(_refresh)
	if not PlayerStats.xp_changed.is_connected(_on_xp_changed):
		PlayerStats.xp_changed.connect(_on_xp_changed)
	if not PlayerStats.level_changed.is_connected(_on_level_changed):
		PlayerStats.level_changed.connect(_on_level_changed)

	_track_player()
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("stats_menu"):
		visible = not visible
		if visible:
			_refresh()
		get_viewport().set_input_as_handled()

func _close_menu() -> void:
	visible = false

func _on_xp_changed(_current_xp: int, _xp_to_next: int) -> void:
	_refresh()

func _on_level_changed(_new_level: int) -> void:
	_refresh()

func _refresh() -> void:
	_track_player()

	level_label.text = str(PlayerStats.level)
	available_points_label.text = str(PlayerStats.stat_points)
	_refresh_bars()

	str_value_label.text = str(PlayerStats.str_stat)
	agi_value_label.text = str(PlayerStats.agi_stat)
	vit_value_label.text = str(PlayerStats.vit_stat)
	dex_value_label.text = str(PlayerStats.dex_stat)
	int_value_label.text = str(PlayerStats.int_stat)

	derived_crit_label.text = "+%d%% CRIT\n+%d%% C.DMG" % [
		roundi(PlayerStats.get_crit_chance_bonus() * 100.0),
		roundi(PlayerStats.get_crit_damage_bonus() * 100.0),
	]
	derived_attack_label.text = "+%d%% SPD\n+%d STA" % [
		roundi(PlayerStats.get_speed_bonus() * 100.0),
		PlayerStats.get_stamina_bonus(),
	]
	derived_attack_speed_label.text = "+%d%% ASPD" % [
		roundi(PlayerStats.get_attack_speed_bonus() * 100.0),
	]
	derived_evasion_label.text = "+%d%% EVA" % [
		roundi(PlayerStats.get_evasion_bonus() * 100.0),
	]
	derived_accuracy_label.text = "+%d%% HIT" % [
		roundi(PlayerStats.get_accuracy_bonus() * 100.0),
	]

	if description_label.text.is_empty():
		description_label.text = STAT_DESCRIPTIONS["str"]

func _spend(stat: String) -> void:
	if not PlayerStats.spend_point(stat):
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("apply_stat_bonuses"):
		player.apply_stat_bonuses()
	description_label.text = STAT_DESCRIPTIONS.get(stat, "")
	SaveManager.save_game()
	_refresh()

func _bind_stat_hover(stat: String, button: Button, value_label: Label) -> void:
	button.mouse_entered.connect(func(): _show_description(stat))
	value_label.mouse_entered.connect(func(): _show_description(stat))
	button.focus_entered.connect(func(): _show_description(stat))

func _show_description(stat: String) -> void:
	description_label.text = STAT_DESCRIPTIONS.get(stat, "")

func _process(_delta: float) -> void:
	if _tracked_player == null or not is_instance_valid(_tracked_player):
		_track_player()
	_apply_camera_shake_offset()

func _track_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == _tracked_player:
		return
	_tracked_player = player
	if _tracked_player == null:
		return
	if not _tracked_player.health_changed.is_connected(_on_player_health_changed):
		_tracked_player.health_changed.connect(_on_player_health_changed)
	if not _tracked_player.stamina_changed.is_connected(_on_player_stamina_changed):
		_tracked_player.stamina_changed.connect(_on_player_stamina_changed)
	_refresh_bars()

func _on_player_health_changed(_new_health: int) -> void:
	_refresh_bars()

func _on_player_stamina_changed(_new_stamina: float) -> void:
	_refresh_bars()

func _refresh_bars() -> void:
	var player := _tracked_player
	if player:
		hp_bar.max_value = maxf(float(player.base_health), 1.0)
		hp_bar.value = clampf(float(player.health), 0.0, hp_bar.max_value)
		hp_label.text = "%d / %d" % [player.health, player.base_health]
		sta_bar.max_value = maxf(player.max_stamina, 1.0)
		sta_bar.value = clampf(player.stamina, 0.0, sta_bar.max_value)
		sta_label.text = "%d / %d" % [int(player.stamina), int(player.max_stamina)]
	else:
		hp_bar.max_value = 1.0
		hp_bar.value = 0.0
		hp_label.text = "-- / --"
		sta_bar.max_value = 1.0
		sta_bar.value = 0.0
		sta_label.text = "-- / --"

	if PlayerStats.level >= PlayerStats.MAX_LEVEL:
		xp_bar.max_value = 1.0
		xp_bar.value = 1.0
		exp_label.text = "MAX"
	else:
		var xp_current := PlayerStats.xp_in_level()
		var xp_needed := PlayerStats.xp_needed_this_level()
		xp_bar.max_value = maxf(float(xp_needed), 1.0)
		xp_bar.value = clampf(float(xp_current), 0.0, xp_bar.max_value)
		exp_label.text = "%d / %d" % [xp_current, xp_needed]

func _cache_panel_offsets() -> void:
	_base_panel_offsets.left = panel.offset_left
	_base_panel_offsets.top = panel.offset_top
	_base_panel_offsets.right = panel.offset_right
	_base_panel_offsets.bottom = panel.offset_bottom

func _apply_camera_shake_offset() -> void:
	if panel == null:
		return
	var camera := get_tree().get_first_node_in_group("camera") as Camera2D
	var shake_offset := Vector2.ZERO
	if visible and camera != null:
		var zoom_x := camera.zoom.x if camera.zoom.x != 0.0 else 1.0
		var zoom_y := camera.zoom.y if camera.zoom.y != 0.0 else 1.0
		shake_offset = Vector2(camera.offset.x / zoom_x, camera.offset.y / zoom_y)
	panel.offset_left = _base_panel_offsets.left + shake_offset.x
	panel.offset_top = _base_panel_offsets.top + shake_offset.y
	panel.offset_right = _base_panel_offsets.right + shake_offset.x
	panel.offset_bottom = _base_panel_offsets.bottom + shake_offset.y
