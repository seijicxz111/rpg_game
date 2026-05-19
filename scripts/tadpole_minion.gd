class_name TadpoleMinion extends CharacterBody2D

const ENEMY_HP_BAR_SCRIPT := preload("res://scripts/components/enemy_hp_bar.gd")
const ITEM_DROP_SCENE := preload("res://scenes/item_drop.tscn")
const FLOATING_TEXT_SCENE := preload("res://scenes/floating_text.tscn")

@export var max_health: int = 35
@export var contact_damage: int = 7
@export var lifetime: float = 16.0
@export var jump_windup: float = 0.18
@export var jump_duration: float = 0.62
@export var jump_height: float = 34.0
@export var jump_prediction: float = 0.28
@export var landing_hit_duration: float = 0.08
@export var debug_prints: bool = false
@export var gold_drop_chance: float = 0.5
@export var gold_min: int = 1
@export var gold_max: int = 3

@onready var visual: Node2D = $Visual
@onready var hit_box: HitBox = $HitBox
@onready var hurt_box: HurtBox = $HurtBox

var health: int
var hp_bar
var _player: Node2D
var _age: float = 0.0
var _hurt_flash: float = 0.0
var _last_debug_status_frame: int = -1000
var _jump_started: bool = false
var _jump_finished: bool = false
var _jump_timer: float = 0.0
var _jump_start_position: Vector2 = Vector2.ZERO
var _jump_target_position: Vector2 = Vector2.ZERO
var _visual_base_position: Vector2 = Vector2.ZERO
var _last_player_position: Vector2 = Vector2.ZERO
var _player_velocity: Vector2 = Vector2.ZERO

func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	_setup_hp_bar()
	_player = get_tree().get_first_node_in_group("player")
	_visual_base_position = visual.position
	hit_box.damaged.connect(_on_hit_box_damaged)
	hit_box.missed.connect(_on_hit_box_missed)
	hurt_box.damage = contact_damage
	hurt_box.monitoring = false
	hurt_box.area_entered.connect(_on_hurt_box_area_entered)

func _physics_process(delta: float) -> void:
	_update_world_sorting()
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			velocity = Vector2.ZERO
			_debug_print("warning: no player found")
			return
	_refresh_player_tracking(delta)
	if not _jump_started:
		_process_jump_windup(delta)
	elif not _jump_finished:
		_process_jump(delta)
	_debug_status()
	_update_visual(delta)

func _refresh_player_tracking(delta: float) -> void:
	if _player == null:
		return
	if _last_player_position != Vector2.ZERO and delta > 0.0:
		_player_velocity = (_player.global_position - _last_player_position) / delta
	_last_player_position = _player.global_position

func _process_jump_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	_jump_timer += delta
	if _player != null:
		var to_player := _player.global_position - global_position
		if to_player.length_squared() > 0.01:
			visual.scale.x = -1.0 if to_player.x < 0.0 else 1.0
	if _jump_timer >= jump_windup:
		_begin_jump()

func _begin_jump() -> void:
	_jump_started = true
	_jump_timer = 0.0
	_jump_start_position = global_position
	_jump_target_position = _predict_player_position(jump_prediction)
	_debug_print("jump start=%s target=%s" % [_jump_start_position, _jump_target_position])

func _process_jump(delta: float) -> void:
	_jump_timer += delta
	var progress := clampf(_jump_timer / maxf(jump_duration, 0.01), 0.0, 1.0)
	global_position = _jump_start_position.lerp(_jump_target_position, progress)
	var arc_height := sin(progress * PI) * jump_height
	visual.position = _visual_base_position + Vector2(0.0, -arc_height)
	var travel_direction := _jump_target_position - _jump_start_position
	if travel_direction.length_squared() > 0.01:
		visual.scale.x = -1.0 if travel_direction.x < 0.0 else 1.0
	if progress >= 1.0:
		_land_and_die()

func _predict_player_position(seconds: float) -> Vector2:
	if _player == null:
		return global_position
	return _player.global_position + _player_velocity.limit_length(160.0) * seconds

func _land_and_die() -> void:
	if _jump_finished:
		return
	_jump_finished = true
	velocity = Vector2.ZERO
	visual.position = _visual_base_position
	hurt_box.monitoring = true
	_debug_print("land pos=%s target=%s" % [global_position, _jump_target_position])
	get_tree().create_timer(landing_hit_duration).timeout.connect(queue_free, CONNECT_ONE_SHOT)

func _on_hurt_box_area_entered(area: Area2D) -> void:
	if not _jump_finished:
		return
	if area is HitBox:
		_debug_print("land hit area=%s parent=%s" % [area.name, area.get_parent().name if area.get_parent() != null else "none"])
		call_deferred("queue_free")

func _on_hit_box_damaged(_hurt_box: HurtBox, _is_crit: bool, final_damage: int) -> void:
	_debug_print("took damage=%d hp_before=%d pos=%s hurt_box=%s hurt_box_pos=%s" % [final_damage, health, global_position, _hurt_box.name, _hurt_box.global_position])
	health = maxi(health - final_damage, 0)
	_update_hp_bar()
	_hurt_flash = 0.12
	if health <= 0:
		_debug_print("death pos=%s age=%.2f" % [global_position, _age])
		if hp_bar != null:
			hp_bar.force_hide()
		_spawn_gold_drop()
		queue_free()

func _on_hit_box_missed(_hurt_box: HurtBox) -> void:
	CombatUtils.spawn_miss_text(FLOATING_TEXT_SCENE, get_tree(), global_position, Vector2(0.0, -18.0), 8.0)

func _update_visual(delta: float) -> void:
	var pulse := sin(Time.get_ticks_msec() * 0.012 + global_position.x * 0.03)
	var target_y := 1.0 + pulse * 0.08
	var target_x := 1.0 - pulse * 0.04
	if velocity.x < 0.0:
		target_x = -target_x
	visual.scale = visual.scale.lerp(Vector2(target_x, target_y), delta * 10.0)
	if _hurt_flash > 0.0:
		_hurt_flash -= delta
		visual.modulate = Color(1.6, 0.45, 0.45)
	else:
		visual.modulate = Color.WHITE

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[TadpoleMinion:%s] %s" % [name, message])

func _debug_status() -> void:
	if not debug_prints:
		return
	if Engine.get_physics_frames() < _last_debug_status_frame + 45:
		return
	_last_debug_status_frame = Engine.get_physics_frames()
	var player_pos: Vector2 = _player.global_position if _player != null else Vector2.ZERO
	var distance: float = global_position.distance_to(player_pos) if _player != null else -1.0
	print("[TadpoleDebug:%s] pos=%s hp=%d/%d player_pos=%s distance=%.1f age=%.2f jump=%s finished=%s hurtbox=%s" % [name, global_position, health, max_health, player_pos, distance, _age, _jump_started, _jump_finished, hurt_box.monitoring])

func _setup_hp_bar() -> void:
	hp_bar = ENEMY_HP_BAR_SCRIPT.new()
	hp_bar.bar_offset = Vector2(0.0, -24.0)
	hp_bar.bar_scale = Vector2(0.55, 0.55)
	add_child(hp_bar)
	hp_bar.set_health(health, max_health)

func _update_hp_bar() -> void:
	if hp_bar != null:
		hp_bar.set_health(health, max_health)

func _spawn_gold_drop() -> void:
	if gold_drop_chance <= 0.0 or randf() > gold_drop_chance:
		return
	var amount := randi_range(maxi(gold_min, 0), maxi(gold_max, gold_min))
	if amount <= 0:
		return
	var drop_node = ITEM_DROP_SCENE.instantiate()
	var world := SceneTransition.get_active_world()
	if world == null:
		return
	world.call_deferred("add_child", drop_node)
	drop_node.set_drop_global_position(global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0)))
	drop_node.item_id = "gold"
	drop_node.quantity = amount
	drop_node.persist_in_current_room()


func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
