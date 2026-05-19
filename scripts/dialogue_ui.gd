class_name DialogueUI extends CanvasLayer

signal dialogue_finished(completed: bool)

const GAME_FONT := preload("res://assets/Icons/04B_03__.TTF")

@export var type_speed: float = 42.0

var _panel: Panel
var _speaker_label: Label
var _body_label: Label
var _prompt_label: Label
var _lines: Array[Dictionary] = []
var _line_index: int = 0
var _visible_characters: float = 0.0
var _is_typing: bool = false
var _current_text: String = ""

func _ready() -> void:
	add_to_group("dialogue_ui")
	_build_ui()
	visible = false

func _process(delta: float) -> void:
	if not visible or not _is_typing:
		return
	_visible_characters += type_speed * delta
	_body_label.visible_characters = mini(floori(_visible_characters), _current_text.length())
	if _body_label.visible_characters >= _current_text.length():
		_finish_typing()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("attack"):
		if _is_typing:
			_finish_typing()
		else:
			_advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close_dialogue()
		get_viewport().set_input_as_handled()

func start_dialogue(lines: Array, default_speaker: String = "") -> void:
	_lines = _normalize_lines(lines, default_speaker)
	if _lines.is_empty():
		dialogue_finished.emit(true)
		return
	_line_index = 0
	visible = true
	_show_current_line()

func close_dialogue(completed: bool = false) -> void:
	if not visible:
		return
	visible = false
	_is_typing = false
	_lines.clear()
	dialogue_finished.emit(completed)

func _show_current_line() -> void:
	var line := _lines[_line_index]
	var speaker: String = line.get("speaker", "")
	_current_text = line.get("text", "")
	_speaker_label.text = speaker
	_speaker_label.visible = speaker != ""
	_body_label.text = _current_text
	_body_label.visible_characters = 0
	_prompt_label.visible = false
	_visible_characters = 0.0
	_is_typing = true

func _finish_typing() -> void:
	_is_typing = false
	_body_label.visible_characters = -1
	_prompt_label.visible = true

func _advance() -> void:
	_line_index += 1
	if _line_index >= _lines.size():
		close_dialogue(true)
		return
	_show_current_line()

func _normalize_lines(lines: Array, default_speaker: String) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	for entry in lines:
		if entry is Dictionary:
			var text := str(entry.get("text", ""))
			if text == "":
				continue
			normalized.append({
				"speaker": str(entry.get("speaker", default_speaker)),
				"text": text,
			})
		else:
			var text := str(entry)
			if text == "":
				continue
			normalized.append({
				"speaker": default_speaker,
				"text": text,
			})
	return normalized

func _build_ui() -> void:
	_panel = Panel.new()
	_panel.offset_left = 140.0
	_panel.offset_top = 438.0
	_panel.offset_right = 1140.0
	_panel.offset_bottom = 610.0
	add_child(_panel)

	_speaker_label = Label.new()
	_speaker_label.offset_left = 20.0
	_speaker_label.offset_top = 14.0
	_speaker_label.offset_right = 360.0
	_speaker_label.offset_bottom = 42.0
	_apply_game_font(_speaker_label, 16)
	_speaker_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
	_panel.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.offset_left = 20.0
	_body_label.offset_top = 52.0
	_body_label.offset_right = 970.0
	_body_label.offset_bottom = 128.0
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_game_font(_body_label, 18)
	_body_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9))
	_panel.add_child(_body_label)

	_prompt_label = Label.new()
	_prompt_label.text = "E"
	_prompt_label.offset_left = 930.0
	_prompt_label.offset_top = 132.0
	_prompt_label.offset_right = 980.0
	_prompt_label.offset_bottom = 158.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_game_font(_prompt_label, 14)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
	_panel.add_child(_prompt_label)

func _apply_game_font(control: Control, font_size: int) -> void:
	control.add_theme_font_override("font", GAME_FONT)
	control.add_theme_font_size_override("font_size", font_size)
	control.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	control.add_theme_constant_override("outline_size", 3)
