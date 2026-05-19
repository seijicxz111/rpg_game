## Inventory.gd
## Autoload as "Inventory" in Project > Project Settings > Autoload

extends Node

signal inventory_changed
signal gold_changed(new_gold: int)
signal item_added(item_id: String, quantity: int)

const DEFAULT_SLOT_COUNT: int = 20

@export var slot_count: int = DEFAULT_SLOT_COUNT

## Use typed inner class instead of raw Dictionary — fixes all type inference errors
class Slot:
	var item_id: String = ""
	var quantity: int = 0

var slots: Array[Slot] = []
var gold: int = 0

func _ready() -> void:
	_init_slots()

func _init_slots() -> void:
	slots.clear()
	for i in slot_count:
		slots.append(Slot.new())

func get_slot_count() -> int:
	return slots.size()

func set_slot_count(value: int) -> void:
	var new_count := maxi(value, 1)
	if new_count == slot_count:
		return
	slot_count = new_count
	while slots.size() < slot_count:
		slots.append(Slot.new())
	while slots.size() > slot_count:
		var removed_slot: Slot = slots.pop_back()
		if removed_slot.item_id != "" and removed_slot.quantity > 0:
			push_warning("Inventory: shrinking slots discarded '%s' x%d" % [removed_slot.item_id, removed_slot.quantity])
	inventory_changed.emit()

func get_save_data() -> Dictionary:
	var slot_data: Array = []
	for slot in slots:
		slot_data.append({
			"item_id": slot.item_id,
			"quantity": slot.quantity,
		})
	return {
		"slot_count": slot_count,
		"slots": slot_data,
		"gold": gold,
	}

func apply_save_data(data: Dictionary) -> void:
	slot_count = maxi(int(data.get("slot_count", DEFAULT_SLOT_COUNT)), 1)
	_init_slots()
	var slot_data: Array = data.get("slots", [])
	for i in mini(slot_data.size(), slots.size()):
		var saved_slot = slot_data[i]
		if not (saved_slot is Dictionary):
			continue
		var item_id := str(saved_slot.get("item_id", ""))
		var quantity := maxi(int(saved_slot.get("quantity", 0)), 0)
		if item_id == "" or quantity <= 0:
			continue
		slots[i].item_id = item_id
		slots[i].quantity = quantity
	set_gold(int(data.get("gold", 0)))
	inventory_changed.emit()

## Add item by ID. Returns leftover quantity (0 = fully added).
func add_item(item_id: String, quantity: int = 1) -> int:
	var requested_quantity := quantity
	var item_data := ItemDatabase.get_item(item_id)
	if item_data.is_empty():
		push_warning("Inventory: unknown item id '%s'" % item_id)
		return quantity

	var max_stack: int = item_data.get("max_stack", 99)

	# First pass: top up existing stacks
	for slot in slots:
		if quantity <= 0:
			break
		if slot.item_id == item_id and slot.quantity < max_stack:
			var space: int = max_stack - slot.quantity
			var to_add: int = mini(space, quantity)
			slot.quantity += to_add
			quantity -= to_add

	# Second pass: fill empty slots
	for slot in slots:
		if quantity <= 0:
			break
		if slot.item_id == "":
			var to_add: int = mini(max_stack, quantity)
			slot.item_id = item_id
			slot.quantity = to_add
			quantity -= to_add

	inventory_changed.emit()
	var added_quantity := requested_quantity - quantity
	if added_quantity > 0:
		item_added.emit(item_id, added_quantity)
	return quantity

func can_add_item(item_id: String, quantity: int = 1) -> bool:
	var item_data := ItemDatabase.get_item(item_id)
	if item_data.is_empty() or quantity <= 0:
		return false
	var remaining := quantity
	var max_stack: int = item_data.get("max_stack", 99)
	for slot in slots:
		if slot.item_id == item_id and slot.quantity < max_stack:
			remaining -= mini(max_stack - slot.quantity, remaining)
			if remaining <= 0:
				return true
	for slot in slots:
		if slot.item_id == "":
			remaining -= mini(max_stack, remaining)
			if remaining <= 0:
				return true
	return false

func swap_slots(from_index: int, to_index: int) -> void:
	if from_index < 0 or from_index >= slots.size():
		return
	if to_index < 0 or to_index >= slots.size():
		return
	if from_index == to_index:
		return
	var from_slot: Slot = slots[from_index]
	var to_slot: Slot = slots[to_index]
	slots[from_index] = to_slot
	slots[to_index] = from_slot
	inventory_changed.emit()

func take_slot(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= slots.size():
		return {}
	var slot: Slot = slots[slot_index]
	if slot.item_id == "" or slot.quantity <= 0:
		return {}
	var data := {
		"item_id": slot.item_id,
		"quantity": slot.quantity,
	}
	slot.item_id = ""
	slot.quantity = 0
	inventory_changed.emit()
	return data

## Remove item by ID. Returns true if successful.
func remove_item(item_id: String, quantity: int = 1) -> bool:
	if count_item(item_id) < quantity:
		return false
	for slot in slots:
		if quantity <= 0:
			break
		if slot.item_id == item_id:
			var to_remove: int = mini(slot.quantity, quantity)
			slot.quantity -= to_remove
			quantity -= to_remove
			if slot.quantity == 0:
				slot.item_id = ""
	inventory_changed.emit()
	return true

## Count total quantity of an item across all slots.
func count_item(item_id: String) -> int:
	var total: int = 0
	for slot in slots:
		if slot.item_id == item_id:
			total += slot.quantity
	return total

func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	gold_changed.emit(gold)

func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true

func set_gold(amount: int) -> void:
	gold = maxi(amount, 0)
	gold_changed.emit(gold)

## Use a consumable from a slot index.
func use_item(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= slots.size():
		return
	var slot: Slot = slots[slot_index]
	if slot.item_id == "":
		return
	var item_data := ItemDatabase.get_item(slot.item_id)
	if item_data.get("type") != "consumable":
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if bool(player.get("is_dead")):
		return
	if item_data.has("effect_hp"):
		player.health = mini(player.health + int(item_data["effect_hp"]), player.base_health)
		player.health_changed.emit(player.health)
	if item_data.has("effect_stamina") and player.get("stamina") != null:
		player.stamina = minf(player.stamina + float(item_data["effect_stamina"]), player.max_stamina)
		player.stamina_changed.emit(player.stamina)
	remove_item(slot.item_id, 1)
