extends Node2D

@export var float_speed: float = 40.0
@export var lifetime: float = 0.75
@export var crit_scale: float = 1.6
@export var normal_color: Color = Color(1, 1, 1, 1)
@export var miss_color: Color = Color(0.75, 0.9, 1.0, 1.0)
@export var dodge_color: Color = Color(0.95, 0.85, 0.45, 1.0)

var _timer: float = 0.0
var _pending_amount: int = 0
var _pending_is_crit: bool = false
var _pending_text: String = ""
var _setup_called: bool = false

func setup(_amount: int, is_crit: bool, custom_text: String = "") -> void:
	_pending_amount = _amount
	_pending_is_crit = is_crit
	_pending_text = custom_text
	_setup_called = true
	if is_inside_tree():
		_apply_setup()

func _ready() -> void:
	if _setup_called:
		_apply_setup()

func _apply_setup() -> void:
	var crit_sprite := get_node_or_null("CritSprite")
	var text_label := get_node_or_null("TextLabel")
	if crit_sprite == null or text_label == null:
		return
	var display_text := _pending_text if _pending_text != "" else str(_pending_amount)
	text_label.text = display_text
	if _pending_is_crit:
		crit_sprite.visible = true
		scale = Vector2(crit_scale, crit_scale)
		text_label.modulate = normal_color
	else:
		crit_sprite.visible = false
		scale = Vector2(0.92, 0.92) if display_text == "MISS" or display_text == "DODGED" else Vector2.ONE
		if display_text == "MISS":
			text_label.modulate = miss_color
		elif display_text == "DODGED":
			text_label.modulate = dodge_color
		else:
			text_label.modulate = normal_color

func _process(delta: float) -> void:
	_timer += delta
	position.y -= float_speed * delta
	var alpha := 1.0 - smoothstep(lifetime * 0.7, lifetime, _timer)
	modulate.a = alpha
	if _timer >= lifetime:
		queue_free()
