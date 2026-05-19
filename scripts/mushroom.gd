class_name Mushroom
extends BaseEnemy

@export var aggro_range: float = 150.0
@export var spore_trigger_range: float = 58.0
@export var spore_cloud_radius: float = 54.0
@export var spore_cloud_linger_duration: float = 3.0
@export var poison_tick_damage: int = 3
@export var poison_tick_interval: float = 0.9
@export var poison_tick_count: int = 4
@export var spore_cooldown_duration: float = 5.5
@export var walk_speed: float = 32.0
@export var contact_damage_interval: float = 0.8
@export var wander_change_interval: float = 1.8
@export var puff_duration: float = 0.28
@export var spore_attack_anim_hold: float = 0.5
@export var retreat_duration: float = 1.2

@export var contact_hurt_box_path: NodePath
@export var spore_area_path: NodePath
@export var spore_particles_path: NodePath
@export var spore_collision_shape_path: NodePath
@export var body_visual_path: NodePath

var _player: Node2D
var _wander_direction: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0
var _spore_cooldown_timer: float = 0.0
var _spore_linger_timer: float = 0.0
var _poison_tick_timer: float = 0.0
var _retreat_timer: float = 0.0
var _contact_timer: float = 0.0
var _attack_anim_lock_timer: float = 0.0
var _is_puffing: bool = false
var _spore_active: bool = false
var _hurt_timer: float = 0.0
var _visual_base_scale: Vector2 = Vector2.ONE

@onready var contact_hurt_box: HurtBox = get_node_or_null(contact_hurt_box_path) as HurtBox
@onready var spore_area: Area2D = get_node_or_null(spore_area_path) as Area2D
@onready var spore_particles: GPUParticles2D = get_node_or_null(spore_particles_path) as GPUParticles2D
@onready var spore_collision_shape: CollisionShape2D = get_node_or_null(spore_collision_shape_path) as CollisionShape2D
@onready var body_visual: Node2D = get_node_or_null(body_visual_path) as Node2D

func _ready() -> void:
	quest_enemy_id = "mushroom"
	hp_bar_offset = Vector2(0.0, -32.0)
	hp_bar_scale = Vector2(0.65, 0.65)
	_base_ready()
	_configure_spore_nodes()
	_configure_mushroom_animations()
	_visual_base_scale = body_visual.scale if body_visual != null else Vector2.ONE
	_pick_wander_direction()
	play_anim("idle")

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_update_world_sorting()
	_player = _player if _player != null else get_tree().get_first_node_in_group("player") as Node2D
	_spore_cooldown_timer = maxf(_spore_cooldown_timer - delta, 0.0)
	_contact_timer = maxf(_contact_timer - delta, 0.0)
	_attack_anim_lock_timer = maxf(_attack_anim_lock_timer - delta, 0.0)
	if is_hurt:
		_tick_hurt(delta)
		_apply_enemy_separation(delta)
		move_and_slide()
		return
	_tick_spore_cloud(delta)
	if _is_puffing:
		velocity = Vector2.ZERO
	elif _attack_anim_lock_timer > 0.0:
		velocity = Vector2.ZERO
	elif _retreat_timer > 0.0:
		_retreat_timer -= delta
		_move_away_from_player()
	else:
		_tick_movement(delta)
	_apply_enemy_separation(delta)
	move_and_slide()
	_resolve_player_body_overlap()
	_tick_contact_damage()
	_debug_status_base()

func _tick_movement(delta: float) -> void:
	if _player != null:
		var to_player := _player.global_position - global_position
		var distance := to_player.length()
		if distance <= spore_trigger_range and _spore_cooldown_timer <= 0.0 and not _spore_active:
			_start_spore_burst()
			return
		if distance <= aggro_range:
			velocity = to_player.normalized() * walk_speed
			play_anim("walk")
			return
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_pick_wander_direction()
	velocity = _wander_direction * walk_speed * 0.45
	play_anim("walk" if velocity.length_squared() > 0.01 else "idle")

func _move_away_from_player() -> void:
	if _player == null:
		velocity = Vector2.ZERO
		play_anim("idle")
		return
	var away := global_position - _player.global_position
	velocity = away.normalized() * walk_speed * 0.75 if away.length_squared() > 0.01 else Vector2.ZERO
	play_anim("walk" if velocity != Vector2.ZERO else "idle")

func _start_spore_burst() -> void:
	_is_puffing = true
	_attack_anim_lock_timer = puff_duration + spore_attack_anim_hold
	velocity = Vector2.ZERO
	play_anim_facing_point("attack", _player.global_position if _player != null else global_position + Vector2.DOWN)
	var visual := body_visual if body_visual != null else anim_sprite
	var tween := create_tween()
	tween.tween_property(visual, "scale", _visual_base_scale * Vector2(1.18, 0.82), puff_duration * 0.45)
	tween.tween_property(visual, "scale", _visual_base_scale * Vector2(0.9, 1.22), puff_duration * 0.25)
	tween.tween_property(visual, "scale", _visual_base_scale, puff_duration * 0.3)
	tween.tween_callback(_release_spore_cloud)

func _release_spore_cloud() -> void:
	_is_puffing = false
	_spore_active = true
	_spore_linger_timer = spore_cloud_linger_duration
	_poison_tick_timer = 0.0
	_spore_cooldown_timer = spore_cooldown_duration
	_retreat_timer = retreat_duration
	_attack_anim_lock_timer = maxf(_attack_anim_lock_timer, spore_attack_anim_hold)
	if spore_area != null:
		spore_area.monitoring = true
		spore_area.monitorable = false
	if spore_particles != null:
		spore_particles.visible = true
		spore_particles.restart()
		spore_particles.emitting = true
	_apply_cloud_poison_to_player()

func _tick_spore_cloud(delta: float) -> void:
	if not _spore_active:
		return
	_spore_linger_timer -= delta
	_poison_tick_timer -= delta
	if _poison_tick_timer <= 0.0:
		_poison_tick_timer = poison_tick_interval
		_apply_cloud_poison_to_overlaps()
	if _spore_linger_timer <= 0.0:
		_stop_spore_cloud()

func _apply_cloud_poison_to_overlaps() -> void:
	if _apply_cloud_poison_to_player():
		return
	if spore_area == null:
		return
	for area in spore_area.get_overlapping_areas():
		if not area is HitBox:
			continue
		var owner_node := area.get_parent()
		if owner_node != null and owner_node.is_in_group("player") and owner_node.has_method("apply_poison"):
			owner_node.apply_poison(poison_tick_damage, poison_tick_interval, poison_tick_count)
			return

func _apply_cloud_poison_to_player() -> bool:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null or not _player.has_method("apply_poison"):
		return false
	if global_position.distance_to(_player.global_position) > spore_cloud_radius:
		return false
	_player.apply_poison(poison_tick_damage, poison_tick_interval, poison_tick_count)
	return true

func _stop_spore_cloud() -> void:
	_spore_active = false
	if spore_area != null:
		spore_area.monitoring = false
	if spore_particles != null:
		spore_particles.emitting = false
		get_tree().create_timer(maxf(spore_particles.lifetime, 0.1)).timeout.connect(_hide_spore_particles_if_finished, CONNECT_ONE_SHOT)

func _tick_contact_damage() -> void:
	if contact_hurt_box == null or _contact_timer > 0.0:
		return
	for area in contact_hurt_box.get_overlapping_areas():
		if not area is HitBox:
			continue
		var owner_node := area.get_parent()
		if owner_node != null and owner_node.is_in_group("player"):
			area.take_damage(contact_hurt_box)
			_contact_timer = contact_damage_interval
			return

func _configure_spore_nodes() -> void:
	if contact_hurt_box != null:
		contact_hurt_box.monitoring = true
	if spore_area != null:
		spore_area.monitoring = false
		spore_area.monitorable = false
	if spore_collision_shape != null:
		var circle := spore_collision_shape.shape as CircleShape2D
		if circle != null:
			circle.radius = spore_cloud_radius
	if spore_particles != null:
		spore_particles.visible = false
		spore_particles.emitting = false
		spore_particles.amount = 25
		spore_particles.lifetime = spore_cloud_linger_duration
		spore_particles.one_shot = false
		var material := spore_particles.process_material as ParticleProcessMaterial
		if material != null:
			material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			material.emission_sphere_radius = spore_cloud_radius

func _configure_mushroom_animations() -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return
	for anim_name in [&"attack_down", &"attack_side", &"attack_up"]:
		if anim_sprite.sprite_frames.has_animation(anim_name):
			anim_sprite.sprite_frames.set_animation_loop(anim_name, false)

func _hide_spore_particles_if_finished() -> void:
	if is_instance_valid(spore_particles) and not spore_particles.emitting:
		spore_particles.visible = false

func _pick_wander_direction() -> void:
	_wander_timer = wander_change_interval
	_wander_direction = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	if _wander_direction == Vector2.ZERO:
		_wander_direction = Vector2.DOWN

func _on_hit_box_damaged(hurt_box: HurtBox, is_crit: bool, final_damage: int) -> void:
	if is_dead or is_hurt:
		return
	health = maxi(health - final_damage, 0)
	_update_hp_bar()
	damaged.emit()
	_spawn_floating_text(final_damage, is_crit)
	if is_crit:
		_shake_camera(1.5)
	if health <= 0:
		_die()
		return
	var source_position := hurt_box.global_position
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		source_position = player.global_position
	var knockback := (global_position - source_position).normalized() * hurt_box.knockback_force
	_start_hurt(knockback)

func _start_hurt(knockback: Vector2) -> void:
	is_hurt = true
	_hurt_timer = flash_duration
	velocity = knockback
	anim_sprite.modulate = Color(1.5, 0.3, 0.3)

func _tick_hurt(delta: float) -> void:
	_hurt_timer -= delta
	velocity = velocity.move_toward(Vector2.ZERO, knockback_decay * delta * 100.0)
	if _hurt_timer <= 0.0:
		is_hurt = false
		anim_sprite.modulate = Color.WHITE

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	if hp_bar != null:
		hp_bar.force_hide()
	_stop_spore_cloud()
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	var collision_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if hit_box != null:
		hit_box.set_deferred("monitoring", false)
		hit_box.set_deferred("monitorable", false)
	if contact_hurt_box != null:
		contact_hurt_box.set_deferred("monitoring", false)
		contact_hurt_box.set_deferred("monitorable", false)
	SaveManager.mark_enemy_defeated(self)
	_spawn_gold_drop()
	PlayerStats.add_xp(xp_reward)
	_report_quest_kill()
	SaveManager.save_game()
	var tween := create_tween()
	tween.tween_property(anim_sprite, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
