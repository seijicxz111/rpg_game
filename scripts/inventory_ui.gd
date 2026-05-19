## inventory_ui.gd
## Scene tree:
## InventoryUI (CanvasLayer)
##   Panel (NinePatchRect)
##     GridContainer     ← name exactly "GridContainer"
##     ToolTipLabel      ← name exactly "ToolTipLabel"
##     CloseButton       ← name exactly "CloseButton" (your X button)

extends CanvasLayer

const GAME_FONT := preload("res://assets/Icons/04B_03__.TTF")
const INVENTORY_SLOT_BUTTON := preload("res://scripts/inventory_slot_button.gd")
const ITEM_DROP_SCENE := preload("res://scenes/item_drop.tscn")

@onready var grid: GridContainer = $Panel/GridContainer
@onready var tooltip: Label = $Panel/ToolTipLabel
@onready var close_btn: Button = $Panel/CloseButton

## Match this to the visible size of one slot cell in your Inventory.png
const SLOT_SIZE: int = 50
const COLS: int = 5

var _slot_rects: Array[TextureRect] = []
var _slot_labels: Array[Label] = []
var _dragged_slot_index: int = -1
var _drag_completed: bool = false

func _ready() -> void:
	visible = false
	tooltip.add_theme_font_override("font", GAME_FONT)
	close_btn.add_theme_font_override("font", GAME_FONT)
	close_btn.pressed.connect(func(): visible = false)
	_build_grid()
	Inventory.inventory_changed.connect(_refresh)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if event.is_action("inventory") and event.is_pressed() and not event.is_echo():
		visible = !visible
		if visible:
			_refresh()
		get_viewport().set_input_as_handled()

func _build_grid() -> void:
	grid.columns = COLS
	# Clear any existing children first
	for child in grid.get_children():
		child.queue_free()
	_slot_rects.clear()
	_slot_labels.clear()

	for i in Inventory.get_slot_count():
		# Container for each slot
		var container := Panel.new()
		container.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		container.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)

		# Icon display
		var tex_rect := TextureRect.new()
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		container.add_child(tex_rect)
		_slot_rects.append(tex_rect)

		# Quantity label — pinned to bottom-right INSIDE the slot
		var qty_label := Label.new()
		qty_label.text = ""
		qty_label.add_theme_font_override("font", GAME_FONT)
		qty_label.add_theme_font_size_override("font_size", 11)
		qty_label.add_theme_color_override("font_color", Color.WHITE)
		qty_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		qty_label.add_theme_constant_override("shadow_offset_x", 1)
		qty_label.add_theme_constant_override("shadow_offset_y", 1)
		# Span the full slot so text never bleeds into the next cell
		qty_label.anchor_left   = 0.0
		qty_label.anchor_top    = 0.0
		qty_label.anchor_right  = 1.0
		qty_label.anchor_bottom = 1.0
		qty_label.offset_left   = 0
		qty_label.offset_top    = 0
		qty_label.offset_right  = -2
		qty_label.offset_bottom = -2
		qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty_label.vertical_alignment   = VERTICAL_ALIGNMENT_BOTTOM
		qty_label.clip_contents        = true
		container.add_child(qty_label)
		_slot_labels.append(qty_label)

		# Click to use, drag to rearrange, release outside slots to drop.
		var btn: Button = INVENTORY_SLOT_BUTTON.new() as Button
		btn.set("slot_index", i)
		btn.set("inventory_ui", self)
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.flat = true
		btn.add_theme_font_override("font", GAME_FONT)
		btn.pressed.connect(_on_slot_pressed.bind(i))
		btn.mouse_entered.connect(_on_slot_hovered.bind(i))
		btn.mouse_exited.connect(_on_slot_unhovered)
		container.add_child(btn)

		grid.add_child(container)

func _refresh() -> void:
	if _slot_rects.size() != Inventory.get_slot_count():
		_build_grid()
	for i in Inventory.get_slot_count():
		var slot = Inventory.slots[i]
		var tex_rect: TextureRect = _slot_rects[i]
		var qty_label: Label = _slot_labels[i]

		if slot.item_id == "":
			tex_rect.texture = null
			qty_label.text = ""
		else:
			var item_data := ItemDatabase.get_item(slot.item_id)
			if item_data.has("icon_path"):
				tex_rect.texture = load(item_data["icon_path"])
			qty_label.text = "x%d" % slot.quantity if slot.quantity > 1 else ""

func _on_slot_pressed(index: int) -> void:
	var slot = Inventory.slots[index]
	if slot.item_id == "":
		return
	var item_data := ItemDatabase.get_item(slot.item_id)
	if item_data.get("type") == "consumable":
		Inventory.use_item(index)

func _on_slot_hovered(index: int) -> void:
	var slot = Inventory.slots[index]
	if slot.item_id == "":
		tooltip.text = ""
		return
	var item_data := ItemDatabase.get_item(slot.item_id)
	tooltip.text = "%s\n%s" % [item_data.get("name", ""), item_data.get("description", "")]

func _on_slot_unhovered() -> void:
	tooltip.text = ""

func begin_slot_drag(slot_index: int) -> void:
	_dragged_slot_index = slot_index
	_drag_completed = false

func move_dragged_item(source_slot: int, target_slot: int) -> void:
	if source_slot < 0 or target_slot < 0:
		return
	_drag_completed = true
	Inventory.swap_slots(source_slot, target_slot)
	SaveManager.save_game()
	_refresh()

func finish_slot_drag(was_successful: bool) -> void:
	if _dragged_slot_index < 0:
		return
	if not was_successful and not _drag_completed:
		_drop_slot_to_world(_dragged_slot_index)
	_dragged_slot_index = -1
	_drag_completed = false

func _drop_slot_to_world(slot_index: int) -> void:
	var dropped := Inventory.take_slot(slot_index)
	if dropped.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		Inventory.add_item(str(dropped.get("item_id", "")), int(dropped.get("quantity", 0)))
		return
	var drop_node = ITEM_DROP_SCENE.instantiate()
	var world := SceneTransition.get_active_world()
	if world == null:
		Inventory.add_item(str(dropped.get("item_id", "")), int(dropped.get("quantity", 0)))
		return
	world.call_deferred("add_child", drop_node)
	drop_node.item_id = str(dropped["item_id"])
	drop_node.quantity = int(dropped["quantity"])
	drop_node.pickup_delay = 0.65
	var drop_direction := Vector2.DOWN
	if "cardinal_direction" in player and player.cardinal_direction != Vector2.ZERO:
		drop_direction = player.cardinal_direction
	drop_node.set_drop_global_position(player.global_position + drop_direction.normalized() * 46.0)
	drop_node.persist_in_current_room()
	SaveManager.save_game()
	_refresh()
