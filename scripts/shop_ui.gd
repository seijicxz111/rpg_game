class_name ShopUI extends CanvasLayer

signal shop_closed

const SHOP_TEXTURE := preload("res://assets/Icons/shop.png")
const SELL_TEXTURE := preload("res://assets/Icons/sell.png")
const BASE_SIZE := Vector2(371, 241)
const MAX_UI_SCALE := 3.0
const VISIBLE_ROW_COUNT := 5

enum ShopMode { BUY, SELL }

var _merchant: Node = null
var _mode: int = ShopMode.BUY
var _buy_items: Array[String] = []
var _entries: Array[Dictionary] = []
var _selected_index: int = 0
var _list_offset: int = 0
var _animating_transaction: bool = false

@onready var root: Control = $Root
@onready var background: TextureRect = $Root/Background
@onready var merchant_anim: AnimatedSprite2D = $Root/MerchantWindow/MerchantAnim
@onready var gold_label: Label = $Root/PlayerInfo/GoldLabel
@onready var inventory_label: Label = $Root/PlayerInfo/InventoryLabel
@onready var feedback_label: Label = $Root/PlayerInfo/FeedbackLabel
@onready var detail_icon: TextureRect = $Root/ItemDetails/Icon
@onready var detail_name_label: Label = $Root/ItemDetails/NameLabel
@onready var detail_type_label: Label = $Root/ItemDetails/TypeLabel
@onready var detail_description_label: Label = $Root/ItemDetails/DescriptionLabel
@onready var detail_stat_label: Label = $Root/ItemDetails/StatLabel
@onready var primary_button: Button = $Root/Buttons/PrimaryButton
@onready var buy_mode_button: Button = $Root/Buttons/BuyModeButton
@onready var sell_all_button: Button = $Root/Buttons/SellAllButton
@onready var tertiary_button: Button = $Root/Buttons/TertiaryButton

var _row_nodes: Array[Dictionary] = []

func _ready() -> void:
	add_to_group("shop_ui")
	_cache_row_nodes()
	visible = false
	merchant_anim.visible = false
	primary_button.pressed.connect(_on_primary_pressed)
	buy_mode_button.pressed.connect(_on_buy_mode_button_pressed)
	sell_all_button.pressed.connect(_on_sell_all_button_pressed)
	tertiary_button.pressed.connect(_on_tertiary_pressed)
	Inventory.inventory_changed.connect(_refresh)
	Inventory.gold_changed.connect(func(_new_gold: int) -> void: _refresh())
	get_viewport().size_changed.connect(_position_root)
	_position_root()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("inventory") or event.is_action_pressed("ui_cancel"):
		close_shop()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_up"):
		_move_selection(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_down"):
		_move_selection(1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		_activate_primary_selection()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_left"):
		_activate_secondary_action()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_right"):
		_activate_tertiary_action()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_list(-1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_list(1)
			get_viewport().set_input_as_handled()

func open_shop(merchant: Node) -> void:
	_merchant = merchant
	_buy_items = _valid_stock_from(merchant)
	_mode = ShopMode.BUY
	_selected_index = 0
	_list_offset = 0
	_animating_transaction = false
	feedback_label.text = ""
	merchant_anim.visible = false
	_position_root()
	visible = true
	_refresh()

func close_shop() -> void:
	if not visible:
		return
	_animating_transaction = false
	merchant_anim.visible = false
	visible = false
	if _merchant != null and _merchant.has_method("notify_shop_closed"):
		_merchant.notify_shop_closed()
	_merchant = null
	shop_closed.emit()

func _cache_row_nodes() -> void:
	_row_nodes.clear()
	for i in VISIBLE_ROW_COUNT:
		var row := $Root/ItemsList.get_node("Row%d" % (i + 1))
		_row_nodes.append({
			"root": row,
			"highlight": row.get_node("Highlight"),
			"icon": row.get_node("Icon"),
			"name": row.get_node("NameLabel"),
			"quantity": row.get_node("QuantityLabel"),
			"price": row.get_node("PriceLabel"),
			"button": row.get_node("Button"),
		})
		var row_index := i
		var button: Button = _row_nodes[i]["button"]
		button.pressed.connect(func() -> void:
			_select_visible_row(row_index)
		)

func _position_root() -> void:
	if root == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var available := viewport_size - Vector2(16, 16)
	var scale_value := floorf(minf(MAX_UI_SCALE, minf(available.x / BASE_SIZE.x, available.y / BASE_SIZE.y)))
	scale_value = maxf(scale_value, 1.0)
	root.scale = Vector2(scale_value, scale_value)
	root.position = ((viewport_size - BASE_SIZE * scale_value) * 0.5).round()

func _refresh() -> void:
	if background == null or not visible:
		return
	background.texture = SHOP_TEXTURE if _mode == ShopMode.BUY else SELL_TEXTURE
	gold_label.text = "Gold: %d G" % Inventory.gold
	inventory_label.text = "Inventory: %d / %d" % [_used_inventory_slots(), Inventory.get_slot_count()]
	_build_entries()
	_clamp_selection()
	_refresh_empty_feedback()
	_refresh_rows()
	_refresh_details()
	_refresh_action_buttons()

func _valid_stock_from(merchant: Node) -> Array[String]:
	var valid_stock: Array[String] = []
	if merchant == null:
		return valid_stock
	var stock_value = merchant.get("stock")
	if not (stock_value is Array):
		return valid_stock
	for item_id in stock_value:
		if ItemDatabase.get_item(item_id).is_empty():
			push_warning("[ShopUI] Merchant stock has unknown item id '%s'" % item_id)
			continue
		valid_stock.append(item_id)
	return valid_stock

func _build_entries() -> void:
	var previous_item_id := ""
	if not _selected_entry().is_empty():
		previous_item_id = str(_selected_entry().get("item_id", ""))
	_entries.clear()
	if _mode == ShopMode.BUY:
		for item_id in _buy_items:
			_entries.append({
				"item_id": item_id,
				"quantity": 1,
			})
	else:
		for i in Inventory.slots.size():
			var slot = Inventory.slots[i]
			if slot.item_id == "" or slot.quantity <= 0:
				continue
			var item_data := ItemDatabase.get_item(slot.item_id)
			if item_data.is_empty() or _item_sell_price(item_data) <= 0:
				continue
			_entries.append({
				"item_id": slot.item_id,
				"quantity": slot.quantity,
				"slot_index": i,
			})
	if previous_item_id != "":
		for i in _entries.size():
			if str(_entries[i].get("item_id", "")) == previous_item_id:
				_selected_index = i
				break

func _clamp_selection() -> void:
	if _entries.is_empty():
		_selected_index = -1
		_list_offset = 0
		return
	_selected_index = clampi(_selected_index, 0, _entries.size() - 1)
	_list_offset = clampi(_list_offset, 0, maxi(_entries.size() - VISIBLE_ROW_COUNT, 0))
	if _selected_index < _list_offset:
		_list_offset = _selected_index
	elif _selected_index >= _list_offset + VISIBLE_ROW_COUNT:
		_list_offset = _selected_index - VISIBLE_ROW_COUNT + 1

func _refresh_rows() -> void:
	for row_index in VISIBLE_ROW_COUNT:
		var entry_index := _list_offset + row_index
		var has_entry := entry_index >= 0 and entry_index < _entries.size()
		var row := _row_nodes[row_index]
		var button: Button = row["button"]
		var highlight: ColorRect = row["highlight"]
		var icon: TextureRect = row["icon"]
		var name_label: Label = row["name"]
		var quantity_label: Label = row["quantity"]
		var price_label: Label = row["price"]

		button.disabled = not has_entry or _animating_transaction
		highlight.visible = has_entry and entry_index == _selected_index
		icon.texture = null
		name_label.text = ""
		quantity_label.text = ""
		price_label.text = ""
		if not has_entry:
			continue

		var entry := _entries[entry_index]
		var item_data := ItemDatabase.get_item(entry["item_id"])
		icon.texture = _item_icon(item_data)
		name_label.text = str(item_data.get("name", entry["item_id"]))
		if _mode == ShopMode.SELL and int(item_data.get("max_stack", 1)) > 1:
			quantity_label.text = "x%d" % int(entry["quantity"])
		var price := _item_buy_price(item_data) if _mode == ShopMode.BUY else _item_sell_price(item_data)
		price_label.text = "%dG" % price

func _refresh_details() -> void:
	var entry := _selected_entry()
	if entry.is_empty():
		detail_icon.texture = null
		detail_name_label.text = ""
		detail_type_label.text = ""
		detail_description_label.text = ""
		detail_stat_label.text = ""
		return
	var item_data := ItemDatabase.get_item(entry["item_id"])
	detail_icon.texture = _item_icon(item_data)
	detail_name_label.text = str(item_data.get("name", entry["item_id"]))
	detail_type_label.text = _display_type(str(item_data.get("type", "")))
	detail_description_label.text = str(item_data.get("description", ""))
	detail_stat_label.text = _stat_bonus_text(item_data)

func _refresh_action_buttons() -> void:
	if _mode == ShopMode.BUY:
		primary_button.text = "BUY"
		tertiary_button.text = "EXIT"
		buy_mode_button.visible = true
		sell_all_button.visible = false
		primary_button.disabled = _animating_transaction or not _can_buy_selected()
		buy_mode_button.disabled = _animating_transaction
		sell_all_button.disabled = true
		tertiary_button.disabled = _animating_transaction
	else:
		primary_button.text = "SELL"
		tertiary_button.text = "BACK"
		buy_mode_button.visible = false
		sell_all_button.visible = true
		primary_button.disabled = _animating_transaction or _selected_entry().is_empty()
		buy_mode_button.disabled = true
		sell_all_button.disabled = _animating_transaction or _entries.is_empty()
		tertiary_button.disabled = _animating_transaction

func _refresh_empty_feedback() -> void:
	if _animating_transaction:
		return
	if not feedback_label.text.is_empty():
		return
	if _mode == ShopMode.BUY and _entries.is_empty():
		feedback_label.text = "Out of stock."
	elif _mode == ShopMode.SELL and _entries.is_empty():
		feedback_label.text = "Nothing to sell."

func _select_visible_row(row_index: int) -> void:
	var entry_index := _list_offset + row_index
	if entry_index < 0 or entry_index >= _entries.size():
		return
	_selected_index = entry_index
	feedback_label.text = ""
	_refresh()

func _scroll_list(direction: int) -> void:
	if _entries.size() <= VISIBLE_ROW_COUNT:
		return
	_list_offset = clampi(_list_offset + direction, 0, _entries.size() - VISIBLE_ROW_COUNT)
	if _selected_index < _list_offset:
		_selected_index = _list_offset
	elif _selected_index >= _list_offset + VISIBLE_ROW_COUNT:
		_selected_index = _list_offset + VISIBLE_ROW_COUNT - 1
	_refresh()

func _move_selection(direction: int) -> void:
	if _entries.is_empty():
		return
	_selected_index = clampi(_selected_index + direction, 0, _entries.size() - 1)
	if _selected_index < _list_offset:
		_list_offset = _selected_index
	elif _selected_index >= _list_offset + VISIBLE_ROW_COUNT:
		_list_offset = _selected_index - VISIBLE_ROW_COUNT + 1
	feedback_label.text = ""
	_refresh()

func _activate_primary_selection() -> void:
	if _mode == ShopMode.BUY:
		if not primary_button.disabled:
			_buy_selected()
	else:
		if not primary_button.disabled:
			_sell_selected(false)

func _activate_secondary_action() -> void:
	if _mode == ShopMode.BUY:
		if not buy_mode_button.disabled:
			_on_buy_mode_button_pressed()
	else:
		if not sell_all_button.disabled:
			_on_sell_all_button_pressed()

func _activate_tertiary_action() -> void:
	if tertiary_button.disabled:
		return
	_on_tertiary_pressed()

func _on_primary_pressed() -> void:
	if _mode == ShopMode.BUY:
		_buy_selected()
	else:
		_sell_selected(false)

func _on_buy_mode_button_pressed() -> void:
	_switch_mode(ShopMode.SELL)

func _on_sell_all_button_pressed() -> void:
	_sell_selected(true)

func _on_tertiary_pressed() -> void:
	if _mode == ShopMode.BUY:
		close_shop()
	else:
		_switch_mode(ShopMode.BUY)

func _switch_mode(mode: int) -> void:
	_mode = mode
	_selected_index = 0
	_list_offset = 0
	feedback_label.text = ""
	_refresh()

func _buy_selected() -> void:
	var entry := _selected_entry()
	if entry.is_empty():
		feedback_label.text = "Choose item."
		return
	var item_id: String = entry["item_id"]
	var item_data := ItemDatabase.get_item(item_id)
	var price := _item_buy_price(item_data)
	if item_data.is_empty() or price <= 0:
		feedback_label.text = "Unavailable."
		_refresh_action_buttons()
		return
	if not Inventory.can_add_item(item_id, 1):
		feedback_label.text = "Inventory full."
		_refresh_action_buttons()
		return
	if Inventory.gold < price:
		feedback_label.text = "Need more gold."
		_refresh_action_buttons()
		return
	_play_transaction_animation_then(func() -> void:
		if not Inventory.spend_gold(price):
			feedback_label.text = "Need more gold."
			return
		var leftover := Inventory.add_item(item_id, 1)
		if leftover > 0:
			Inventory.add_gold(price)
			feedback_label.text = "Inventory full."
			return
		feedback_label.text = "Bought %s." % item_data.get("name", item_id)
	)

func _sell_selected(sell_all: bool) -> void:
	var entry := _selected_entry()
	if entry.is_empty():
		feedback_label.text = "Choose item."
		return
	var item_id: String = entry["item_id"]
	var item_data := ItemDatabase.get_item(item_id)
	var sell_price := _item_sell_price(item_data)
	var quantity := int(entry["quantity"]) if sell_all else 1
	if item_data.is_empty() or sell_price <= 0 or quantity <= 0:
		feedback_label.text = "Cannot sell."
		_refresh_action_buttons()
		return
	_play_transaction_animation_then(func() -> void:
		if not Inventory.remove_item(item_id, quantity):
			feedback_label.text = "Unavailable."
			return
		Inventory.add_gold(sell_price * quantity)
		feedback_label.text = "Sold %s%s." % [
			item_data.get("name", item_id),
			" x%d" % quantity if quantity > 1 else "",
		]
	)

func _play_transaction_animation_then(transaction: Callable) -> void:
	if _animating_transaction:
		return
	_animating_transaction = true
	_refresh_action_buttons()
	await _play_merchant_shop_animation()
	if visible:
		transaction.call()
		SaveManager.save_game()
	_animating_transaction = false
	_refresh()

func _play_merchant_shop_animation() -> void:
	if merchant_anim == null or merchant_anim.sprite_frames == null:
		return
	if not merchant_anim.sprite_frames.has_animation("open_shop"):
		return
	merchant_anim.stop()
	merchant_anim.frame = 0
	merchant_anim.frame_progress = 0.0
	merchant_anim.visible = true
	merchant_anim.play("open_shop")
	await merchant_anim.animation_finished
	merchant_anim.visible = false

func _can_buy_selected() -> bool:
	var entry := _selected_entry()
	if entry.is_empty():
		return false
	var item_id: String = entry["item_id"]
	var item_data := ItemDatabase.get_item(item_id)
	var price := _item_buy_price(item_data)
	return price > 0 and Inventory.gold >= price and Inventory.can_add_item(item_id, 1)

func _selected_entry() -> Dictionary:
	if _selected_index < 0 or _selected_index >= _entries.size():
		return {}
	return _entries[_selected_index]

func _item_buy_price(item_data: Dictionary) -> int:
	return int(item_data.get("price", item_data.get("buy_price", 0)))

func _item_sell_price(item_data: Dictionary) -> int:
	var base_price := _item_buy_price(item_data)
	if base_price <= 0:
		base_price = int(item_data.get("sell_price", 0)) * 2
	return floori(float(base_price) * 0.5)

func _item_icon(item_data: Dictionary) -> Texture2D:
	var icon_path := str(item_data.get("icon_path", ""))
	if icon_path == "":
		return null
	return load(icon_path) as Texture2D

func _display_type(type_id: String) -> String:
	if type_id == "":
		return ""
	return type_id.substr(0, 1).to_upper() + type_id.substr(1).replace("_", " ")

func _stat_bonus_text(item_data: Dictionary) -> String:
	if item_data.has("stat_bonus_text"):
		return str(item_data["stat_bonus_text"])
	if item_data.has("effect_hp"):
		return "Heal +%d HP" % int(item_data["effect_hp"])
	if item_data.has("attack_bonus"):
		return "Attack +%d" % int(item_data["attack_bonus"])
	if item_data.has("damage_bonus"):
		return "Attack +%d" % int(item_data["damage_bonus"])
	if item_data.has("defense_bonus"):
		return "Defense +%d" % int(item_data["defense_bonus"])
	if item_data.has("armor_bonus"):
		return "Defense +%d" % int(item_data["armor_bonus"])
	if item_data.has("crit_chance_bonus"):
		return "Crit +%d%%" % int(item_data["crit_chance_bonus"])
	return ""

func _used_inventory_slots() -> int:
	var used := 0
	for slot in Inventory.slots:
		if slot.item_id != "" and slot.quantity > 0:
			used += 1
	return used
