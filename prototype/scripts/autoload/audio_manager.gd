extends Node

var _ambient_player: AudioStreamPlayer
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active_idx: int = 0
var _current_bgm_id: String = ""
var _bgm_tween: Tween = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _sfx_cursor: int = 0


func _ready() -> void:
	_ambient_player = AudioStreamPlayer.new()
	add_child(_ambient_player)
	for i in 2:
		var bp := AudioStreamPlayer.new()
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_apply_volumes()
	start_ambient()


func _exit_tree() -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
		_bgm_tween = null
	if _ambient_player != null:
		_ambient_player.stop()
		_ambient_player.stream = null
	for bp in _bgm_players:
		bp.stop()
		bp.stream = null
	for p in _sfx_players:
		p.stop()
		p.stream = null
	_streams.clear()


func _load_wav(name_id: String) -> AudioStream:
	if _streams.has(name_id):
		return _streams[name_id]
	var res_path := "res://assets/audio/%s.wav" % name_id
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is AudioStream:
			_streams[name_id] = res
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var wav := AudioStreamWAV.load_from_file(abs_path)
		if wav != null:
			_streams[name_id] = wav
			return wav
	return null


func start_ambient() -> void:
	var stream := _load_wav("ocean_ambient")
	if stream == null:
		return
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_ambient_player.stream = stream
	_apply_volumes()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_ambient_player.play()


func play_bgm(track_id: String, fade_sec: float = 1.4) -> void:
	if track_id.is_empty():
		return
	if _current_bgm_id == track_id and _bgm_players[_bgm_active_idx].playing:
		return
	var stream := _load_wav(track_id)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)

	_current_bgm_id = track_id
	var old_idx := _bgm_active_idx
	var new_idx := 1 - old_idx
	_bgm_active_idx = new_idx

	var old_p := _bgm_players[old_idx]
	var new_p := _bgm_players[new_idx]
	new_p.stream = stream
	var target_db := _get_bgm_target_db()

	if DisplayServer.get_name().to_lower().contains("headless"):
		new_p.volume_db = target_db
		old_p.stop()
		return

	new_p.volume_db = -45.0
	new_p.play()

	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(new_p, "volume_db", target_db, maxf(0.2, fade_sec)).set_trans(Tween.TRANS_SINE)
	if old_p.playing:
		_bgm_tween.tween_property(old_p, "volume_db", -45.0, maxf(0.2, fade_sec)).set_trans(Tween.TRANS_SINE)
		_bgm_tween.chain().tween_callback(func(): old_p.stop())


func get_current_bgm_id() -> String:
	return _current_bgm_id


func play_sfx(name_id: String, pitch_variance: float = 0.04) -> void:
	if GameState.sfx_volume <= 0.01:
		return
	var stream := _load_wav(name_id)
	if stream == null:
		return
	var p := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(0.001, GameState.sfx_volume))
	p.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		p.play()


func set_ambient_volume(val: float) -> void:
	GameState.ambient_volume = clampf(val, 0.0, 1.0)
	_apply_volumes()


func set_bgm_volume(val: float) -> void:
	GameState.bgm_volume = clampf(val, 0.0, 1.0)
	_apply_volumes()


func set_sfx_volume(val: float) -> void:
	GameState.sfx_volume = clampf(val, 0.0, 1.0)
	_apply_volumes()


func _get_bgm_target_db() -> float:
	if GameState.bgm_volume <= 0.01:
		return -80.0
	return linear_to_db(maxf(0.0005, GameState.bgm_volume * 0.55))


func _apply_volumes() -> void:
	if _ambient_player != null:
		_ambient_player.volume_db = linear_to_db(maxf(0.0005, GameState.ambient_volume * 0.42))
	if not _bgm_players.is_empty():
		var active_p := _bgm_players[_bgm_active_idx]
		if active_p.playing:
			active_p.volume_db = _get_bgm_target_db()
