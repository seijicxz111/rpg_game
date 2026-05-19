class_name QuestLogUI extends CanvasLayer

const GAME_FONT := preload("res://assets/Icons/04B_03__.TTF")

var _panel: Panel
var _title_label: Label
var _list: ItemList
var _details_label: Label
var _close_button: Button
var _entries: Array[Dictionary] = []

func _ready() -> void:
	add_to_group("quest_log_ui")
	_build_ui()
	visible = false
	QuestManager.quest_started.connect(func(_quest_id: String) -> void: _refresh())
	QuestManager.quest_progressed.connect(func(_quest_id: String, _current: int, _required: int) -> void: _refresh())
	QuestManager.quest_completed.connect(func(_quest_id: String) -> void: _refresh())
	QuestManager.active_quest_changed.connect(func(_quest_id: String) -> void: _refresh())

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quest_log"):
		visible = not visible
		if visible:
			_refresh()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		visible = false
		get_viewport().set_input_as_handled()

func _refresh() -> void:
	if _list == null:
		return
	_entries = QuestManager.get_quest_log_entries()
	_list.clear()
	for entry in _entries:
		var marker := "*" if bool(entry.get("tracked", false)) else " "
		_list.add_item("%s %s [%s]" % [marker, entry.get("title", ""), entry.get("status", "")])
	if _entries.is_empty():
		_details_label.text = "No quests accepted."
		return
	if _list.get_selected_items().is_empty():
		_list.select(0)
	_show_details(0)

func _on_item_selected(index: int) -> void:
	_show_details(index)

func _show_details(index: int) -> void:
	if index < 0 or index >= _entries.size():
		_details_label.text = ""
		return
	var entry := _entries[index]
	_details_label.text = "%s\n\n%s\n\nProgress: %s\nRewards: %dg / %d XP" % [
		entry.get("title", ""),
		entry.get("description", ""),
		entry.get("progress", ""),
		int(entry.get("reward_gold", 0)),
		int(entry.get("reward_xp", 0)),
	]

func _build_ui() -> void:
	_panel = Panel.new()
	_panel.offset_left = 306.0
	_panel.offset_top = 116.0
	_panel.offset_right = 974.0
	_panel.offset_bottom = 548.0
	add_child(_panel)

	_title_label = Label.new()
	_title_label.text = "Quest Log"
	_title_label.offset_left = 18.0
	_title_label.offset_top = 14.0
	_title_label.offset_right = 280.0
	_title_label.offset_bottom = 44.0
	_apply_font(_title_label, 18)
	_panel.add_child(_title_label)

	_close_button = Button.new()
	_close_button.text = "X"
	_close_button.offset_left = 612.0
	_close_button.offset_top = 12.0
	_close_button.offset_right = 652.0
	_close_button.offset_bottom = 44.0
	_apply_font(_close_button, 14)
	_close_button.pressed.connect(func() -> void: visible = false)
	_panel.add_child(_close_button)

	_list = ItemList.new()
	_list.offset_left = 18.0
	_list.offset_top = 58.0
	_list.offset_right = 304.0
	_list.offset_bottom = 404.0
	_list.select_mode = ItemList.SELECT_SINGLE
	_apply_font(_list, 12)
	_list.item_selected.connect(_on_item_selected)
	_panel.add_child(_list)

	_details_label = Label.new()
	_details_label.offset_left = 326.0
	_details_label.offset_top = 58.0
	_details_label.offset_right = 650.0
	_details_label.offset_bottom = 404.0
	_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_details_label, 14)
	_panel.add_child(_details_label)

func _apply_font(control: Control, size: int) -> void:
	control.add_theme_font_override("font", GAME_FONT)
	control.add_theme_font_size_override("font_size", size)
	control.add_theme_color_override("font_outline_color", Color.BLACK)
	control.add_theme_constant_override("outline_size", 3)
