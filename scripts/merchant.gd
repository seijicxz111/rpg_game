class_name Merchant extends Area2D

signal shop_open(merchant: Merchant)

@export var prompt_text: String = "Press E"
@export var stock: Array[String] = ["health_potion", "stamina_potion"]
@export var speaker_name: String = "Merchant"
@export_multiline var greeting: String = "Need supplies? Take a look."

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_label: Label = $PromptLabel

var _player: Player = null
var _is_shop_open: bool = false
var _is_dialogue_open: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_validate_sprite_frames()
	_play_animation("idle")
	prompt_label.text = prompt_text
	prompt_label.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if _player == null:
		return
	if _is_dialogue_open:
		return
	if event.is_action_pressed("interact"):
		_start_interaction()
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player = body
		prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		prompt_label.visible = false
		if _is_shop_open:
			var shop_ui := get_tree().get_first_node_in_group("shop_ui")
			if shop_ui != null and shop_ui.has_method("close_shop"):
				shop_ui.close_shop()
		elif _is_dialogue_open:
			var dialogue_ui := get_tree().get_first_node_in_group("dialogue_ui")
			if dialogue_ui != null and dialogue_ui.has_method("close_dialogue"):
				dialogue_ui.close_dialogue(false)
		else:
			_close_visual()

func _start_interaction() -> void:
	if _player == null or _is_shop_open or _is_dialogue_open:
		return
	var dialogue_ui := get_tree().get_first_node_in_group("dialogue_ui")
	if dialogue_ui == null or not dialogue_ui.has_method("start_dialogue") or greeting.strip_edges() == "":
		_open_shop()
		return
	_is_dialogue_open = true
	dialogue_ui.dialogue_finished.connect(_on_dialogue_finished, CONNECT_ONE_SHOT)
	dialogue_ui.start_dialogue([greeting], speaker_name)

func _on_dialogue_finished(completed: bool) -> void:
	_is_dialogue_open = false
	if completed and _player != null:
		_open_shop()

func _open_shop() -> void:
	if _player == null:
		return
	if _is_shop_open:
		return
	_is_shop_open = true
	_play_animation("open_shop")
	shop_open.emit(self)
	var shop_ui := get_tree().get_first_node_in_group("shop_ui")
	if shop_ui != null and shop_ui.has_method("open_shop"):
		shop_ui.open_shop(self)

func notify_shop_closed() -> void:
	_is_shop_open = false
	_close_visual()

func _close_visual() -> void:
	_play_animation("idle")

func _validate_sprite_frames() -> void:
	if anim_sprite.sprite_frames == null:
		push_error("[Merchant] AnimatedSprite2D is missing SpriteFrames.")
		return
	for anim_name in ["idle", "open_shop"]:
		if not anim_sprite.sprite_frames.has_animation(anim_name):
			push_error("[Merchant] SpriteFrames is missing required animation '%s'." % anim_name)

func _play_animation(anim_name: String) -> void:
	if anim_sprite.sprite_frames == null:
		return
	if not anim_sprite.sprite_frames.has_animation(anim_name):
		push_warning("[Merchant] Missing animation '%s'." % anim_name)
		return
	anim_sprite.play(anim_name)
