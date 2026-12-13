class_name DioramaPlayer
extends CharacterBody3D

signal interact_requested(interactable: DioramaInteractable)
signal nearest_interactable_changed(interactable: DioramaInteractable)
signal lantern_toggled(is_lit: bool)
signal tiptoe_state_changed(is_tiptoe: bool)

const SPEED_NORMAL := 4.4
const SPEED_TIPTOE := 1.85
const ANALOG_TIPTOE_THRESHOLD := 0.55
const IDLE_OPEN_BOOK_DELAY := 0.65

var can_move: bool = false
var is_tiptoe: bool = false
var current_speed: float = 0.0
var virtual_move_vec: Vector2 = Vector2.ZERO

var _sprite: Sprite3D
var _tex_walk_front: Texture2D
var _tex_walk_back: Texture2D
var _tex_idle_front: Texture2D
var _using_back_walk: bool = false
var _sensor: Area3D
var _nearby: Array[DioramaInteractable] = []
var _nearest: DioramaInteractable = null
var _anim_t: float = 0.0
var _idle_t: float = 0.0
var _idle_still_t: float = IDLE_OPEN_BOOK_DELAY
var _turn_squash: float = 1.0
var _step_timer: float = 0.0
var _facing_dir: Vector3 = Vector3(1, 0, 0)
var _ember_ref: EmberFollower = null
var _last_safe_pos: Vector3 = Vector3(-2.0, 0.5, 10.0)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(54.0)
	floor_snap_length = 0.35

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.2
	col.shape = cap
	col.position = Vector3(0, 0.62, 0)
	add_child(col)

	_tex_walk_front = LocalizationManager.load_texture_safe("res://assets/sprites/wren_walk.png")
	_tex_walk_back = LocalizationManager.load_texture_safe("res://assets/sprites/wren_walk_back.png")
	_tex_idle_front = LocalizationManager.load_texture_safe("res://assets/sprites/wren_idle.png")

	_sprite = Sprite3D.new()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.pixel_size = 0.0076
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.texture = _tex_idle_front if _tex_idle_front != null else _tex_walk_front
	_sprite.position = Vector3(0, 0.90, 0)
	add_child(_sprite)

	# Soft contact shadow disc
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.36
	disc.bottom_radius = 0.36
	disc.height = 0.02
	shadow.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.18, 0.14, 0.10, 0.40)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = smat
	shadow.position = Vector3(0, 0.02, 0)
	add_child(shadow)

	_sensor = Area3D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2
	_sensor.monitoring = true
	var scol := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.05
	scol.shape = sph
	_sensor.add_child(scol)
	_sensor.position = Vector3(0, 0.6, 0)
	add_child(_sensor)
	_sensor.area_entered.connect(_on_area_entered)
	_sensor.area_exited.connect(_on_area_exited)


func set_ember_follower(ember: EmberFollower) -> void:
	_ember_ref = ember


func set_virtual_move(vec: Vector2) -> void:
	virtual_move_vec = vec


func rescue_if_fallen() -> void:
	global_position = _last_safe_pos + Vector3(0.0, 0.35, 0.0)
	velocity = Vector3.ZERO


func is_using_back_walk() -> bool:
	return _using_back_walk


func get_anim_frame() -> int:
	return _sprite.frame if _sprite != null else 0


func is_showing_closed_book_walk() -> bool:
	return _sprite != null and _sprite.texture == _tex_walk_front


func is_reading_atlas_idle() -> bool:
	return _sprite != null and _sprite.texture == _tex_idle_front


static func compute_move_params(raw_input: Vector2, tiptoe_held: bool) -> Dictionary:
	var mag := clampf(raw_input.length(), 0.0, 1.0)
	if mag < 0.06:
		return {"dir": Vector2.ZERO, "speed": 0.0, "tiptoe": tiptoe_held}
	var analog_tiptoe := mag < ANALOG_TIPTOE_THRESHOLD
	var tiptoe := tiptoe_held or analog_tiptoe
	var speed := SPEED_TIPTOE if tiptoe else SPEED_NORMAL
	return {"dir": raw_input.normalized(), "speed": speed, "tiptoe": tiptoe}


func _unhandled_input(event: InputEvent) -> void:
	if not can_move:
		return
	if event.is_action_pressed("lantern"):
		toggle_lantern()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		trigger_interact()
		get_viewport().set_input_as_handled()


func toggle_lantern() -> void:
	GameState.lantern_lit = not GameState.lantern_lit
	AudioManager.play_sfx("lantern_glow", 0.05)
	lantern_toggled.emit(GameState.lantern_lit)
	_refresh_nearest()


func trigger_interact() -> void:
	_refresh_nearest()
	if _nearest != null:
		interact_requested.emit(_nearest)


func _physics_process(delta: float) -> void:
	_idle_t += delta
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0

	if can_move:
		var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var combined := virtual_move_vec if virtual_move_vec.length() > kb.length() else kb
		var params := compute_move_params(combined, Input.is_action_pressed("tiptoe"))

		if params["tiptoe"] != is_tiptoe:
			is_tiptoe = params["tiptoe"]
			tiptoe_state_changed.emit(is_tiptoe)

		var dir2: Vector2 = params["dir"]
		var target_speed: float = params["speed"]
		if dir2.length_squared() > 0.001:
			velocity.x = dir2.x * target_speed
			velocity.z = dir2.y * target_speed
			_facing_dir = Vector3(dir2.x, 0.0, dir2.y).normalized()
			if absf(dir2.x) > 0.12:
				var want_flip := dir2.x < 0.0
				if want_flip != _sprite.flip_h:
					_sprite.flip_h = want_flip
					_turn_squash = 0.72
			var want_back := _facing_dir.z < -0.45
			if want_back != _using_back_walk:
				_using_back_walk = want_back
				_sprite.texture = _tex_walk_back if want_back else _tex_walk_front
			if _ember_ref != null:
				_ember_ref.set_facing_dir(_facing_dir)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if is_tiptoe:
			is_tiptoe = false
			tiptoe_state_changed.emit(false)

	move_and_slide()
	if is_on_floor() and global_position.y >= -0.35:
		_last_safe_pos = global_position
	elif global_position.y < -1.2:
		rescue_if_fallen()

	current_speed = Vector2(velocity.x, velocity.z).length()
	GameState.player_position = global_position
	_turn_squash = lerpf(_turn_squash, 1.0, clampf(delta * 14.0, 0.0, 1.0))

	if current_speed > 0.2:
		_idle_still_t = 0.0
		var want_tex: Texture2D = _tex_walk_back if _using_back_walk else _tex_walk_front
		if _sprite.texture != want_tex:
			_sprite.texture = want_tex
		var fps := 5.2 if is_tiptoe else 8.8
		_anim_t += delta * fps
		_sprite.frame = int(_anim_t) % 4
		_sprite.scale = Vector3(_turn_squash, 1.0, 1.0)
		_step_timer -= delta
		if _step_timer <= 0.0 and is_on_floor():
			_step_timer = 0.52 if is_tiptoe else 0.30
			if not is_tiptoe:
				AudioManager.play_sfx("footstep_stone", 0.08)
	else:
		_idle_still_t += delta
		var breath := 1.0 + sin(_idle_t * 2.4) * 0.015
		if not _using_back_walk and _idle_still_t >= IDLE_OPEN_BOOK_DELAY and _tex_idle_front != null:
			if _sprite.texture != _tex_idle_front:
				_sprite.texture = _tex_idle_front
			_sprite.frame = int(_idle_t * 2.2) % 4
		else:
			var stand_tex: Texture2D = _tex_walk_back if _using_back_walk else _tex_walk_front
			if _sprite.texture != stand_tex:
				_sprite.texture = stand_tex
			_sprite.frame = 1
		_sprite.scale = Vector3(_turn_squash, breath, 1.0)
		_step_timer = 0.08

	_refresh_nearest()


func _on_area_entered(area: Area3D) -> void:
	if area is DioramaInteractable and not _nearby.has(area):
		_nearby.append(area)
		_refresh_nearest()


func _on_area_exited(area: Area3D) -> void:
	if area is DioramaInteractable:
		_nearby.erase(area)
		_refresh_nearest()


func _refresh_nearest() -> void:
	var best: DioramaInteractable = null
	var best_d := 999.0
	for item in _nearby:
		if not is_instance_valid(item):
			continue
		if not item.is_available(GameState.lantern_lit):
			continue
		var d := global_position.distance_to(item.global_position)
		if d < best_d:
			best_d = d
			best = item
	if best != _nearest:
		_nearest = best
		nearest_interactable_changed.emit(_nearest)
