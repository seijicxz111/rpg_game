class_name Chest
extends Area2D

const ITEM_DROP_SCENE := preload("res://scenes/item_drop.tscn")

@export var persistent_id: String = ""
@export var prompt_text: String = "Open"
@export var loot_items: Array[String] = []
@export var loot_quantities: Array[int] = []
@export var gold_amount: int = 0
@export var drop_burst_radius: float = 34.0
@export var drop_burst_height: float = 18.0
@export var chest_disappear_delay: float = 0.22

@onready var closed_sprite: Sprite2D = $ClosedSprite
@onready var opened_sprite: Sprite2D = $OpenedSprite
@onready var prompt_label: Label = $PromptLabel
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _player: Player = null
var _is_opened: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	prompt_label.text = prompt_text
	prompt_label.visible = false
	closed_sprite.visible = true
	opened_sprite.visible = false
	if SaveManager.is_room_interactable_used(self):
		queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if _player == null or _is_opened:
		return
	if event.is_action_pressed("interact"):
		_open()
		get_viewport().set_input_as_handled()

func _on_body_entered(body: Node2D) -> void:
	if body is Player and not _is_opened:
		_player = body
		prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_player = null
		prompt_label.visible = false

func _open() -> void:
	if _is_opened:
		return
	_is_opened = true
	prompt_label.visible = false
	collision_shape.set_deferred("disabled", true)
	closed_sprite.visible = false
	opened_sprite.visible = true
	_spawn_loot_drops()
	SaveManager.mark_room_interactable_used(self)
	SaveManager.save_game()
	get_tree().create_timer(chest_disappear_delay).timeout.connect(queue_free, CONNECT_ONE_SHOT)

func _spawn_loot_drops() -> void:
	var drop_payloads: Array[Dictionary] = []
	for i in loot_items.size():
		var item_id := loot_items[i]
		if item_id == "":
			continue
		var quantity := 1
		if i < loot_quantities.size():
			quantity = maxi(loot_quantities[i], 1)
		drop_payloads.append({
			"item_id": item_id,
			"quantity": quantity,
		})
	if gold_amount > 0:
		drop_payloads.append({
			"item_id": "gold",
			"quantity": gold_amount,
		})
	if drop_payloads.is_empty():
		return
	var world := SceneTransition.get_active_world()
	if world == null:
		return
	var count := drop_payloads.size()
	for i in count:
		var drop = ITEM_DROP_SCENE.instantiate()
		var payload := drop_payloads[i]
		drop.item_id = str(payload["item_id"])
		drop.quantity = int(payload["quantity"])
		drop.pickup_delay = 0.65
		world.add_child(drop)
		var angle := -PI / 2.0 + (TAU * float(i) / float(maxi(count, 1)))
		var final_position := global_position + Vector2.RIGHT.rotated(angle) * drop_burst_radius
		drop.set_drop_global_position(global_position)
		drop.persist_in_current_room(final_position)
		var tween := drop.create_tween()
		var apex := global_position.lerp(final_position, 0.5) + Vector2(0.0, -drop_burst_height)
		tween.tween_property(drop, "global_position", apex, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(drop, "global_position", final_position, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.finished.connect(
			func() -> void:
				if is_instance_valid(drop):
					drop.set_drop_global_position(drop.global_position),
			CONNECT_ONE_SHOT
		)
