class_name ParryComponent extends Node

const FLOATING_TEXT_SCENE := preload("res://scenes/floating_text.tscn")

@export var player_hurt_box_path: NodePath
@export var animated_sprite_path: NodePath
@export_range(-1.0, 1.0, 0.01) var facing_dot_threshold: float = -0.35
@export var attacker_pushback: float = 180.0
@export var riposte_window_duration: float = 0.5
@export var riposte_flash_color: Color = Color(1.0, 0.82, 0.24, 1.0)

var _player: Node
var _player_hurt_box: HurtBox
var _animated_sprite: AnimatedSprite2D
var _riposte_timer: Timer

func _ready() -> void:
	_player = owner
	if _player == null or not _player.is_in_group("player"):
		_player = get_parent()
	if _player != null:
		_player_hurt_box = _player.get_node_or_null(player_hurt_box_path) as HurtBox
		_animated_sprite = _player.get_node_or_null(animated_sprite_path) as AnimatedSprite2D
	_riposte_timer = Timer.new()
	_riposte_timer.one_shot = true
	add_child(_riposte_timer)
	_riposte_timer.timeout.connect(_end_riposte_window)

func can_parry_hurt_box(hurt_box: HurtBox) -> bool:
	if not _can_attempt_parry() or hurt_box == null:
		return false
	var source := _resolve_combat_actor(hurt_box) as Node2D
	if source == null:
		source = hurt_box
	return _can_parry_source_position(source.global_position)

func try_parry_direct_attack(source: Node2D) -> bool:
	if not _can_attempt_parry() or source == null:
		return false
	if not _can_parry_source_position(source.global_position):
		return false
	_apply_successful_parry_from_actor(source)
	return true

func apply_successful_parry(hurt_box: HurtBox) -> void:
	var attacker := _resolve_combat_actor(hurt_box)
	_apply_successful_parry_from_actor(attacker)

func consume_riposte_crit() -> bool:
	if not has_active_riposte_window() or _player_hurt_box == null:
		return false
	_player_hurt_box.force_next_crit = true
	_end_riposte_window()
	return true

func has_active_riposte_window() -> bool:
	return _riposte_timer != null and not _riposte_timer.is_stopped()

func _can_attempt_parry() -> bool:
	return _player != null \
		and _player.is_parrying \
		and not _player.is_dead \
		and not _player.is_hurt \
		and not _player.is_stunned

func _can_parry_source_position(source_position: Vector2) -> bool:
	var to_source: Vector2 = source_position - _player.global_position
	if to_source.length_squared() <= 0.01:
		return true
	var facing: Vector2 = _player.cardinal_direction.normalized()
	if _player.direction != Vector2.ZERO:
		facing = _player.direction.normalized()
	return facing.dot(to_source.normalized()) >= facing_dot_threshold

func _apply_successful_parry_from_actor(attacker: Node) -> void:
	CombatUtils.spawn_parry_text(FLOATING_TEXT_SCENE, get_tree(), _player.global_position, Vector2(0.0, -30.0), 8.0)
	CombatUtils.hit_pause(get_tree(), 3)
	_start_riposte_window()
	var cam = get_tree().get_first_node_in_group("camera")
	if cam and cam.has_method("shake"):
		cam.shake(0.8)
	if attacker != null and attacker.has_method("apply_parry_stagger"):
		attacker.apply_parry_stagger(_player.global_position, attacker_pushback)
	elif attacker is CharacterBody2D:
		var body := attacker as CharacterBody2D
		var push_dir: Vector2 = (body.global_position - _player.global_position).normalized()
		if push_dir == Vector2.ZERO:
			push_dir = -_player.cardinal_direction
		body.velocity += push_dir * attacker_pushback

func _start_riposte_window() -> void:
	if _player_hurt_box != null:
		_player_hurt_box.force_next_crit = false
	_riposte_timer.start(riposte_window_duration)
	if _animated_sprite != null:
		_animated_sprite.modulate = riposte_flash_color

func _end_riposte_window() -> void:
	if _player_hurt_box != null:
		_player_hurt_box.force_next_crit = false
	if _riposte_timer != null:
		_riposte_timer.stop()
	if _player != null and _animated_sprite != null:
		if not _player.is_parrying and not _player.is_hurt and not _player.is_stunned and not _player.is_dead:
			_animated_sprite.modulate = Color.WHITE

func _resolve_combat_actor(node: Node) -> Node:
	var current := node
	while current != null:
		if current.is_in_group("player") or current.is_in_group("enemies") or current.is_in_group("boss"):
			return current
		current = current.get_parent()
	return null
