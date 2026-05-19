extends Area2D

@onready var sprite: Sprite2D = $Sprite2D

@export var item_id: String = ""
@export var quantity: int = 1
@export var pickup_delay: float = 0.10
@export var bob_height: float = 2.0
@export var bob_speed: float = 3.0
@export var persistent_drop_id: String = ""

var _can_pickup: bool = false
var _start_y: float = 0.0
var _time: float = 0.0
var _has_custom_start_y: bool = false

func persist_in_current_room(saved_position: Variant = null) -> void:
	SaveManager.register_room_drop(self, saved_position)

func set_drop_global_position(drop_position: Vector2) -> void:
	global_position = drop_position
	_start_y = position.y
	_time = 0.0
	_has_custom_start_y = true

func _ready() -> void:
	if not _has_custom_start_y:
		_start_y = position.y

	# Load icon
	if item_id == "gold":
		sprite.texture = _make_gold_texture()
	else:
		var item_data := ItemDatabase.get_item(item_id)
		if not item_data.is_empty() and item_data.has("icon_path"):
			var tex = load(item_data["icon_path"])
			if tex:
				sprite.texture = tex

	# Pickup delay — avoid lambda timer bug, use a simple timer node
	var timer := Timer.new()
	timer.wait_time = pickup_delay
	timer.one_shot = true
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(func(): _can_pickup = true)

func _make_gold_texture() -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var center := Vector2(7.5, 7.5)
	for y in 16:
		for x in 16:
			var distance := Vector2(x, y).distance_to(center)
			if distance <= 6.5:
				var color := Color(1.0, 0.72, 0.12, 1.0)
				if distance > 5.2:
					color = Color(0.72, 0.42, 0.06, 1.0)
				elif x < 6 and y < 6:
					color = Color(1.0, 0.93, 0.35, 1.0)
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)

func _process(delta: float) -> void:
	_time += delta
	position.y = _start_y + sin(_time * bob_speed) * bob_height

	# Poll overlap every frame — more reliable than body_entered signal
	if not _can_pickup:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			if item_id == "gold":
				Inventory.add_gold(quantity)
				_show_pickup_toast(item_id, quantity)
			else:
				if not Inventory.can_add_item(item_id, quantity):
					return
				var leftover := Inventory.add_item(item_id, quantity)
				var picked_up := quantity - leftover
				if picked_up <= 0:
					return
				_show_pickup_toast(item_id, picked_up)
			SaveManager.unregister_room_drop(self)
			SaveManager.save_game()
			queue_free()
			return

func _show_pickup_toast(picked_item_id: String, picked_quantity: int) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_pickup_toast"):
		hud.show_pickup_toast(picked_item_id, picked_quantity)
