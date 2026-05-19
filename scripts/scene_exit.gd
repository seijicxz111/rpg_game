class_name SceneExit
extends Area2D

@export_file("*.tscn") var target_scene_path: String = ""
@export var target_entry_id: String = ""
@export var prompt_text: String = "Enter"

var _player: Player = null

@onready var prompt_label: Label = $PromptLabel

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt_label.text = prompt_text
	prompt_label.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or target_scene_path == "":
		return
	if event.is_action_pressed("interact"):
		SceneTransition.transition_to_scene(target_scene_path, target_entry_id)
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player = body
		prompt_label.text = prompt_text
		prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		prompt_label.visible = false
