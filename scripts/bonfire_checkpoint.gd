class_name BonfireCheckpoint extends Area2D

@export var checkpoint_id: String = ""
@export var prompt_text: String = "Press E"
@export var active_prompt_text: String = "Rest"
@export var respawn_offset: Vector2 = Vector2(0, 32)

var _player: Player = null
var _message_timer: SceneTreeTimer = null
var _is_activated: bool = false

@onready var base_sprite: Sprite2D = $Sprite2D
@onready var fire: AnimatedSprite2D = $Fire
@onready var smoke: AnimatedSprite2D = $Smoke
@onready var prompt_label: Label = $PromptLabel

func _ready() -> void:
	if checkpoint_id == "":
		checkpoint_id = _make_default_checkpoint_id()
	_is_activated = bool(SaveManager.get_world_flag(_activation_flag(), false))
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_apply_visual_state()
	_update_prompt_text()
	prompt_label.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _player == null:
		return
	if event.is_action_pressed("interact"):
		_activate_checkpoint()
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player = body
		_update_prompt_text()
		prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		prompt_label.visible = false

func _activate_checkpoint() -> void:
	if _player == null or _player.is_dead:
		return
	_is_activated = true
	_player.heal_to_full()
	SaveManager.set_respawn_point(global_position + respawn_offset, checkpoint_id)
	SaveManager.save_game()
	_apply_visual_state()
	prompt_label.text = "Restored"
	prompt_label.visible = true
	_message_timer = get_tree().create_timer(1.2)
	_message_timer.timeout.connect(_restore_prompt, CONNECT_ONE_SHOT)

func _restore_prompt() -> void:
	if _player != null:
		_update_prompt_text()
		prompt_label.visible = true

func _update_prompt_text() -> void:
	prompt_label.text = active_prompt_text if _is_activated else prompt_text

func _apply_visual_state() -> void:
	var is_current := SaveManager.get_active_checkpoint_id() == checkpoint_id
	fire.visible = _is_activated
	smoke.visible = _is_activated
	base_sprite.modulate = Color.WHITE if _is_activated else Color(0.58, 0.58, 0.58, 1.0)
	fire.modulate = Color(1.25, 1.08, 0.82, 1.0) if is_current else Color.WHITE
	smoke.modulate = Color(1, 1, 1, 0.72)

func _activation_flag() -> String:
	return "checkpoint:%s:activated" % checkpoint_id

func _make_default_checkpoint_id() -> String:
	return str(get_path()).replace("/", "_").replace(":", "_")
