class_name Orc extends BaseEnemy

@export var item_drop_scene: PackedScene

## Drop table: Array of { "item_id", "quantity", "chance" (0.0-1.0) }
@export var drop_table: Array = [
	{ "item_id": "orc_bone",  "quantity": 1, "chance": 0.85 },
	{ "item_id": "orc_fang",  "quantity": 1, "chance": 0.25 },
]

var _last_player_collision_print_frame: int = -1000

func _ready() -> void:
	quest_enemy_id = "orc"
	_base_ready()
	state_machine.initialize($EnemyStateMachine/EnemyStateIdle)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_update_world_sorting()
	if is_hurt:
		velocity = velocity.move_toward(Vector2.ZERO, knockback_decay * delta * 100.0)
	else:
		_apply_enemy_separation(delta)
	move_and_slide()
	_resolve_player_body_overlap()
	_debug_status_base()
	_debug_player_collision()

func _on_die_extra() -> void:
	_spawn_drops()

func _spawn_drops() -> void:
	if item_drop_scene == null:
		return
	for drop in drop_table:
		if randf() <= drop["chance"]:
			var drop_node = item_drop_scene.instantiate()
			var world := SceneTransition.get_active_world()
			if world == null:
				continue
			world.call_deferred("add_child", drop_node)
			var offset := Vector2(randf_range(-12, 12), randf_range(-12, 12))
			drop_node.set_drop_global_position(global_position + offset)
			drop_node.item_id = drop["item_id"]
			drop_node.quantity = drop.get("quantity", 1)
			drop_node.persist_in_current_room()

func _debug_player_collision() -> void:
	if not debug_prints:
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is Node and collider.is_in_group("player"):
			if Engine.get_physics_frames() >= _last_player_collision_print_frame + 20:
				_last_player_collision_print_frame = Engine.get_physics_frames()
				_debug_print("touching player normal=%s velocity=%s pos=%s player_pos=%s" % [collision.get_normal(), velocity, global_position, collider.global_position])
			return

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
