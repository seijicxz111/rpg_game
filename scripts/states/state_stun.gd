class_name StateStun extends State

@onready var state_idle: State = $"../StateIdle"

var _timer: float = 0.0

func enter() -> void:
	_timer = player.pending_stun_duration
	player.is_stunned = true
	player.is_invincible = true
	player.direction = Vector2.ZERO
	player.velocity = Vector2(0, -player.pending_stun_knockup_force)
	player.hit_box.monitoring = false
	player.play_state_audio(&"hurt")
	player.animated_sprite_2d.play("hurt_" + player.anim_direction())
	player.animated_sprite_2d.modulate = Color(0.75, 1.0, 1.35)

func exit() -> void:
	player.is_stunned = false
	player.animated_sprite_2d.modulate = Color.WHITE
	get_tree().create_timer(player.invincibility_duration * 0.5).timeout.connect(
		player._on_invincibility_ended,
		CONNECT_ONE_SHOT
	)

func process(delta: float) -> State:
	_timer -= delta
	player.direction = Vector2.ZERO
	if _timer <= 0.0:
		return state_idle
	return null

func physics(delta: float) -> State:
	player.velocity = player.velocity.move_toward(Vector2.ZERO, player.knockback_decay * delta * 100.0)
	return null

func handle_input(_event: InputEvent) -> State:
	return null
