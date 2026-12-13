class_name NpcAnimator
extends Node3D

var player_ref: Node3D = null
var base_faces_left: bool = true
var anim_fps: float = 3.8

var _sprite: Sprite3D
var _t: float = 0.0
var _steam: CPUParticles3D = null


func setup(sheet_path: String, pixel_sz: float, h_offset: float, faces_left: bool = true, fps: float = 3.8, has_steam: bool = false) -> void:
	base_faces_left = faces_left
	anim_fps = fps

	_sprite = Sprite3D.new()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.pixel_size = pixel_sz
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.texture = LocalizationManager.load_texture_safe(sheet_path)
	_sprite.position = Vector3(0.0, h_offset, 0.0)
	add_child(_sprite)

	if has_steam:
		_steam = CPUParticles3D.new()
		_steam.position = Vector3(-0.22, h_offset + 0.12, 0.12)
		_steam.amount = 6
		_steam.lifetime = 1.6
		_steam.direction = Vector3(0, 1, 0)
		_steam.spread = 14.0
		_steam.gravity = Vector3(0, 0.2, 0)
		_steam.initial_velocity_min = 0.25
		_steam.initial_velocity_max = 0.45
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.98, 0.96, 0.92, 0.48)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = smat
		_steam.mesh = sm
		add_child(_steam)


func _process(delta: float) -> void:
	if _sprite == null:
		return
	_t += delta
	_sprite.frame = int(_t * anim_fps) % 4
	var breath := 1.0 + sin(_t * 2.4) * 0.012
	_sprite.scale = Vector3(1.0, breath, 1.0)

	if player_ref != null:
		var dx := player_ref.global_position.x - global_position.x
		if global_position.distance_to(player_ref.global_position) < 4.8 and absf(dx) > 0.25:
			var want_right := dx > 0.0
			_sprite.flip_h = want_right if base_faces_left else (not want_right)
