## item_database.gd
## Autoload as "ItemDatabase"

extends Node

const ITEMS: Dictionary = {
	"orc_bone": {
		"id": "orc_bone",
		"name": "Bone",
		"description": "A rough bone from a slain orc. Used in crafting.",
		"icon_path": "res://assets/items/leather.png",
		"placeholder_icon": true,
		"placeholder_note": "Uses leather.png until a dedicated bone icon is added.",
		"max_stack": 99,
		"type": "material",
		"buy_price": 12,
		"sell_price": 4,
	},
	"orc_fang": {
		"id": "orc_fang",
		"name": "Orc Fang",
		"description": "A sharp fang from an armored orc. Used in crafting.",
		"icon_path": "res://assets/items/bronze_bar.png",
		"max_stack": 99,
		"type": "material",
		"buy_price": 30,
		"sell_price": 10,
	},
	"health_potion": {
		"id": "health_potion",
		"name": "Apple",
		"description": "A crisp apple. Restores 30 HP.",
		"icon_path": "res://assets/items/apple.png",
		"max_stack": 10,
		"type": "consumable",
		"effect_hp": 30,
		"buy_price": 15,
		"sell_price": 5,
	},
	"stamina_potion": {
		"id": "stamina_potion",
		"name": "Stamina Apple",
		"description": "A tart apple. Restores 40 stamina.",
		"icon_path": "res://assets/items/apple.png",
		"max_stack": 10,
		"type": "consumable",
		"effect_stamina": 40,
		"buy_price": 18,
		"sell_price": 6,
	},
	"gold": {
		"id": "gold",
		"name": "Gold",
		"description": "Currency used by merchants.",
		"max_stack": 9999,
		"type": "currency",
	},
}

func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})
