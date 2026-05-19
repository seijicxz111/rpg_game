extends CanvasLayer

const GAME_FONT := preload("res://assets/Icons/04B_03__.TTF")

var player
@onready var health_bar  = $HealthBar
@onready var stamina_bar = $StaminaBar
@onready var xp_bar      = $CircularXP
@onready var gold_label: Label = $GoldLabel
@onready var level_badge = $LevelBadge        # TextureRect — the "Lv" pixel art icon
@onready var level_label = $LevelBadge/Label      # Label child showing the number

@export var level_up_popup_scene: PackedScene  # assign level_up_popup.tscn in Inspector
@export var max_pickup_toasts: int = 4

var _pickup_toast_layer: Control
var _active_pickup_toasts: Array[Label] = []
var _quest_tracker_button: Button
var _quest_tracker_expanded: bool = true

func _ready() -> void:
	add_to_group("hud")
	if not SceneTransition.scene_changed.is_connected(_on_scene_changed):
		SceneTransition.scene_changed.connect(_on_scene_changed)
	player = null
	_reconnect_player(get_tree().get_first_node_in_group("player"))
	_build_quest_tracker()
	_build_pickup_toast_layer()

	# ── Health / Stamina ──────────────────────
	health_bar.max_value  = player.base_health
	stamina_bar.max_value = player.max_stamina
	# Defer so this runs AFTER player._ready has applied saved health.
	# Do NOT rely on the health_changed signal emitted during player._ready —
	# HUD signals may not be connected yet at that point.
	call_deferred("_sync_bars_initial")

	# ── XP bar ────────────────────────────────
	xp_bar.min_value = 0
	PlayerStats.xp_changed.connect(_on_xp_changed)
	PlayerStats.level_changed.connect(_on_level_changed)
	PlayerStats.leveled_up.connect(_on_leveled_up)
	PlayerStats.stats_changed.connect(_on_stats_changed)
	Inventory.gold_changed.connect(_on_gold_changed)
	SaveManager.game_loaded.connect(_sync_gold_initial)
	QuestManager.quest_started.connect(func(_quest_id: String) -> void: _refresh_quest_tracker())
	QuestManager.quest_progressed.connect(func(_quest_id: String, _current: int, _required: int) -> void: _refresh_quest_tracker())
	QuestManager.quest_completed.connect(func(_quest_id: String) -> void: _refresh_quest_tracker())
	QuestManager.active_quest_changed.connect(func(_quest_id: String) -> void: _refresh_quest_tracker())
	# Defer — same reason as health bar: player._ready() calls load_game(),
	# which sets PlayerStats.level, but that happens AFTER hud._ready() runs.
	call_deferred("_sync_stats_initial")
	call_deferred("_sync_gold_initial")
	call_deferred("_refresh_quest_tracker")

func _sync_stats_initial() -> void:
	_sync_level_label(PlayerStats.level)
	xp_bar.max_value = PlayerStats.xp_needed_this_level()
	xp_bar.value     = PlayerStats.xp_in_level()
	xp_bar.visible = PlayerStats.level < PlayerStats.MAX_LEVEL

func _sync_bars_initial() -> void:
	if player == null:
		return
	# Re-read max_value in case base_health was modified (e.g. future upgrades)
	health_bar.max_value  = player.base_health
	stamina_bar.max_value = player.max_stamina
	# Force-set the bar to the actual saved health — this is the authoritative sync
	health_bar.value  = player.health
	stamina_bar.value = player.stamina

# ── Callbacks ─────────────────────────────────────────────────

func _on_health_changed(new_health: int) -> void:
	health_bar.value = new_health

func _on_stamina_changed(new_stamina: float) -> void:
	stamina_bar.value = new_stamina

func _on_gold_changed(new_gold: int) -> void:
	gold_label.text = "Gold: %d" % new_gold

func _sync_gold_initial() -> void:
	_on_gold_changed(Inventory.gold)

func _on_stats_changed() -> void:
	_sync_bars_initial()
	_sync_stats_initial()

func _on_xp_changed(current_xp: int, xp_to_next: int) -> void:
	xp_bar.max_value = xp_to_next
	xp_bar.value     = current_xp
	xp_bar.visible = PlayerStats.level < PlayerStats.MAX_LEVEL

func _on_level_changed(new_level: int) -> void:
	_sync_level_label(new_level)
	xp_bar.max_value = PlayerStats.xp_needed_this_level()
	xp_bar.value     = PlayerStats.xp_in_level()
	xp_bar.visible = PlayerStats.level < PlayerStats.MAX_LEVEL

func _on_leveled_up(new_level: int, _grants: Dictionary) -> void:
	if player == null:
		return
	# Refresh health bar ceiling — base_health grew from stat grants
	health_bar.max_value = player.base_health
	health_bar.value     = player.health
	if level_up_popup_scene == null:
		return
	var popup = level_up_popup_scene.instantiate()
	# Add to player's parent so it lives in world space, not UI space
	player.get_parent().add_child(popup)
	popup.global_position = player.global_position + Vector2(0, -48)
	popup.setup(new_level)

func _on_scene_changed(_scene_path: String, new_player: Player) -> void:
	_reconnect_player(new_player)
	_sync_bars_initial()

func _reconnect_player(new_player: Player) -> void:
	if player == new_player or new_player == null:
		return
	if player != null and is_instance_valid(player):
		if player.health_changed.is_connected(_on_health_changed):
			player.health_changed.disconnect(_on_health_changed)
		if player.stamina_changed.is_connected(_on_stamina_changed):
			player.stamina_changed.disconnect(_on_stamina_changed)
	player = new_player
	if not player.health_changed.is_connected(_on_health_changed):
		player.health_changed.connect(_on_health_changed)
	if not player.stamina_changed.is_connected(_on_stamina_changed):
		player.stamina_changed.connect(_on_stamina_changed)

func _sync_level_label(lv: int) -> void:
	if level_label:
		level_label.text = str(lv)

func _refresh_quest_tracker() -> void:
	if _quest_tracker_button == null:
		return
	var tracker_text := QuestManager.get_tracked_quest_text()
	_quest_tracker_button.visible = tracker_text != ""
	if tracker_text == "":
		_quest_tracker_button.text = ""
	elif _quest_tracker_expanded:
		_quest_tracker_button.text = "QUEST\n%s" % tracker_text
	else:
		_quest_tracker_button.text = "QUEST"

func show_pickup_toast(item_id: String, quantity: int) -> void:
	if quantity <= 0 or _pickup_toast_layer == null:
		return
	var item_data := ItemDatabase.get_item(item_id)
	var item_name: String = item_data.get("name", item_id.capitalize())
	var toast := Label.new()
	toast.text = "+%d %s" % [quantity, item_name]
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.custom_minimum_size = Vector2(260.0, 30.0)
	toast.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	toast.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	toast.add_theme_constant_override("outline_size", 3)
	toast.add_theme_font_override("font", GAME_FONT)
	toast.add_theme_font_size_override("font_size", 17)
	toast.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_pickup_toast_layer.add_child(toast)
	_active_pickup_toasts.append(toast)
	while _active_pickup_toasts.size() > max_pickup_toasts:
		var oldest: Label = _active_pickup_toasts.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var screen_position: Vector2 = _pickup_toast_origin()
	var stack_offset: Vector2 = Vector2(0.0, 30.0 * float(_active_pickup_toasts.size() - 1))
	toast.position = screen_position + stack_offset
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(toast, "modulate:a", 1.0, 0.12)
	tween.tween_property(toast, "position:y", toast.position.y - 8.0, 0.25)
	tween.set_parallel(false)
	tween.tween_interval(1.15)
	tween.set_parallel(true)
	tween.tween_property(toast, "modulate:a", 0.0, 0.75)
	tween.tween_property(toast, "position:y", toast.position.y - 20.0, 0.75)
	tween.finished.connect(func() -> void:
		_active_pickup_toasts.erase(toast)
		if is_instance_valid(toast):
			toast.queue_free(),
		CONNECT_ONE_SHOT
	)

func _build_pickup_toast_layer() -> void:
	_pickup_toast_layer = Control.new()
	_pickup_toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pickup_toast_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pickup_toast_layer)

func _build_quest_tracker() -> void:
	_quest_tracker_button = Button.new()
	_quest_tracker_button.anchor_left = 1.0
	_quest_tracker_button.anchor_right = 1.0
	_quest_tracker_button.offset_left = -300.0
	_quest_tracker_button.offset_top = 24.0
	_quest_tracker_button.offset_right = -24.0
	_quest_tracker_button.offset_bottom = 112.0
	_quest_tracker_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_quest_tracker_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_quest_tracker_button.add_theme_font_override("font", GAME_FONT)
	_quest_tracker_button.add_theme_font_size_override("font_size", 13)
	_quest_tracker_button.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	_quest_tracker_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.78))
	_quest_tracker_button.add_theme_color_override("font_pressed_color", Color(0.9, 0.76, 0.36))
	_quest_tracker_button.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	_quest_tracker_button.add_theme_constant_override("outline_size", 3)
	_quest_tracker_button.pressed.connect(_toggle_quest_tracker)
	add_child(_quest_tracker_button)

func _toggle_quest_tracker() -> void:
	_quest_tracker_expanded = not _quest_tracker_expanded
	_refresh_quest_tracker()

func _pickup_toast_origin() -> Vector2:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(22.0, viewport_size.y * 0.5)
