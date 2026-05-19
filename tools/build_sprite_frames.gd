extends SceneTree

const FRAME_SIZE := Vector2i(64, 64)
const DIRECTION_ROWS := {
	"down": 0,
	"up": 1,
	"side": 3,
}

const SLIME_SHEETS := {
	"idle": "res://assets/slime/Slime1_Idle_with_shadow.png",
	"walk": "res://assets/slime/Slime1_Walk_with_shadow.png",
	"run": "res://assets/slime/Slime1_Run_with_shadow.png",
	"attack": "res://assets/slime/Slime1_Attack_with_shadow.png",
	"hurt": "res://assets/slime/Slime1_Hurt_with_shadow.png",
	"death": "res://assets/slime/Slime1_Death_with_shadow.png",
}

const MERCHANT_SHEETS := {
	"idle": {
		"path": "res://assets/npc/merchant_idle.png",
		"frames": 5,
		"loop": true,
	},
	"open_shop": {
		"path": "res://assets/npc/open_shop_merchant.png",
		"frames": 6,
		"loop": false,
	},
}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://resources"))
	_save_slime_frames()
	_save_merchant_frames()
	quit()

func _save_slime_frames() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for prefix in SLIME_SHEETS.keys():
		var texture: Texture2D = load(SLIME_SHEETS[prefix])
		if texture == null:
			push_error("Missing slime sheet: %s" % SLIME_SHEETS[prefix])
			continue
		var frame_count := floori(float(texture.get_width()) / float(FRAME_SIZE.x))
		for direction_name in DIRECTION_ROWS.keys():
			var anim_name := "%s_%s" % [prefix, direction_name]
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, _slime_speed(prefix))
			frames.set_animation_loop(anim_name, prefix in ["idle", "walk", "run"])
			_add_row_frames(frames, anim_name, texture, DIRECTION_ROWS[direction_name], frame_count)
	ResourceSaver.save(frames, "res://resources/slime_sprite_frames.tres")

func _save_merchant_frames() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim_name in MERCHANT_SHEETS.keys():
		var data: Dictionary = MERCHANT_SHEETS[anim_name]
		var texture: Texture2D = load(data["path"])
		if texture == null:
			push_error("Missing merchant sheet: %s" % data["path"])
			continue
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, 6.0)
		frames.set_animation_loop(anim_name, bool(data["loop"]))
		_add_row_frames(frames, anim_name, texture, 0, int(data["frames"]))
	ResourceSaver.save(frames, "res://resources/merchant_sprite_frames.tres")

func _add_row_frames(frames: SpriteFrames, anim_name: String, texture: Texture2D, row: int, frame_count: int) -> void:
	for i in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * FRAME_SIZE.x, row * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
		frames.add_frame(anim_name, atlas)

func _slime_speed(prefix: String) -> float:
	match prefix:
		"idle":
			return 5.0
		"walk":
			return 7.0
		"run":
			return 9.0
		"attack":
			return 11.0
		"death":
			return 8.0
		_:
			return 10.0
