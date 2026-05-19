class_name QuestGiver extends Area2D

@export var prompt_text: String = "Press E"
@export var speaker_name: String = "Scout"
@export var quest_id: String = "clear_slimes"

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_label: Label = $PromptLabel

var _player: Player = null
var _is_dialogue_open: bool = false
var _pending_start_quest: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_validate_sprite_frames()
	if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
	prompt_label.text = prompt_text
	prompt_label.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _is_dialogue_open:
		return
	if event.is_action_pressed("interact"):
		_start_dialogue()
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player = body
		prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		prompt_label.visible = false
		if _is_dialogue_open:
			var dialogue_ui := get_tree().get_first_node_in_group("dialogue_ui")
			if dialogue_ui != null and dialogue_ui.has_method("close_dialogue"):
				dialogue_ui.close_dialogue(false)

func _start_dialogue() -> void:
	var dialogue_ui := get_tree().get_first_node_in_group("dialogue_ui")
	if dialogue_ui == null or not dialogue_ui.has_method("start_dialogue"):
		return
	_pending_start_quest = false
	var lines := _dialogue_lines_for_state()
	if lines.is_empty():
		return
	_is_dialogue_open = true
	dialogue_ui.dialogue_finished.connect(_on_dialogue_finished, CONNECT_ONE_SHOT)
	dialogue_ui.start_dialogue(lines, speaker_name)

func _dialogue_lines_for_state() -> Array[String]:
	if QuestManager.is_quest_completed(quest_id):
		return [
			"The camp is quieter now.",
			"Good work clearing those slimes.",
		]
	if QuestManager.is_quest_active(quest_id):
		var progress := QuestManager.get_quest_progress_text(quest_id)
		return [
			"Those slimes are still blocking the path.",
			"Progress: %s" % progress,
		]
	_pending_start_quest = true
	return [
		"Slimes are spreading near the camp.",
		"Clear out three of them and I will mark the path safe.",
	]

func _on_dialogue_finished(completed: bool) -> void:
	_is_dialogue_open = false
	if completed and _pending_start_quest:
		QuestManager.start_quest(quest_id)
		SaveManager.save_game()
	_pending_start_quest = false

func _validate_sprite_frames() -> void:
	if anim_sprite.sprite_frames == null:
		push_error("[QuestGiver] AnimatedSprite2D is missing SpriteFrames.")
		return
	if not anim_sprite.sprite_frames.has_animation("idle"):
		push_error("[QuestGiver] SpriteFrames is missing required animation 'idle'.")
