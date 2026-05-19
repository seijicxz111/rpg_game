class_name EnemyHpBar extends Node2D

const GHOST_TEXTURE := preload("res://assets/Icons/enemy_hp_bar_ghost.png")
const FILL_TEXTURE := preload("res://assets/Icons/enemy_hp_bar_fill.png")

@export var bar_offset: Vector2 = Vector2(0.0, -34.0)
@export var bar_scale: Vector2 = Vector2(0.75, 0.75)
@export var visible_when_full: bool = true
@export var bar_z_index: int = 4096

var _ghost: Sprite2D
var _fill: Sprite2D
var _fill_width: float = 1.0
var _fill_height: float = 1.0
var _current: int = 1
var _maximum: int = 1

func _ready() -> void:
	position = bar_offset
	scale = bar_scale
	z_index = bar_z_index
	z_as_relative = false

	_ghost = Sprite2D.new()
	_ghost.texture = GHOST_TEXTURE
	_ghost.centered = true
	add_child(_ghost)

	_fill = Sprite2D.new()
	_fill.texture = FILL_TEXTURE
	_fill.centered = false
	_fill.region_enabled = true
	_fill_width = float(FILL_TEXTURE.get_width())
	_fill_height = float(FILL_TEXTURE.get_height())
	_fill.position = Vector2(-_fill_width / 2.0, -_fill_height / 2.0)
	add_child(_fill)

	_refresh()

func set_health(current: int, maximum: int) -> void:
	_current = current
	_maximum = maxi(maximum, 1)
	_refresh()

func force_hide() -> void:
	visible = false

func _refresh() -> void:
	if _fill == null:
		return
	var ratio := clampf(float(_current) / float(_maximum), 0.0, 1.0)
	_fill.region_rect = Rect2(0.0, 0.0, _fill_width * ratio, _fill_height)
	visible = ratio > 0.0 and (visible_when_full or ratio < 1.0)
