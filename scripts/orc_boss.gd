@tool
class_name OrcBoss
extends "res://scripts/bosses/base_boss.gd"

enum BossState {
	IDLE,
	CHASE,
	SLASH_WINDUP,
	SLASH,
	COMBO_WINDUP,
	COMBO_SLASH_1,
	COMBO_PAUSE,
	COMBO_SLASH_2,
	CLEAVE_WINDUP,
	CLEAVE,
	CHARGE_WINDUP,
	CHARGE,
	STOMP_WINDUP,
	STOMP,
	WHIRLWIND_WINDUP,
	WHIRLWIND,
	BATTLE_CRY,
	RECOVER,
	DEAD,
}

const FRAME_SIZE := Vector2i(64, 64)
const ROWS := {
	"down": 0,
	"up": 1,
	"side": 3,
}
const SHEETS := {
	"idle": "res://assets/orc/Orc3/orc3_idle/orc3_idle_full.png",
	"run": "res://assets/orc/Orc3/orc3_run/orc3_run_full.png",
	"attack": "res://assets/orc/Orc3/orc3_attack/orc3_attack_full.png",
	"walk_attack": "res://assets/orc/Orc3/orc3_walk_attack/orc3_walk_attack_full.png",
	"run_attack": "res://assets/orc/Orc3/orc3_run_attack/orc3_run_attack_full.png",
	"hurt": "res://assets/orc/Orc3/orc3_hurt/orc3_hurt_full.png",
	"death": "res://assets/orc/Orc3/orc3_death/orc3_death_full.png",
}

const DEFAULT_MAX_HEALTH := 620
const DEFAULT_XP_REWARD := 360
@export var aggro_range: float = 420.0
@export var move_speed: float = 72.0
@export var phase_two_speed_bonus: float = 28.0
@export var slash_range: float = 58.0
@export var charge_range: float = 190.0
@export var first_phase_delay: float = 1.2
@export var second_phase_delay: float = 0.55
@export var slash_damage: int = 24
@export var combo_damage: int = 18
@export var cleave_damage: int = 36
@export var charge_damage: int = 30
@export var whirlwind_damage: int = 16
@export var stomp_radius: float = 86.0
@export var stomp_knockup_force: float = 280.0
@export var stomp_stun_duration: float = 0.55
@export var battle_cry_radius: float = 150.0
@export var battle_cry_stun_duration: float = 0.35
@export var battle_cry_knockback_force: float = 190.0
@onready var attack_host: Node2D = $BossAttackHost
@onready var slash_box: HurtBox = $BossAttackHost/SlashHurtBox
@onready var stomp_aoe: Polygon2D = $StompAoE

var _state: BossState = BossState.IDLE
var _state_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _phase_two: bool = false
var _player: Node2D
var _facing: Vector2 = Vector2.DOWN
var _last_attack: String = ""
var _charge_direction: Vector2 = Vector2.ZERO
var _stomp_has_hit: bool = false
var _battle_cry_has_hit: bool = false
var _whirlwind_tick_timer: float = 0.0
var _whirlwind_ticks_left: int = 0

func get_facing_direction() -> Vector2:
	return _facing

func _ready() -> void:
	_ensure_sprite_frames()
	_play_anim("idle", true)
	if Engine.is_editor_hint():
		return
	_player = get_tree().get_first_node_in_group("player")
	slash_box.damage = slash_damage
	slash_box.monitoring = false
	_boss_ready(DEFAULT_MAX_HEALTH, DEFAULT_XP_REWARD, "Orc Warlord", Vector2(0.0, -48.0))
	_setup_boss_state_machine(BossState.keys(), BossState.IDLE, 0.8)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if is_dead:
		return
	_update_world_sorting()
	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	_state_timer -= delta
	_tick_boss_state_machine(delta)
	_apply_enemy_separation(delta)
	move_and_slide()
	_debug_status()

func _physics_boss_state(state_id: int, delta: float) -> void:
	match state_id:
		BossState.IDLE:
			_process_idle()
		BossState.CHASE:
			_process_chase()
		BossState.SLASH_WINDUP:
			_process_slash_windup()
		BossState.SLASH:
			_process_slash()
		BossState.COMBO_WINDUP:
			_process_combo_windup()
		BossState.COMBO_SLASH_1:
			_process_combo_slash_1()
		BossState.COMBO_PAUSE:
			_process_combo_pause()
		BossState.COMBO_SLASH_2:
			_process_combo_slash_2()
		BossState.CLEAVE_WINDUP:
			_process_cleave_windup()
		BossState.CLEAVE:
			_process_cleave()
		BossState.CHARGE_WINDUP:
			_process_charge_windup()
		BossState.CHARGE:
			_process_charge()
		BossState.STOMP_WINDUP:
			_process_stomp_windup()
		BossState.STOMP:
			_process_stomp()
		BossState.WHIRLWIND_WINDUP:
			_process_whirlwind_windup()
		BossState.WHIRLWIND:
			_process_whirlwind(delta)
		BossState.BATTLE_CRY:
			_process_battle_cry()
		BossState.RECOVER:
			_process_recover()

func _process_idle() -> void:
	velocity = Vector2.ZERO
	_play_anim("idle")
	if _state_timer > 0.0 or _player == null:
		return
	if global_position.distance_to(_player.global_position) <= aggro_range:
		_change_boss_state(BossState.CHASE)

func _process_chase() -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		_change_boss_state(BossState.IDLE, 0.4)
		return
	var to_player := _player.global_position - global_position
	var distance := to_player.length()
	_face(to_player)
	if _cooldown_timer <= 0.0 and distance <= aggro_range:
		_start_best_attack(distance)
		return
	var speed := move_speed + (phase_two_speed_bonus if _phase_two else 0.0)
	velocity = to_player.normalized() * speed
	_play_anim("run")

func _process_slash_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	_play_anim("walk_attack")
	if _state_timer <= 0.0:
		_place_slash_box()
		slash_box.damage = slash_damage
		slash_box.knockback_force = 320.0
		slash_box.monitoring = true
		_play_anim("attack", true)
		_change_boss_state(BossState.SLASH, 0.32 if _phase_two else 0.42)

func _process_slash() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		slash_box.monitoring = false
		_reset_slash_box()
		_change_boss_state(BossState.RECOVER, 0.24 if _phase_two else 0.46)

func _process_combo_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	_play_anim("walk_attack")
	if _state_timer <= 0.0:
		_place_slash_box()
		slash_box.damage = combo_damage
		slash_box.knockback_force = 250.0
		slash_box.monitoring = true
		_play_anim("walk_attack", true)
		_change_boss_state(BossState.COMBO_SLASH_1, 0.18 if _phase_two else 0.24)

func _process_combo_slash_1() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		slash_box.monitoring = false
		_change_boss_state(BossState.COMBO_PAUSE, 0.12 if _phase_two else 0.2)

func _process_combo_pause() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	_play_anim("idle")
	if _state_timer <= 0.0:
		_place_slash_box()
		slash_box.damage = combo_damage + 6
		slash_box.knockback_force = 330.0
		slash_box.monitoring = true
		_play_anim("attack", true)
		_change_boss_state(BossState.COMBO_SLASH_2, 0.22 if _phase_two else 0.3)

func _process_combo_slash_2() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		slash_box.monitoring = false
		_reset_slash_box()
		_change_boss_state(BossState.RECOVER, 0.24 if _phase_two else 0.46)

func _process_cleave_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	_play_anim("attack")
	if _state_timer <= 0.0:
		_place_slash_box(1.35)
		slash_box.damage = cleave_damage
		slash_box.knockback_force = 520.0
		slash_box.monitoring = true
		_play_anim("attack", true)
		_shake_camera(1.3)
		_change_boss_state(BossState.CLEAVE, 0.3 if _phase_two else 0.42)

func _process_cleave() -> void:
	velocity = Vector2.ZERO
	if _state_timer <= 0.0:
		slash_box.monitoring = false
		_reset_slash_box()
		_change_boss_state(BossState.RECOVER, 0.3 if _phase_two else 0.62)

func _process_charge_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_charge_direction = (_player.global_position - global_position).normalized()
		_face(_charge_direction)
	_play_anim("run_attack")
	if _state_timer <= 0.0:
		slash_box.damage = charge_damage
		slash_box.knockback_force = 420.0
		_place_slash_box()
		slash_box.monitoring = true
		_play_anim("run_attack", true)
		_change_boss_state(BossState.CHARGE, 0.58 if _phase_two else 0.72)

func _process_charge() -> void:
	_face(_charge_direction)
	var speed := 285.0 if _phase_two else 220.0
	velocity = _charge_direction * speed
	_play_anim("run_attack")
	_place_slash_box()
	if _state_timer <= 0.0:
		slash_box.monitoring = false
		_reset_slash_box()
		_change_boss_state(BossState.RECOVER, 0.32 if _phase_two else 0.58)

func _process_stomp_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	_update_stomp_marker(true)
	_play_anim("attack")
	if _state_timer <= 0.0:
		_play_anim("attack", true)
		_change_boss_state(BossState.STOMP, 0.28)

func _process_stomp() -> void:
	velocity = Vector2.ZERO
	_update_stomp_marker(true)
	_play_anim("attack")
	if not _stomp_has_hit:
		_stomp_has_hit = true
		_trigger_stomp()
	if _state_timer <= 0.0:
		_update_stomp_marker(false)
		_change_boss_state(BossState.RECOVER, 0.34 if _phase_two else 0.56)

func _process_whirlwind_windup() -> void:
	velocity = Vector2.ZERO
	if _player != null:
		_face(_player.global_position - global_position)
	_play_anim("run_attack")
	if _state_timer <= 0.0:
		_whirlwind_ticks_left = 5 if _phase_two else 3
		_whirlwind_tick_timer = 0.0
		slash_box.damage = whirlwind_damage
		slash_box.knockback_force = 260.0
		_place_whirlwind_box()
		_play_anim("run_attack", true)
		_change_boss_state(BossState.WHIRLWIND, 0.72 if _phase_two else 0.58)

func _process_whirlwind(delta: float) -> void:
	var spin_speed := 145.0 if _phase_two else 95.0
	if _player != null:
		var to_player := (_player.global_position - global_position).normalized()
		velocity = to_player * spin_speed
		_face(to_player.rotated(sin(Time.get_ticks_msec() * 0.015) * 0.8))
	_place_whirlwind_box()
	_play_anim("run_attack")
	_whirlwind_tick_timer -= delta
	if _whirlwind_ticks_left > 0 and _whirlwind_tick_timer <= 0.0:
		slash_box.monitoring = false
		slash_box.monitoring = true
		_whirlwind_ticks_left -= 1
		_whirlwind_tick_timer = 0.14
	if _state_timer <= 0.0:
		slash_box.monitoring = false
		_reset_slash_box()
		_change_boss_state(BossState.RECOVER, 0.34 if _phase_two else 0.64)

func _process_battle_cry() -> void:
	velocity = Vector2.ZERO
	_update_stomp_marker(true, battle_cry_radius)
	_play_anim("idle")
	if not _battle_cry_has_hit:
		_battle_cry_has_hit = true
		_trigger_battle_cry()
	if _state_timer <= 0.0:
		_update_stomp_marker(false)
		_change_boss_state(BossState.RECOVER, 0.22 if _phase_two else 0.44)

func _process_recover() -> void:
	velocity = Vector2.ZERO
	_play_anim("idle")
	if _state_timer <= 0.0:
		_change_boss_state(BossState.CHASE)

func _start_best_attack(distance: float) -> void:
	var attack := "slash"
	if _phase_two and health <= max_health * 0.35 and _last_attack != "whirlwind":
		attack = "whirlwind"
	elif distance <= slash_range:
		if _phase_two and _last_attack != "combo":
			attack = "combo"
		else:
			attack = "stomp" if _phase_two and _last_attack != "stomp" else "slash"
	elif distance >= charge_range and _last_attack != "charge":
		attack = "charge"
	elif distance >= charge_range * 0.75 and _last_attack != "cleave":
		attack = "cleave"
	elif _phase_two and _last_attack != "battle_cry":
		attack = "battle_cry"
	else:
		attack = "stomp" if _last_attack != "stomp" else "combo"

	if _phase_two and _last_attack == attack:
		attack = "slash" if distance <= slash_range + 18.0 else "charge"

	_last_attack = attack
	_debug_print("choose_attack=%s distance=%.1f cooldown=%.2f phase_two=%s" % [attack, distance, _cooldown_timer, _phase_two])
	match attack:
		"slash":
			_change_boss_state(BossState.SLASH_WINDUP, 0.24 if _phase_two else 0.42)
		"combo":
			_change_boss_state(BossState.COMBO_WINDUP, 0.18 if _phase_two else 0.32)
		"cleave":
			_change_boss_state(BossState.CLEAVE_WINDUP, 0.42 if _phase_two else 0.7)
		"charge":
			_change_boss_state(BossState.CHARGE_WINDUP, 0.34 if _phase_two else 0.62)
		"stomp":
			_change_boss_state(BossState.STOMP_WINDUP, 0.38 if _phase_two else 0.68)
		"whirlwind":
			_change_boss_state(BossState.WHIRLWIND_WINDUP, 0.32 if _phase_two else 0.52)
		"battle_cry":
			_change_boss_state(BossState.BATTLE_CRY, 0.34 if _phase_two else 0.52)

func _enter_boss_state(new_state: BossState, duration: float = 0.0) -> void:
	var old_state := _state
	_state = new_state
	_state_timer = duration
	_stomp_has_hit = false
	_battle_cry_has_hit = false
	_debug_print("state %s -> %s duration=%.2f" % [BossState.keys()[old_state], BossState.keys()[new_state], duration])
	if new_state not in [
		BossState.SLASH,
		BossState.CHARGE,
		BossState.COMBO_SLASH_1,
		BossState.COMBO_SLASH_2,
		BossState.CLEAVE,
		BossState.WHIRLWIND,
	]:
		slash_box.monitoring = false
	if new_state == BossState.RECOVER:
		_cooldown_timer = second_phase_delay if _phase_two else first_phase_delay
	if new_state != BossState.STOMP_WINDUP and new_state != BossState.STOMP and new_state != BossState.BATTLE_CRY:
		_update_stomp_marker(false)

func _face(vector: Vector2) -> void:
	if vector.length_squared() <= 0.01:
		return
	_facing = vector.normalized()
	attack_host.update_direction(_facing)
	anim_sprite.flip_h = false
	if abs(_facing.y) > abs(_facing.x) + 0.12:
		_last_suffix = "_up" if _facing.y < 0.0 else "_down"
	else:
		_last_suffix = "_side"
		anim_sprite.flip_h = _facing.x < 0.0

func _place_slash_box(scale_multiplier: float = 1.0) -> void:
	slash_box.position = Vector2.ZERO
	slash_box.scale = Vector2(scale_multiplier, scale_multiplier)
	attack_host.update_direction(_facing)

func _place_whirlwind_box() -> void:
	attack_host.rotation = 0.0
	slash_box.position = Vector2.ZERO
	slash_box.scale = Vector2(1.9, 1.9)

func _reset_slash_box() -> void:
	slash_box.position = Vector2.ZERO
	slash_box.scale = Vector2.ONE
	attack_host.update_direction(_facing)

func _trigger_stomp() -> void:
	_shake_camera(2.8)
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		_debug_print("stomp no player")
		return
	var distance := global_position.distance_to(player.global_position)
	_debug_print("stomp check distance=%.1f radius=%.1f player_pos=%s" % [distance, stomp_radius, player.global_position])
	if distance > stomp_radius:
		return
	if player.has_method("try_parry_direct_attack") and player.try_parry_direct_attack(self):
		_debug_print("stomp parried")
		return
	if player.has_method("apply_knockup_stun"):
		player.apply_knockup_stun(stomp_knockup_force, stomp_stun_duration)
		_debug_print("stomp hit force=%.1f stun=%.2f" % [stomp_knockup_force, stomp_stun_duration])

func _trigger_battle_cry() -> void:
	_shake_camera(2.0)
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		_debug_print("battle_cry no player")
		return
	var distance := global_position.distance_to(player.global_position)
	_debug_print("battle_cry check distance=%.1f radius=%.1f player_pos=%s" % [distance, battle_cry_radius, player.global_position])
	if distance > battle_cry_radius:
		return
	if player.has_method("try_parry_direct_attack") and player.try_parry_direct_attack(self):
		_debug_print("battle_cry parried")
		return
	if player.has_method("apply_knockup_stun"):
		player.apply_knockup_stun(battle_cry_knockback_force, battle_cry_stun_duration)
		_debug_print("battle_cry hit force=%.1f stun=%.2f" % [battle_cry_knockback_force, battle_cry_stun_duration])

func _update_stomp_marker(active: bool, radius: float = -1.0) -> void:
	stomp_aoe.visible = active
	if active:
		var marker_radius := stomp_radius if radius < 0.0 else radius
		stomp_aoe.scale = Vector2(marker_radius, marker_radius)

func _on_hit_box_damaged(_hurt_box: HurtBox, is_crit: bool, final_damage: int) -> void:
	if is_dead:
		_debug_print("damage ignored dead damage=%d" % final_damage)
		return
	health = maxi(health - final_damage, 0)
	_debug_print("took damage=%d crit=%s hp=%d/%d hurt_box=%s hurt_box_pos=%s" % [final_damage, is_crit, health, max_health, _hurt_box.name, _hurt_box.global_position])
	_spawn_floating_text(final_damage, is_crit)
	_update_health()
	if health <= 0:
		_die()
	else:
		_play_anim("hurt", true)
		_flash_hit()

func _update_health() -> void:
	_update_boss_health_bar()
	if not _phase_two and health <= floori(float(max_health) / 2.0):
		_phase_two = true
		modulate = Color(1.25, 0.85, 0.85)
		_shake_camera(2.4)
		_debug_print("phase_two started hp=%d/%d" % [health, max_health])

func _die() -> void:
	_state = BossState.DEAD
	_begin_boss_death()
	slash_box.set_deferred("monitoring", false)
	_finish_boss_defeat()
	_play_anim("death", true)
	var free_callable := Callable(self, "queue_free")
	if anim_sprite.animation_finished.is_connected(free_callable):
		anim_sprite.animation_finished.disconnect(free_callable)
	anim_sprite.animation_finished.connect(free_callable, CONNECT_ONE_SHOT)

func _play_anim(prefix: String, restart: bool = false) -> void:
	if anim_sprite.sprite_frames == null:
		return
	var anim_name := prefix + _last_suffix
	if not anim_sprite.sprite_frames.has_animation(anim_name):
		anim_name = prefix + "_down"
	if restart or anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)

func _ensure_sprite_frames() -> void:
	if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle_down"):
		return
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for prefix in SHEETS.keys():
		var texture: Texture2D = load(SHEETS[prefix])
		if texture == null:
			push_warning("[OrcBoss] Missing animation sheet: %s" % SHEETS[prefix])
			continue
		var frame_count := floori(float(texture.get_width()) / float(FRAME_SIZE.x))
		for direction_name in ROWS.keys():
			var anim_name := "%s_%s" % [prefix, direction_name]
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, _animation_speed(prefix))
			frames.set_animation_loop(anim_name, prefix in ["idle", "run", "run_attack"])
			for i in frame_count:
				var atlas := AtlasTexture.new()
				atlas.atlas = texture
				atlas.region = Rect2(i * FRAME_SIZE.x, ROWS[direction_name] * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
				frames.add_frame(anim_name, atlas)
	anim_sprite.sprite_frames = frames
	anim_sprite.animation = &"idle_down"
	anim_sprite.frame = 0

func _animation_speed(prefix: String) -> float:
	match prefix:
		"idle":
			return 5.0
		"walk_attack":
			return 8.0
		"run_attack":
			return 12.0
		"death":
			return 8.0
		_:
			return 10.0

func _debug_status() -> void:
	if not debug_prints:
		return
	if Engine.get_physics_frames() < _last_debug_status_frame + 30:
		return
	_last_debug_status_frame = Engine.get_physics_frames()
	var player_pos: Vector2 = _player.global_position if _player != null else Vector2.ZERO
	var distance: float = global_position.distance_to(player_pos) if _player != null else -1.0
	_debug_print("status state=%s pos=%s velocity=%s hp=%d/%d phase_two=%s cooldown=%.2f timer=%.2f player_pos=%s distance=%.1f facing=%s last_attack=%s anim=%s frame=%d hurtbox=%s" % [BossState.keys()[_state], global_position, velocity, health, max_health, _phase_two, _cooldown_timer, _state_timer, player_pos, distance, _facing, _last_attack, anim_sprite.animation, anim_sprite.frame, slash_box.monitoring])

func _debug_print(message: String) -> void:
	if debug_prints:
		print("[OrcBossDebug:%s] %s" % [name, message])

func _update_world_sorting() -> void:
	z_as_relative = false
	z_index = int(global_position.y)
