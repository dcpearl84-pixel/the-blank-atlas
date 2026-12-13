class_name EmberFollower
extends Node3D

var target_player: Node3D = null
var _sprite: Sprite3D
var _light: OmniLight3D
var _particles: CPUParticles3D
var _anim_t: float = 0.0
var _idle_t: float = 0.0
var _last_facing: Vector3 = Vector3(1, 0, 0)
var _shader_lantern_radius: float = 1.8


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.pixel_size = 0.0062
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 1
	_sprite.texture = LocalizationManager.load_texture_safe("res://assets/sprites/ember_trot.png")
	_sprite.position = Vector3(0.0, 0.72, 0.0)
	add_child(_sprite)

	# Soft contact shadow disc
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.28
	disc.bottom_radius = 0.28
	disc.height = 0.02
	shadow.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.18, 0.14, 0.10, 0.35)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = smat
	shadow.position = Vector3(0, 0.02, 0)
	add_child(shadow)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.78, 0.42)
	_light.omni_range = 2.6
	_light.light_energy = 0.7
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.75, 0.0)
	add_child(_light)

	_particles = CPUParticles3D.new()
	_particles.amount = 10
	_particles.lifetime = 0.9
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = 0.25
	_particles.direction = Vector3(0, 1, 0)
	_particles.spread = 28.0
	_particles.gravity = Vector3(0, 0.4, 0)
	_particles.initial_velocity_min = 0.35
	_particles.initial_velocity_max = 0.75
	_particles.scale_amount_min = 0.04
	_particles.scale_amount_max = 0.09
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var pmat := StandardMaterial3D.new()
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.84, 0.38, 0.9)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = pmat
	_particles.mesh = quad
	_particles.position = Vector3(0.0, 0.65, 0.0)
	add_child(_particles)


func set_facing_dir(dir: Vector3) -> void:
	if dir.length_squared() > 0.02:
		_last_facing = dir.normalized()


func _process(delta: float) -> void:
	_idle_t += delta
	var lit := GameState.lantern_lit
	_light.omni_range = lerpf(_light.omni_range, 6.8 if lit else 2.6, delta * 5.0)
	_light.light_energy = lerpf(_light.light_energy, 2.35 if lit else 0.70, delta * 5.0)
	_particles.emitting = lit
	_shader_lantern_radius = lerpf(_shader_lantern_radius, 5.8 if lit else 1.8, delta * 6.0)
	RenderingServer.global_shader_parameter_set("ember_light_pos", global_position + Vector3(0.0, 0.7, 0.0))
	RenderingServer.global_shader_parameter_set("ember_light_radius", _shader_lantern_radius)

	if target_player == null:
		return

	var side := Vector3(-_last_facing.z, 0.0, _last_facing.x).normalized()
	var desired: Vector3
	if lit:
		desired = target_player.global_position + _last_facing * 0.95 + side * 0.55
	else:
		desired = target_player.global_position - _last_facing * 1.15 + side * 0.65

	global_position = global_position.lerp(desired, clampf(delta * 4.8, 0.0, 1.0))
	var moving_dist := Vector2(desired.x - global_position.x, desired.z - global_position.z).length()

	if moving_dist > 0.14:
		_anim_t += delta * 9.5
		_sprite.frame = int(_anim_t) % 4
		_sprite.scale = Vector3.ONE
	else:
		_sprite.frame = 1 if int(_idle_t * 2.4) % 2 == 0 else 3
		_sprite.scale = Vector3(1.0, 1.0 + sin(_idle_t * 2.8) * 0.018, 1.0)

	var dx := desired.x - global_position.x
	if absf(dx) > 0.04:
		_sprite.flip_h = dx < 0.0
	else:
		_sprite.flip_h = _last_facing.x < -0.15
