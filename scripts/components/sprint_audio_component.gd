class_name SprintAudioComponent extends Node

@export var audio_player_path: NodePath
@export var loop_enabled: bool = false
@export_range(0.0, 5.0, 0.01) var loop_begin_seconds: float = 0.0
@export_range(0.01, 5.0, 0.01) var loop_end_seconds: float = 0.10
@export_range(0.02, 1.0, 0.01) var fade_out_duration: float = 0.18
@export var fade_out_volume_db: float = -42.0

var _audio: AudioStreamPlayer2D
var _base_volume_db: float = 0.0
var _tween: Tween = null

func _ready() -> void:
	_audio = get_node_or_null(audio_player_path) as AudioStreamPlayer2D
	configure_stream()

func configure_stream() -> void:
	if _audio == null or _audio.stream == null:
		return
	_base_volume_db = _audio.volume_db
	_audio.stream = _audio.stream.duplicate()
	_set_loop_enabled(loop_enabled)

func start() -> void:
	if _audio == null:
		return
	_kill_tween()
	_audio.volume_db = _base_volume_db
	_set_loop_enabled(loop_enabled)
	if not _audio.is_playing():
		_audio.play()

func stop() -> void:
	if _audio == null or not _audio.playing:
		return
	_set_loop_enabled(false)
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_audio, "volume_db", fade_out_volume_db, fade_out_duration)
	_tween.tween_callback(_stop_after_fade)

func is_playing() -> bool:
	return _audio != null and _audio.is_playing()

func _set_loop_enabled(enabled: bool) -> void:
	if _audio == null:
		return
	var stream := _audio.stream as AudioStreamWAV
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if enabled else AudioStreamWAV.LOOP_DISABLED
	var loop_points := _loop_sample_range(stream)
	stream.loop_begin = loop_points.x
	stream.loop_end = loop_points.y

func _loop_sample_range(stream: AudioStreamWAV) -> Vector2i:
	if stream == null:
		return Vector2i(0, -1)
	var mix_rate := maxf(float(stream.mix_rate), 1.0)
	var data_frames := 0
	if stream.data.size() > 0:
		var bytes_per_frame := 2
		if stream.stereo:
			bytes_per_frame *= 2
		data_frames = maxi(stream.data.size() / float(bytes_per_frame), 1)
	if data_frames <= 0:
		return Vector2i(0, -1)
	var requested_begin := clampi(roundi(loop_begin_seconds * mix_rate), 0, data_frames - 2)
	var requested_end := clampi(roundi(loop_end_seconds * mix_rate), requested_begin + 1, data_frames - 1)
	return Vector2i(requested_begin, requested_end)

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null

func _stop_after_fade() -> void:
	if _audio == null:
		return
	_audio.stop()
	_audio.volume_db = _base_volume_db
	_tween = null
