class_name Slime extends BaseEnemy

func _ready() -> void:
	quest_enemy_id = "slime"
	_validate_sprite_frames()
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

func _spawn_floating_text(amount: int, is_crit: bool) -> void:
	if floating_text_scene == null:
		return
	var text := floating_text_scene.instantiate()
	SceneTransition.add_to_active_world(text)
	text.global_position = global_position + Vector2(randf_range(-8.0, 8.0), -18.0)
	text.setup(amount, is_crit)

func _validate_sprite_frames() -> void:
	if anim_sprite.sprite_frames == null:
		push_error("[Slime] AnimatedSprite2D is missing SpriteFrames.")
		return
	if not anim_sprite.sprite_frames.has_animation("idle_down"):
		push_error("[Slime] SpriteFrames is missing required animation 'idle_down'.")
		return
	if not anim_sprite.is_playing():
		anim_sprite.play("idle_down")

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
