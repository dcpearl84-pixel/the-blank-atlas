class_name DioramaCamera
extends Camera3D

enum Mode { TITLE_ORBIT, FOLLOW_GUIDED, SURVEY_PANORAMIC }

var mode: int = Mode.TITLE_ORBIT
var target_node: Node3D = null
var _orbit_angle: float = 0.45
var _look_pos: Vector3 = Vector3(0.0, 2.0, 0.0)


func _ready() -> void:
	fov = 40.0
	near = 0.2
	far = 160.0


func set_mode(new_mode: int) -> void:
	mode = new_mode


func snap_to_follow() -> void:
	if target_node == null:
		return
	var cfg := _get_area_preset(target_node.global_position)
	global_position = target_node.global_position + cfg["offset"]
	_look_pos = target_node.global_position + cfg["look_offset"]
	fov = cfg["fov"]
	look_at(_look_pos, Vector3.UP)


func snap_to_mode(new_mode: int) -> void:
	mode = new_mode
	if mode == Mode.SURVEY_PANORAMIC:
		global_position = Vector3(0.4, 27.5, 25.5)
		_look_pos = Vector3(0.4, 1.5, 2.5)
		fov = 56.0
		look_at(_look_pos, Vector3.UP)


func _process(delta: float) -> void:
	if mode == Mode.TITLE_ORBIT:
		_orbit_angle += delta * 0.16
		var cam_pos := Vector3(-1.5 + sin(_orbit_angle) * 6.5, 10.2 + sin(_orbit_angle * 0.7) * 0.6, 21.5 + cos(_orbit_angle) * 2.0)
		var look_tgt := Vector3(-1.0, 2.8, -5.0)
		global_position = global_position.lerp(cam_pos, clampf(delta * 2.0, 0.0, 1.0))
		_look_pos = _look_pos.lerp(look_tgt, clampf(delta * 2.0, 0.0, 1.0))
		fov = lerpf(fov, 39.0, delta * 2.5)
		look_at(_look_pos, Vector3.UP)
	elif mode == Mode.SURVEY_PANORAMIC:
		var cam_pos := Vector3(0.4, 27.5, 25.5)
		var look_tgt := Vector3(0.4, 1.5, 2.5)
		global_position = global_position.lerp(cam_pos, clampf(delta * 3.0, 0.0, 1.0))
		_look_pos = _look_pos.lerp(look_tgt, clampf(delta * 3.0, 0.0, 1.0))
		fov = lerpf(fov, 56.0, delta * 3.0)
		look_at(_look_pos, Vector3.UP)
	elif mode == Mode.FOLLOW_GUIDED and target_node != null:
		var p := target_node.global_position
		var cfg := _get_area_preset(p)
		var desired_pos: Vector3 = p + (cfg["offset"] as Vector3)
		var desired_look: Vector3 = p + (cfg["look_offset"] as Vector3)
		global_position = global_position.lerp(desired_pos, clampf(delta * 4.2, 0.0, 1.0))
		_look_pos = _look_pos.lerp(desired_look, clampf(delta * 5.0, 0.0, 1.0))
		fov = lerpf(fov, cfg["fov"], delta * 3.0)
		look_at(_look_pos, Vector3.UP)


func _get_area_preset(p: Vector3) -> Dictionary:
	# Guided diorama area framing across Brinewick Coast
	if p.z < -22.0 and p.y > 6.5:
		# Lighthouse Top: elevated overlook showing village below
		return {"offset": Vector3(0.0, 6.4, 10.6), "look_offset": Vector3(0.0, 0.6, 1.2), "fov": 42.0}
	if p.z < -4.0:
		# Lighthouse Path ascent
		return {"offset": Vector3(2.8, 7.0, 8.8), "look_offset": Vector3(0.0, 0.8, -0.4), "fov": 40.0}
	if p.x > 6.5 and p.z < 1.5:
		# Tide Pools
		return {"offset": Vector3(1.5, 6.2, 7.2), "look_offset": Vector3(0.0, 0.5, -0.3), "fov": 37.0}
	if p.x > 5.5:
		# Harbour Pier
		return {"offset": Vector3(2.0, 6.4, 8.0), "look_offset": Vector3(0.0, 0.6, 0.0), "fov": 38.0}
	if p.x < -6.5:
		# Bakery Lane
		return {"offset": Vector3(-1.0, 6.4, 7.6), "look_offset": Vector3(0.0, 0.7, -0.2), "fov": 38.0}
	# Harbour Wall default
	return {"offset": Vector3(0.0, 7.2, 8.6), "look_offset": Vector3(0.0, 0.7, -0.5), "fov": 38.0}
