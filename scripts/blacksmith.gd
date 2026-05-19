class_name Blacksmith extends Area2D

signal blacksmith_opened(blacksmith: Blacksmith)

@export var prompt_text: String = "Press E"
@export var speaker_name: String = "Blacksmith"
@export_multiline var greeting: String = "I can strengthen that blade if you bring enough materials."

@onready var prompt_label: Label = $PromptLabel
@onready var station_visual: Node2D = $StationVisual
@onready var spark_particles: GPUParticles2D = $StationVisual/SparkParticles
@onready var hammer_visual: Node2D = $StationVisual/HammerVisual
@onready var upgrade_audio: AudioStreamPlayer2D = get_node_or_null("UpgradeAudio") as AudioStreamPlayer2D

var _player: Player = null
var _is_ui_open: bool = false
var _is_dialogue_open: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt_label.text = prompt_text
	prompt_label.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _is_dialogue_open:
		return
	if event.is_action_pressed("interact"):
		_start_interaction()
		get_viewport().set_input_as_handled()

func notify_blacksmith_closed() -> void:
	_is_ui_open = false
	_set_visual_active(false)

func play_upgrade_feedback() -> void:
	_set_visual_active(true)
	_play_hammer_strike()
	if upgrade_audio != null and upgrade_audio.stream != null:
		upgrade_audio.play()
	if spark_particles != null:
		spark_particles.restart()
		spark_particles.emitting = true

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player = body
		prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body != _player:
		return
	_player = null
	prompt_label.visible = false
	if _is_ui_open:
		var blacksmith_ui := get_tree().get_first_node_in_group("blacksmith_ui")
		if blacksmith_ui != null and blacksmith_ui.has_method("close_blacksmith"):
			blacksmith_ui.close_blacksmith()
	elif _is_dialogue_open:
		var dialogue_ui := get_tree().get_first_node_in_group("dialogue_ui")
		if dialogue_ui != null and dialogue_ui.has_method("close_dialogue"):
			dialogue_ui.close_dialogue(false)
	else:
		_set_visual_active(false)

func _start_interaction() -> void:
	if _player == null or _is_ui_open or _is_dialogue_open:
		return
	var dialogue_ui := get_tree().get_first_node_in_group("dialogue_ui")
	if dialogue_ui == null or not dialogue_ui.has_method("start_dialogue") or greeting.strip_edges() == "":
		_open_blacksmith()
		return
	_is_dialogue_open = true
	dialogue_ui.dialogue_finished.connect(_on_dialogue_finished, CONNECT_ONE_SHOT)
	dialogue_ui.start_dialogue([greeting], speaker_name)

func _on_dialogue_finished(completed: bool) -> void:
	_is_dialogue_open = false
	if completed and _player != null:
		_open_blacksmith()

func _open_blacksmith() -> void:
	if _player == null or _is_ui_open:
		return
	_is_ui_open = true
	_set_visual_active(true)
	blacksmith_opened.emit(self)
	var blacksmith_ui := get_tree().get_first_node_in_group("blacksmith_ui")
	if blacksmith_ui != null and blacksmith_ui.has_method("open_blacksmith"):
		blacksmith_ui.open_blacksmith(self)

func _set_visual_active(active: bool) -> void:
	if station_visual == null:
		return
	var tw := create_tween()
	tw.tween_property(station_visual, "scale", Vector2(1.08, 0.94) if active else Vector2.ONE, 0.08)
	tw.tween_property(station_visual, "scale", Vector2.ONE, 0.08)

func _play_hammer_strike() -> void:
	if hammer_visual == null:
		return
	hammer_visual.visible = true
	hammer_visual.rotation_degrees = -42.0
	hammer_visual.position = Vector2(28, -18)
	var tw := create_tween()
	tw.tween_property(hammer_visual, "rotation_degrees", 16.0, 0.07)
	tw.parallel().tween_property(hammer_visual, "position", Vector2(18, -4), 0.07)
	tw.tween_property(hammer_visual, "rotation_degrees", -28.0, 0.11)
	tw.parallel().tween_property(hammer_visual, "position", Vector2(28, -18), 0.11)
	tw.tween_callback(_hide_hammer_visual)

func _hide_hammer_visual() -> void:
	if hammer_visual != null:
		hammer_visual.visible = false
