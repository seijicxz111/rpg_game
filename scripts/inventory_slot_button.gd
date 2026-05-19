class_name InventorySlotButton extends Button

var slot_index: int = -1
var inventory_ui: Node = null

func _get_drag_data(_at_position: Vector2) -> Variant:
	if inventory_ui == null or slot_index < 0:
		return null
	if slot_index >= Inventory.slots.size():
		return null
	var slot = Inventory.slots[slot_index]
	if slot.item_id == "":
		return null
	if inventory_ui.has_method("begin_slot_drag"):
		inventory_ui.begin_slot_drag(slot_index)
	set_drag_preview(_make_drag_preview(slot.item_id, slot.quantity))
	return {
		"type": "inventory_slot",
		"source_slot": slot_index,
	}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", "") == "inventory_slot" and int(data.get("source_slot", -1)) != slot_index

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if inventory_ui == null:
		return
	var source_slot := int(data.get("source_slot", -1))
	if inventory_ui.has_method("move_dragged_item"):
		inventory_ui.move_dragged_item(source_slot, slot_index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and inventory_ui != null and inventory_ui.has_method("finish_slot_drag"):
		inventory_ui.finish_slot_drag(get_viewport().gui_is_drag_successful())

func _make_drag_preview(item_id: String, quantity: int) -> Control:
	var preview := Panel.new()
	preview.custom_minimum_size = Vector2(44.0, 44.0)
	var icon_rect := TextureRect.new()
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var item_data := ItemDatabase.get_item(item_id)
	if item_data.has("icon_path"):
		icon_rect.texture = load(item_data["icon_path"])
	preview.add_child(icon_rect)
	if quantity > 1:
		var qty_label := Label.new()
		qty_label.text = "x%d" % quantity
		qty_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		qty_label.add_theme_font_override("font", preload("res://assets/Icons/04B_03__.TTF"))
		qty_label.add_theme_font_size_override("font_size", 10)
		qty_label.add_theme_color_override("font_color", Color.WHITE)
		qty_label.add_theme_color_override("font_outline_color", Color.BLACK)
		qty_label.add_theme_constant_override("outline_size", 2)
		preview.add_child(qty_label)
	return preview
