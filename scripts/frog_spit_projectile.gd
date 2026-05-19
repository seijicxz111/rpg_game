class_name FrogSpitProjectile extends HurtBox

@export var speed: float = 190.0
@export var lifetime: float = 2.4
@export var default_visual_paths: Array[NodePath] = []
@export var poison_visual_path: NodePath
@export var default_particle_paths: Array[NodePath] = []
@export var poison_particle_paths: Array[NodePath] = []
@export var default_hit_particle_path: NodePath
@export var poison_hit_particle_path: NodePath
@export var collision_shape_path: NodePath

var direction: Vector2 = Vector2.RIGHT
var _age: float = 0.0
var _has_hit: bool = false

func _ready() -> void:
	super._ready()
	area_entered.connect(_on_area_entered)
	set_poison_visual(get_meta("is_poison", false))

func setup(new_direction: Vector2, new_damage: int) -> void:
	direction = new_direction.normalized()
	damage = new_damage
	rotation = direction.angle()

func set_poison_visual(enabled: bool) -> void:
	for path in default_visual_paths:
		var visual := get_node_or_null(path) as CanvasItem
		if visual != null:
			visual.visible = not enabled
	var poison_visual := get_node_or_null(poison_visual_path) as CanvasItem
	if poison_visual != null:
		poison_visual.visible = enabled
	_set_particles_enabled(default_particle_paths, not enabled)
	_set_particles_enabled(poison_particle_paths, enabled)

func _set_particles_enabled(paths: Array[NodePath], enabled: bool) -> void:
	for path in paths:
		var particles := get_node_or_null(path) as GPUParticles2D
		if particles == null:
			continue
		particles.visible = enabled
		particles.emitting = enabled

func _physics_process(delta: float) -> void:
	if _has_hit:
		return
	_age += delta
	global_position += direction * speed * delta
	if _age >= lifetime:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if _has_hit or not area is HitBox:
		return
	if get_meta("is_poison", false):
		var owner_node := area.get_parent()
		if owner_node != null and _can_apply_poison(owner_node) and owner_node.has_method("apply_poison"):
			owner_node.apply_poison(
				int(get_meta("poison_dot_damage", 3)),
				float(get_meta("poison_dot_interval", 0.9)),
				int(get_meta("poison_dot_ticks", 5))
			)
	_finish_on_hit()

func _finish_on_hit() -> void:
	_has_hit = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	var collision_shape := get_node_or_null(collision_shape_path) as CollisionShape2D
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	for path in default_visual_paths:
		var visual := get_node_or_null(path) as CanvasItem
		if visual != null:
			visual.visible = false
	var poison_visual := get_node_or_null(poison_visual_path) as CanvasItem
	if poison_visual != null:
		poison_visual.visible = false
	_set_particles_enabled(default_particle_paths, false)
	_set_particles_enabled(poison_particle_paths, false)
	var hit_particles_path := poison_hit_particle_path if get_meta("is_poison", false) else default_hit_particle_path
	var hit_particles := get_node_or_null(hit_particles_path) as GPUParticles2D
	if hit_particles == null:
		queue_free()
		return
	hit_particles.visible = true
	hit_particles.emitting = false
	hit_particles.restart()
	get_tree().create_timer(maxf(hit_particles.lifetime + 0.1, 0.05)).timeout.connect(queue_free, CONNECT_ONE_SHOT)

func _can_apply_poison(owner_node: Node) -> bool:
	if "is_dead" in owner_node and owner_node.is_dead:
		return false
	if "is_invincible" in owner_node and owner_node.is_invincible:
		return false
	if "is_dodge_rolling" in owner_node and owner_node.is_dodge_rolling:
		return false
	if owner_node.has_method("has_active_riposte_window") and owner_node.has_active_riposte_window():
		return false
	return true
