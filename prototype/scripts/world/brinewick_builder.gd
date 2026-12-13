class_name BrinewickWorld3D
extends Node3D

signal interactable_triggered(interactable: DioramaInteractable)
signal third_step_stumbled
signal keeper_echo_entered

var player: DioramaPlayer
var ember: EmberFollower
var camera: DioramaCamera
var pocha: PochaEncounter

var _restoration_shader: Shader
var _water_shader: Shader
var _sun: DirectionalLight3D
var _bakery_sign_label: Label3D
var _bakery_sign_board_mat: ShaderMaterial
var _ferry_bell_pivot: Node3D
var _lighthouse_beam: Node3D
var _third_step_broken_mesh: MeshInstance3D
var _third_step_fixed_mesh: MeshInstance3D
var _keeper_echo_node: Node3D
var _gull_nodes: Array[Node3D] = []
var _tree_crowns: Array[Node3D] = []
var _npc_animators: Array[NpcAnimator] = []
var _lantern_emissive_mats: Array[ShaderMaterial] = []
var _interactables: Dictionary = {}
var _time: float = 0.0
var _stumble_area: Area3D
var _echo_area: Area3D
var _title_showcase: bool = false
var _boat_node: Node3D
var _pennant_node: Node3D
var _mote_particles: CPUParticles3D
var _textures: Dictionary = {}


func _ready() -> void:
	_restoration_shader = load("res://shaders/diorama_restoration.gdshader")
	_water_shader = load("res://shaders/coastal_water.gdshader")
	for tid in ["grass", "cobble", "stone", "timber", "shingles", "plaster"]:
		_textures[tid] = LocalizationManager.load_texture_safe("res://assets/textures/tex_%s.png" % tid)

	_build_environment()
	_build_ocean()
	_build_terrain()
	_build_harbour_wall()
	_build_bakery_lane()
	_build_harbour_pier()
	_build_tide_pools()
	_build_lighthouse_and_stairs()
	_build_gull_cliffs()
	_build_actors()

	sync_with_game_state()


func _make_mat(col: Color, rough: float = 0.86, always_restored: bool = false, em_col: Color = Color.BLACK, em_str: float = 0.0, tex_id: String = "", tex_scale: float = 0.24, tex_strength: float = 0.78) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _restoration_shader
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("always_restored", 1.0 if always_restored else 0.0)
	m.set_shader_parameter("emission_color", em_col)
	m.set_shader_parameter("emission_strength", em_str)
	if not tex_id.is_empty() and _textures.has(tex_id) and _textures[tex_id] != null:
		m.set_shader_parameter("detail_tex", _textures[tex_id])
		m.set_shader_parameter("use_detail_tex", 1.0)
		m.set_shader_parameter("tex_scale", tex_scale)
		m.set_shader_parameter("tex_strength", tex_strength)
	return m


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, with_collision: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	if with_collision:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _add_guard_wall(pos: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)


func _add_flush_ramp_z(cx: float, z_bot: float, y_bot: float, z_top: float, y_top: float, width: float, mat: Material) -> void:
	var h := 0.21
	var rise := y_top - y_bot
	var run := z_bot - z_top
	var slope_len := sqrt(rise * rise + run * run)
	var L := slope_len + 0.45
	var theta := atan2(rise, run)
	var z_mid := z_top + 0.5 * L * cos(theta)
	var y_mid := y_top - 0.5 * L * sin(theta)
	var cz := z_mid - h * sin(theta)
	var cy := y_mid - h * cos(theta)
	_add_box(self, Vector3(cx, cy, cz), Vector3(width, h * 2.0, L), mat, true, Vector3(rad_to_deg(theta), 0.0, 0.0))


func _add_flush_ramp_x(cz: float, x_low: float, y_low: float, x_high: float, y_high: float, depth: float, mat: Material) -> void:
	var h := 0.21
	var dir_down := signf(x_low - x_high)
	var rise := y_high - y_low
	var run := absf(x_low - x_high)
	var slope_len := sqrt(rise * rise + run * run)
	var L := slope_len + 0.45
	var theta := atan2(rise, run)
	var x_mid := x_high + dir_down * 0.5 * L * cos(theta)
	var y_mid := y_high - 0.5 * L * sin(theta)
	var cx := x_mid - dir_down * h * sin(theta)
	var cy := y_mid - h * cos(theta)
	_add_box(self, Vector3(cx, cy, cz), Vector3(L, h * 2.0, depth), mat, true, Vector3(0.0, 0.0, -dir_down * rad_to_deg(theta)))


func _add_cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, with_collision: bool = true, segs: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	if with_collision:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(top_r, bot_r)
		cyl.height = h
		cs.shape = cyl
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _add_sphere(parent: Node3D, pos: Vector3, scale_v: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_boulder_cluster(pos: Vector3, scale_mul: float, rock_mat: Material, moss_mat: Material = null) -> void:
	_add_sphere(self, pos, Vector3(1.25, 0.78, 1.05) * scale_mul, rock_mat, Vector3(8, 25, -6))
	_add_sphere(self, pos + Vector3(0.55, -0.15, 0.35) * scale_mul, Vector3(0.85, 0.55, 0.80) * scale_mul, rock_mat, Vector3(-12, 48, 10))
	if moss_mat != null:
		_add_sphere(self, pos + Vector3(-0.1, 0.30, 0.05) * scale_mul, Vector3(0.95, 0.30, 0.80) * scale_mul, moss_mat, Vector3(4, 15, 0))


func _add_tree(parent: Node3D, pos: Vector3, scale_mul: float = 1.0) -> void:
	var trunk_mat := _make_mat(Color(0.54, 0.39, 0.27), 0.9, false, Color.BLACK, 0.0, "timber", 0.55, 0.72)
	var leaf_a := _make_mat(Color(0.42, 0.67, 0.40), 0.86, false, Color.BLACK, 0.0, "grass", 0.45, 0.68)
	var leaf_b := _make_mat(Color(0.35, 0.58, 0.34), 0.88, false, Color.BLACK, 0.0, "grass", 0.45, 0.68)
	var leaf_c := _make_mat(Color(0.52, 0.74, 0.44), 0.85, false, Color.BLACK, 0.0, "grass", 0.45, 0.65)

	var t := Node3D.new()
	t.position = pos
	t.scale = Vector3.ONE * scale_mul
	parent.add_child(t)

	# Tapered trunk + 3 root buttresses
	_add_cyl(t, Vector3(0, 0.70, 0), 0.13, 0.24, 1.4, trunk_mat, false, 9)
	for r in 3:
		var ang := r * TAU / 3.0 + 0.4
		_add_cyl(t, Vector3(cos(ang) * 0.18, 0.16, sin(ang) * 0.18), 0.06, 0.14, 0.42, trunk_mat, false, 6, Vector3(sin(ang) * 24, 0, -cos(ang) * 24))

	# Billowing 6-sphere storybook watercolor canopy
	var crown := Node3D.new()
	crown.position = Vector3(0, 1.65, 0)
	t.add_child(crown)
	_add_sphere(crown, Vector3(0.0, 0.25, 0.0), Vector3(1.55, 1.25, 1.50), leaf_a)
	_add_sphere(crown, Vector3(-0.55, -0.05, 0.25), Vector3(1.10, 0.92, 1.05), leaf_b)
	_add_sphere(crown, Vector3(0.58, -0.08, 0.18), Vector3(1.08, 0.90, 1.02), leaf_b)
	_add_sphere(crown, Vector3(0.10, -0.04, -0.56), Vector3(1.12, 0.92, 1.05), leaf_b)
	_add_sphere(crown, Vector3(-0.18, 0.68, 0.15), Vector3(1.02, 0.84, 0.98), leaf_c)
	_add_sphere(crown, Vector3(0.28, 0.56, -0.18), Vector3(0.88, 0.74, 0.88), leaf_c)
	_tree_crowns.append(crown)


func _add_lantern_post(parent: Node3D, pos: Vector3) -> void:
	var post_mat := _make_mat(Color(0.32, 0.25, 0.20), 0.78, false, Color.BLACK, 0.0, "timber", 0.5, 0.55)
	var glow_mat := _make_mat(Color(1.0, 0.85, 0.45), 0.3, false, Color(1.0, 0.76, 0.32), 0.0)
	_lantern_emissive_mats.append(glow_mat)
	_add_cyl(parent, pos + Vector3(0, 0.85, 0), 0.06, 0.09, 1.7, post_mat, false, 8)
	_add_box(parent, pos + Vector3(0.22, 1.62, 0), Vector3(0.45, 0.07, 0.07), post_mat, false)
	_add_box(parent, pos + Vector3(0.38, 1.44, 0), Vector3(0.22, 0.28, 0.22), glow_mat, false)
	_add_box(parent, pos + Vector3(0.38, 1.60, 0), Vector3(0.28, 0.05, 0.28), post_mat, false)


func _register_interactable(id: String, pos: Vector3, prompt_key: String, req_lantern: bool = false, coastal: bool = false, sparkle_h: float = 1.0) -> DioramaInteractable:
	var inter := DioramaInteractable.new()
	inter.interact_id = id
	inter.prompt_key = prompt_key
	inter.requires_lantern = req_lantern
	inter.is_coastal_collectible = coastal
	inter.position = pos
	add_child(inter)
	inter.set_sparkle_height(sparkle_h)
	_interactables[id] = inter
	return inter


func _add_npc_standee(parent: Node3D, pos: Vector3, sheet_path: String, pixel_sz: float, h_offset: float, has_steam: bool = false) -> NpcAnimator:
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.34
	disc.bottom_radius = 0.34
	disc.height = 0.02
	shadow.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.18, 0.14, 0.10, 0.38)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = smat
	shadow.position = pos + Vector3(0, 0.03, 0)
	parent.add_child(shadow)

	var anim := NpcAnimator.new()
	anim.position = pos
	parent.add_child(anim)
	anim.setup(sheet_path, pixel_sz, h_offset, true, 3.6, has_steam)
	_npc_animators.append(anim)
	return anim


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psky := ProceduralSkyMaterial.new()
	psky.sky_top_color = Color(0.46, 0.66, 0.80)
	psky.sky_horizon_color = Color(0.89, 0.84, 0.74)
	psky.ground_bottom_color = Color(0.55, 0.53, 0.48)
	psky.ground_horizon_color = Color(0.84, 0.79, 0.70)
	sky.sky_material = psky
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.86
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.83, 0.74)
	env.ambient_light_energy = 0.34
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.83, 0.76)
	env.fog_density = 0.0042
	we.environment = env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.92, 0.78)
	_sun.light_energy = 0.82
	_sun.shadow_enabled = true
	_sun.rotation_degrees = Vector3(-46.0, -34.0, 0.0)
	add_child(_sun)


func _build_ocean() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(180.0, 180.0)
	pm.subdivide_width = 36
	pm.subdivide_depth = 36
	sea.mesh = pm
	var wmat := ShaderMaterial.new()
	wmat.shader = _water_shader
	sea.material_override = wmat
	sea.position = Vector3(0, -0.35, -6)
	add_child(sea)


func _build_terrain() -> void:
	var earth_mat := _make_mat(Color(0.64, 0.56, 0.48), 0.92, false, Color.BLACK, 0.0, "stone", 0.25, 0.82)
	var grass_mat := _make_mat(Color(0.58, 0.76, 0.48), 0.88, false, Color.BLACK, 0.0, "grass", 0.22, 0.86)
	var moss_mat := _make_mat(Color(0.46, 0.66, 0.40), 0.88, false, Color.BLACK, 0.0, "grass", 0.28, 0.82)
	var sand_mat := _make_mat(Color(0.86, 0.79, 0.64), 0.90, false, Color.BLACK, 0.0, "plaster", 0.25, 0.68)
	var cobble_mat := _make_mat(Color(0.80, 0.73, 0.63), 0.85, false, Color.BLACK, 0.0, "cobble", 0.34, 0.88)

	# Main coastal village diorama base: X [-15..+7], Z [-1.5..+12.5], top Y = 0.43
	_add_box(self, Vector3(-4.0, -0.6, 5.5), Vector3(22.0, 2.0, 14.0), earth_mat, true)
	_add_box(self, Vector3(-4.0, 0.36, 5.5), Vector3(21.6, 0.14, 13.6), grass_mat, true)

	# Bakery terrace: X [-15.5..-6.5], Z [-2.3..+8.3], top Y = 0.85
	_add_box(self, Vector3(-11.0, 0.55, 3.0), Vector3(9.0, 0.55, 10.6), earth_mat, true)
	_add_box(self, Vector3(-11.0, 0.78, 3.0), Vector3(8.8, 0.14, 10.4), grass_mat, true)
	# Flush ramp from Harbour to Bakery
	_add_flush_ramp_x(5.0, -4.2, 0.43, -6.5, 0.85, 4.6, cobble_mat)

	# Cobblestone village path visuals
	_add_box(self, Vector3(-3.0, 0.44, 7.6), Vector3(11.0, 0.05, 2.4), cobble_mat, false)
	_add_box(self, Vector3(-1.5, 0.44, 3.8), Vector3(2.8, 0.05, 8.4), cobble_mat, false)
	_add_box(self, Vector3(-8.5, 0.86, 4.6), Vector3(4.5, 0.05, 2.4), cobble_mat, false)

	# Tide Pools sandy shore shelf (East): X [+4.9..+16.1], Z [-8.5..+6.8], top Y = -0.075
	_add_box(self, Vector3(10.5, -0.75, -0.85), Vector3(11.2, 1.35, 15.3), sand_mat, true)
	_add_flush_ramp_x(2.65, 9.4, -0.075, 6.95, 0.43, 8.3, sand_mat)

	# Organic coastal cliff buttresses & boulders softening outer rectangular corners (non-colliding!)
	_add_boulder_cluster(Vector3(-15.1, -0.2, 11.8), 1.6, earth_mat, moss_mat)
	_add_boulder_cluster(Vector3(-15.2, -0.1, -1.8), 1.8, earth_mat, moss_mat)
	_add_boulder_cluster(Vector3(-9.5, -0.2, -1.8), 1.4, earth_mat, moss_mat)
	_add_boulder_cluster(Vector3(6.8, -0.25, 12.1), 1.5, earth_mat, moss_mat)
	_add_boulder_cluster(Vector3(15.9, -0.35, 6.6), 1.4, earth_mat, null)
	_add_boulder_cluster(Vector3(16.0, -0.35, -8.3), 1.7, earth_mat, null)
	_add_boulder_cluster(Vector3(5.0, -0.35, -8.3), 1.5, earth_mat, moss_mat)
	_add_boulder_cluster(Vector3(2.8, -0.25, -1.8), 1.3, earth_mat, moss_mat)

	# Continuous perimeter guard walls along every outer shoreline
	_add_guard_wall(Vector3(-15.2, 2.0, 5.2), Vector3(0.6, 5.0, 15.8))
	_add_guard_wall(Vector3(-4.0, 2.0, 12.25), Vector3(22.8, 5.0, 0.6))
	_add_guard_wall(Vector3(7.0, 2.0, 10.8), Vector3(0.6, 5.0, 3.4))
	_add_guard_wall(Vector3(10.1, 2.0, 9.35), Vector3(6.8, 5.0, 0.5))
	_add_guard_wall(Vector3(13.35, 2.0, 7.8), Vector3(0.5, 5.0, 3.4))
	_add_guard_wall(Vector3(14.7, 2.0, 6.75), Vector3(3.2, 5.0, 0.5))
	_add_guard_wall(Vector3(16.05, 2.0, -0.85), Vector3(0.6, 5.0, 15.6))
	_add_guard_wall(Vector3(10.5, 2.0, -8.55), Vector3(11.6, 5.0, 0.6))
	_add_guard_wall(Vector3(4.85, 2.0, -5.0), Vector3(0.6, 5.0, 7.2))
	_add_guard_wall(Vector3(-9.3, 2.0, -1.65), Vector3(12.4, 5.0, 0.6))
	_add_guard_wall(Vector3(2.6, 2.0, -1.65), Vector3(5.2, 5.0, 0.6))


func _build_harbour_wall() -> void:
	var stone_mat := _make_mat(Color(0.72, 0.66, 0.59), 0.88, false, Color.BLACK, 0.0, "stone", 0.30, 0.85)
	var wood_mat := _make_mat(Color(0.66, 0.49, 0.33), 0.85, false, Color.BLACK, 0.0, "timber", 0.35, 0.78)
	var bowl_mat := _make_mat(Color(0.58, 0.36, 0.20), 0.72)
	var soup_mat := _make_mat(Color(0.95, 0.78, 0.42), 0.4, false, Color(1.0, 0.84, 0.45), 0.35)
	var fox_stone_mat := _make_mat(Color(0.96, 0.62, 0.24), 0.4, true, Color(1.0, 0.65, 0.2), 1.4)

	# Harbour stone parapet along south/front edge with coping capstones
	_add_box(self, Vector3(-2.0, 0.75, 11.4), Vector3(12.0, 0.72, 0.6), stone_mat, true)
	_add_box(self, Vector3(-2.0, 1.14, 11.4), Vector3(12.3, 0.14, 0.76), stone_mat, false)
	for px in [-7.2, -3.5, 0.5, 3.8]:
		_add_box(self, Vector3(px, 0.82, 11.4), Vector3(0.75, 0.88, 0.78), stone_mat, false)

	# Mrs. Wen's steaming soup bowl resting on the wall
	_add_cyl(self, Vector3(-1.2, 1.28, 11.35), 0.24, 0.16, 0.18, bowl_mat, false, 12)
	_add_cyl(self, Vector3(-1.2, 1.36, 11.35), 0.20, 0.20, 0.04, soup_mat, false, 12)
	_register_interactable("soup_bowl", Vector3(-1.2, 0.6, 10.6), "ui_prompt_examine", false, false, 1.25)

	# Crate + barrel + lantern post
	_add_box(self, Vector3(-4.4, 0.72, 10.5), Vector3(0.7, 0.62, 0.7), wood_mat, true)
	_add_cyl(self, Vector3(-5.2, 0.75, 10.6), 0.24, 0.26, 0.66, wood_mat, false, 10)
	_add_lantern_post(self, Vector3(-4.2, 0.42, 8.6))
	_add_tree(self, Vector3(-7.0, 0.42, 10.2), 0.95)

	# Harbour flower bush tufts & coastal signpost
	var bush_mat := _make_mat(Color(0.38, 0.60, 0.36), 0.88, false, Color.BLACK, 0.0, "grass", 0.5, 0.7)
	var flower_mat := _make_mat(Color(0.95, 0.78, 0.45), 0.7)
	for bpos in [Vector3(-5.8, 0.54, 10.9), Vector3(1.8, 0.54, 10.9), Vector3(3.8, 0.54, 9.6)]:
		_add_sphere(self, bpos, Vector3(0.68, 0.45, 0.62), bush_mat)
		_add_sphere(self, bpos + Vector3(0.22, -0.05, 0.15), Vector3(0.45, 0.35, 0.42), bush_mat)
		_add_box(self, bpos + Vector3(0.08, 0.20, 0.05), Vector3(0.09, 0.09, 0.09), flower_mat, false)
	_add_cyl(self, Vector3(0.6, 1.05, 6.2), 0.06, 0.07, 1.25, wood_mat, false, 6)
	_add_box(self, Vector3(0.6, 1.48, 6.2), Vector3(0.62, 0.22, 0.08), wood_mat, false, Vector3(0, 14, 0))

	# Hidden Fox-Mark engraved on west harbour pillar
	_add_box(self, Vector3(-6.6, 1.0, 11.2), Vector3(0.9, 1.2, 0.85), stone_mat, true)
	_add_box(self, Vector3(-6.6, 1.1, 10.75), Vector3(0.32, 0.32, 0.06), fox_stone_mat, false)
	_register_interactable("item_fox_rubbing", Vector3(-6.6, 0.6, 10.2), "ui_prompt_pick_up", true, false, 1.25)


func _build_bakery_lane() -> void:
	var stone_mat := _make_mat(Color(0.70, 0.64, 0.56), 0.88, false, Color.BLACK, 0.0, "stone", 0.35, 0.85)
	var wall_mat := _make_mat(Color(0.94, 0.89, 0.81), 0.88, false, Color.BLACK, 0.0, "plaster", 0.35, 0.72)
	var roof_mat := _make_mat(Color(0.80, 0.45, 0.34), 0.80, false, Color.BLACK, 0.0, "shingles", 0.38, 0.86)
	var wood_mat := _make_mat(Color(0.56, 0.39, 0.25), 0.84, false, Color.BLACK, 0.0, "timber", 0.42, 0.82)
	var dark_wood := _make_mat(Color(0.36, 0.25, 0.17), 0.85, false, Color.BLACK, 0.0, "timber", 0.42, 0.75)
	var awning_a := _make_mat(Color(0.30, 0.58, 0.66), 0.78)
	var awning_b := _make_mat(Color(0.95, 0.90, 0.80), 0.78)
	var shutter_mat := _make_mat(Color(0.28, 0.46, 0.56), 0.80)
	var win_mat := _make_mat(Color(1.0, 0.86, 0.50), 0.3, false, Color(1.0, 0.78, 0.36), 0.9)
	_lantern_emissive_mats.append(win_mat)

	# Detailed Half-Timbered Bakery Cottage
	_add_box(self, Vector3(-11.8, 1.04, 1.6), Vector3(4.85, 0.48, 4.05), stone_mat, false) # Stone plinth
	_add_box(self, Vector3(-11.8, 2.25, 1.6), Vector3(4.6, 2.5, 3.8), wall_mat, true)     # Plaster walls
	# Exposed half-timber corner posts & crossbeam
	for cx in [-14.05, -9.55]:
		for cz in [-0.25, 3.45]:
			_add_box(self, Vector3(cx, 2.35, cz), Vector3(0.20, 2.6, 0.20), dark_wood, false)
	_add_box(self, Vector3(-11.8, 3.48, 3.48), Vector3(4.7, 0.16, 0.16), dark_wood, false)
	_add_box(self, Vector3(-11.8, 2.02, 3.50), Vector3(4.65, 0.12, 0.10), dark_wood, false)

	# Pitched Shingle Gable Roof + Ridge Beam + Gable Triangles
	_add_box(self, Vector3(-11.8, 4.10, 0.68), Vector3(5.3, 0.26, 2.7), roof_mat, false, Vector3(-32, 0, 0))
	_add_box(self, Vector3(-11.8, 4.10, 2.52), Vector3(5.3, 0.26, 2.7), roof_mat, false, Vector3(32, 0, 0))
	_add_box(self, Vector3(-11.8, 4.82, 1.60), Vector3(5.4, 0.18, 0.20), dark_wood, false)
	# Gable side walls
	_add_box(self, Vector3(-14.05, 3.92, 1.60), Vector3(0.14, 1.05, 2.2), wall_mat, false)
	_add_box(self, Vector3(-9.55, 3.92, 1.60), Vector3(0.14, 1.05, 2.2), wall_mat, false)

	# Stone Chimney + Brick Cap + Rising Smoke
	_add_box(self, Vector3(-13.3, 4.8, 1.1), Vector3(0.76, 1.9, 0.76), stone_mat, false)
	_add_box(self, Vector3(-13.3, 5.76, 1.1), Vector3(0.90, 0.16, 0.90), roof_mat, false)
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(-13.3, 5.95, 1.1)
	smoke.amount = 8
	smoke.lifetime = 2.6
	smoke.direction = Vector3(0.15, 1.0, -0.08)
	smoke.spread = 14.0
	smoke.gravity = Vector3(0.1, 0.25, 0.0)
	smoke.initial_velocity_min = 0.55
	smoke.initial_velocity_max = 0.85
	var smesh := SphereMesh.new()
	smesh.radius = 0.22
	smesh.height = 0.38
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.96, 0.94, 0.90, 0.42)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smesh.material = smat
	smoke.mesh = smesh
	add_child(smoke)

	# Door Frame, Recessed Timber Door, Windows + Shutters + Flowerboxes
	_add_box(self, Vector3(-11.4, 1.65, 3.53), Vector3(1.12, 1.75, 0.16), dark_wood, false)
	_add_box(self, Vector3(-11.4, 1.62, 3.57), Vector3(0.90, 1.60, 0.12), wood_mat, false)
	for wx in [-12.95, -10.05]:
		_add_box(self, Vector3(wx, 2.28, 3.54), Vector3(0.92, 0.92, 0.14), dark_wood, false)
		_add_box(self, Vector3(wx, 2.28, 3.56), Vector3(0.76, 0.76, 0.14), win_mat, false)
		_add_box(self, Vector3(wx - 0.54, 2.28, 3.54), Vector3(0.22, 0.82, 0.10), shutter_mat, false)
		_add_box(self, Vector3(wx + 0.54, 2.28, 3.54), Vector3(0.22, 0.82, 0.10), shutter_mat, false)
		_add_box(self, Vector3(wx, 1.76, 3.66), Vector3(0.88, 0.20, 0.26), dark_wood, false)
		_add_sphere(self, Vector3(wx - 0.2, 1.92, 3.68), Vector3(0.26, 0.18, 0.22), _make_mat(Color(0.92, 0.48, 0.42), 0.7))
		_add_sphere(self, Vector3(wx + 0.2, 1.92, 3.68), Vector3(0.26, 0.18, 0.22), _make_mat(Color(0.96, 0.82, 0.42), 0.7))

	# Striped Fabric Bakery Awning + Timber Brackets
	for i in 5:
		var aw_mat := awning_a if i % 2 == 0 else awning_b
		_add_box(self, Vector3(-12.5 + i * 0.55, 2.66, 4.05), Vector3(0.55, 0.14, 1.25), aw_mat, false, Vector3(18, 0, 0))
	_add_box(self, Vector3(-12.6, 2.38, 3.85), Vector3(0.10, 0.10, 0.95), dark_wood, false, Vector3(-28, 0, 0))
	_add_box(self, Vector3(-10.2, 2.38, 3.85), Vector3(0.10, 0.10, 0.95), dark_wood, false, Vector3(-28, 0, 0))

	# Flour barrels beside bakery door
	_add_cyl(self, Vector3(-13.6, 1.18, 3.9), 0.24, 0.26, 0.65, wood_mat, false, 10)
	_add_cyl(self, Vector3(-14.1, 1.12, 4.3), 0.22, 0.24, 0.54, wood_mat, false, 10)

	# Bakery Sign Board
	_bakery_sign_board_mat = _make_mat(Color(0.84, 0.75, 0.60), 0.8, false, Color.BLACK, 0.0, "timber", 0.5, 0.5)
	_add_box(self, Vector3(-9.4, 2.1, 3.8), Vector3(1.5, 0.72, 0.14), _bakery_sign_board_mat, false)
	_add_cyl(self, Vector3(-9.4, 1.4, 3.8), 0.08, 0.09, 1.3, wood_mat, true, 8)
	_bakery_sign_label = Label3D.new()
	_bakery_sign_label.text = "..."
	_bakery_sign_label.font = LocalizationManager.get_ui_font()
	_bakery_sign_label.pixel_size = 0.0065
	_bakery_sign_label.font_size = 24
	_bakery_sign_label.modulate = Color(0.28, 0.19, 0.12)
	_bakery_sign_label.outline_size = 0
	_bakery_sign_label.position = Vector3(-9.4, 2.1, 3.89)
	add_child(_bakery_sign_label)
	_register_interactable("bakery_sign", Vector3(-9.4, 0.9, 4.3), "ui_prompt_examine", false, false, 1.35)

	# Wooden bench + Mrs. Wen's Recipe Card
	_add_box(self, Vector3(-13.2, 1.05, 5.4), Vector3(1.7, 0.36, 0.68), wood_mat, true)
	_add_box(self, Vector3(-13.0, 1.26, 5.4), Vector3(0.32, 0.04, 0.24), _make_mat(Color(0.98, 0.94, 0.82), 0.6, true), false)
	_register_interactable("item_recipe_card", Vector3(-13.0, 0.9, 5.4), "ui_prompt_pick_up", false, false, 1.1)

	# Mrs. Wen Animated NPC
	_add_npc_standee(self, Vector3(-10.8, 0.84, 4.9), "res://assets/sprites/mrs_wen_idle.png", 0.0074, 0.86, true)
	_register_interactable("mrs_wen_npc", Vector3(-10.8, 0.9, 4.9), "ui_prompt_talk", false, false, 2.0)

	_add_lantern_post(self, Vector3(-8.4, 0.84, 3.2))
	_add_tree(self, Vector3(-14.2, 0.84, 1.0), 1.15)
	_add_tree(self, Vector3(-8.6, 0.84, 0.6), 0.95)

	# Neighbouring slate-blue coastal cottage with stone plinth & timber trim
	var blue_roof_mat := _make_mat(Color(0.32, 0.52, 0.62), 0.80, false, Color.BLACK, 0.0, "shingles", 0.42, 0.75)
	_add_box(self, Vector3(-7.8, 0.98, -0.7), Vector3(2.45, 0.36, 2.15), stone_mat, false)
	_add_box(self, Vector3(-7.8, 1.82, -0.7), Vector3(2.3, 1.85, 2.0), wall_mat, true)
	_add_box(self, Vector3(-7.8, 2.95, -1.15), Vector3(2.75, 0.22, 1.45), blue_roof_mat, false, Vector3(-30, 0, 0))
	_add_box(self, Vector3(-7.8, 2.95, -0.25), Vector3(2.75, 0.22, 1.45), blue_roof_mat, false, Vector3(30, 0, 0))
	_add_box(self, Vector3(-7.8, 3.36, -0.70), Vector3(2.8, 0.14, 0.14), dark_wood, false)
	_add_box(self, Vector3(-7.8, 1.88, 0.33), Vector3(0.74, 0.74, 0.10), dark_wood, false)
	_add_box(self, Vector3(-7.8, 1.88, 0.35), Vector3(0.58, 0.58, 0.10), win_mat, false)


func _build_harbour_pier() -> void:
	var timber_mat := _make_mat(Color(0.68, 0.52, 0.36), 0.86, false, Color.BLACK, 0.0, "timber", 0.35, 0.86)
	var dark_wood := _make_mat(Color(0.42, 0.30, 0.20), 0.86, false, Color.BLACK, 0.0, "timber", 0.35, 0.82)
	var brass_mat := _make_mat(Color(0.85, 0.68, 0.30), 0.38)

	# Pier deck extending east over water
	_add_box(self, Vector3(9.4, 0.24, 7.8), Vector3(7.8, 0.30, 3.0), timber_mat, true)
	_add_flush_ramp_x(7.8, 6.2, 0.39, 5.0, 0.43, 2.9, timber_mat)
	_add_box(self, Vector3(9.4, 0.05, 6.2), Vector3(7.8, 0.44, 1.1), timber_mat, true, Vector3(-14, 0, 0))

	# Pilings, bracing beams & railings
	for px in [7.2, 9.6, 12.2]:
		_add_cyl(self, Vector3(px, -0.35, 6.45), 0.15, 0.17, 1.85, dark_wood, false, 8)
		_add_cyl(self, Vector3(px, -0.35, 9.15), 0.15, 0.17, 1.85, dark_wood, false, 8)
	_add_box(self, Vector3(9.7, 0.05, 6.45), Vector3(5.6, 0.16, 0.16), dark_wood, false)
	_add_box(self, Vector3(9.7, 0.05, 9.15), Vector3(5.6, 0.16, 0.16), dark_wood, false)
	_add_box(self, Vector3(10.1, 0.68, 9.2), Vector3(6.2, 0.10, 0.12), dark_wood, false)

	# Ferry Bell Arch & swinging bell
	_add_cyl(self, Vector3(12.4, 1.25, 6.9), 0.09, 0.11, 2.0, dark_wood, false, 8)
	_add_cyl(self, Vector3(12.4, 1.25, 8.7), 0.09, 0.11, 2.0, dark_wood, false, 8)
	_add_box(self, Vector3(12.4, 2.22, 7.8), Vector3(0.20, 0.18, 2.1), dark_wood, false)

	_ferry_bell_pivot = Node3D.new()
	_ferry_bell_pivot.position = Vector3(12.4, 2.15, 7.8)
	add_child(_ferry_bell_pivot)
	_add_cyl(_ferry_bell_pivot, Vector3(0, -0.28, 0), 0.14, 0.28, 0.42, brass_mat, false, 12)
	_register_interactable("ferry_bell", Vector3(12.0, 0.4, 7.8), "ui_prompt_examine", false, false, 1.5)

	# Brass Ferry Token on pier bollard
	_add_cyl(self, Vector3(10.6, 0.62, 6.6), 0.16, 0.18, 0.55, dark_wood, false, 8)
	_register_interactable("item_ferry_token", Vector3(10.6, 0.4, 6.6), "ui_prompt_pick_up", false, true, 1.15)

	# Kaia Animated NPC
	_add_npc_standee(self, Vector3(8.5, 0.38, 7.1), "res://assets/sprites/kaia_idle.png", 0.0076, 0.92, false)
	_register_interactable("kaia_npc", Vector3(8.5, 0.4, 7.1), "ui_prompt_talk", false, false, 2.08)

	_add_lantern_post(self, Vector3(7.2, 0.38, 6.6))

	# Handcrafted Curved-Hull Coastal Sailboat moored south of pier
	var sail_mat := _make_mat(Color(0.95, 0.91, 0.82), 0.82, false, Color.BLACK, 0.0, "plaster", 0.5, 0.5)
	var pennant_mat := _make_mat(Color(0.28, 0.62, 0.72), 0.75)
	_boat_node = Node3D.new()
	_boat_node.position = Vector3(10.8, -0.18, 11.5)
	_boat_node.rotation_degrees = Vector3(0, -14, 0)
	add_child(_boat_node)

	# Curved hull deck + tapered bow prow + gunwale rails + interior benches
	_add_box(_boat_node, Vector3(-0.1, 0.0, 0.0), Vector3(2.1, 0.44, 1.05), timber_mat, false)
	_add_cyl(_boat_node, Vector3(1.15, 0.04, 0.0), 0.08, 0.54, 0.50, timber_mat, false, 8, Vector3(0, 0, -90)) # Tapered prow
	_add_box(_boat_node, Vector3(-1.22, 0.06, 0.0), Vector3(0.28, 0.48, 0.90), dark_wood, false) # Stern transom
	_add_box(_boat_node, Vector3(-0.1, 0.24, 0.50), Vector3(2.15, 0.12, 0.10), dark_wood, false) # Gunwale
	_add_box(_boat_node, Vector3(-0.1, 0.24, -0.50), Vector3(2.15, 0.12, 0.10), dark_wood, false)
	_add_box(_boat_node, Vector3(-0.55, 0.24, 0.0), Vector3(0.30, 0.08, 0.92), dark_wood, false) # Thwart 1
	_add_box(_boat_node, Vector3(0.45, 0.24, 0.0), Vector3(0.30, 0.08, 0.92), dark_wood, false)  # Thwart 2
	# Mast, boom & curved multi-panel billowing sail
	_add_cyl(_boat_node, Vector3(0.05, 1.35, 0.0), 0.05, 0.07, 2.5, dark_wood, false, 8)
	_add_cyl(_boat_node, Vector3(-0.48, 0.65, 0.0), 0.04, 0.04, 1.3, dark_wood, false, 6, Vector3(0, 0, 90))
	_add_box(_boat_node, Vector3(-0.32, 1.48, 0.08), Vector3(0.95, 1.48, 0.05), sail_mat, false, Vector3(0, 12, 0))
	_add_box(_boat_node, Vector3(-0.62, 1.32, 0.16), Vector3(0.55, 1.15, 0.05), sail_mat, false, Vector3(0, 22, 0))
	_pennant_node = Node3D.new()
	_pennant_node.position = Vector3(0.05, 2.55, 0.0)
	_boat_node.add_child(_pennant_node)
	_add_box(_pennant_node, Vector3(-0.22, 0.0, 0.0), Vector3(0.42, 0.12, 0.03), pennant_mat, false)


func _build_tide_pools() -> void:
	var rock_mat := _make_mat(Color(0.64, 0.60, 0.56), 0.90, false, Color.BLACK, 0.0, "stone", 0.35, 0.85)
	var pool_mat := _make_mat(Color(0.30, 0.72, 0.78), 0.25, false, Color(0.22, 0.60, 0.68), 0.22)

	var centers := [Vector3(10.5, -0.06, -2.8), Vector3(13.6, -0.06, -4.4), Vector3(11.4, -0.06, -6.2)]
	for c in centers:
		_add_cyl(self, c + Vector3(0, -0.02, 0), 1.35, 1.45, 0.14, rock_mat, false, 14)
		_add_cyl(self, c + Vector3(0, 0.02, 0), 1.05, 1.05, 0.12, pool_mat, false, 14)

	_add_boulder_cluster(Vector3(8.5, 0.15, -1.6), 0.95, rock_mat, null)
	_add_boulder_cluster(Vector3(14.8, 0.22, -2.2), 1.15, rock_mat, null)
	_register_interactable("item_tide_shell", Vector3(8.8, 0.05, -0.4), "ui_prompt_pick_up", false, true, 0.95)

	pocha = PochaEncounter.new()
	add_child(pocha)


func _build_lighthouse_and_stairs() -> void:
	var stone_mat := _make_mat(Color(0.72, 0.67, 0.60), 0.88, false, Color.BLACK, 0.0, "stone", 0.32, 0.86)
	var cliff_mat := _make_mat(Color(0.58, 0.50, 0.42), 0.92, false, Color.BLACK, 0.0, "stone", 0.24, 0.88)
	var grass_mat := _make_mat(Color(0.56, 0.75, 0.46), 0.88, false, Color.BLACK, 0.0, "grass", 0.24, 0.86)
	var red_band_mat := _make_mat(Color(0.78, 0.35, 0.28), 0.78, false, Color.BLACK, 0.0, "plaster", 0.40, 0.65)
	var white_band_mat := _make_mat(Color(0.94, 0.91, 0.85), 0.78, false, Color.BLACK, 0.0, "plaster", 0.40, 0.65)
	var dark_iron := _make_mat(Color(0.24, 0.23, 0.24), 0.6)
	var wood_mat := _make_mat(Color(0.52, 0.36, 0.23), 0.84, false, Color.BLACK, 0.0, "timber", 0.4, 0.8)
	var brass_mat := _make_mat(Color(0.84, 0.67, 0.30), 0.35, true)
	var beacon_mat := _make_mat(Color(1.0, 0.89, 0.52), 0.2, false, Color(1.0, 0.82, 0.38), 1.6)
	_lantern_emissive_mats.append(beacon_mat)

	# Causeway: X [-3.2..+0.2], Z [-8.2..+0.2], top Y = 0.44
	_add_box(self, Vector3(-1.5, -0.40, -4.0), Vector3(3.4, 1.68, 8.8), stone_mat, true)
	_add_box(self, Vector3(-1.5, 0.44, -4.0), Vector3(3.6, 0.10, 8.8), stone_mat, false)
	_add_box(self, Vector3(-3.25, 0.68, -4.8), Vector3(0.28, 0.44, 6.8), stone_mat, false)
	_add_box(self, Vector3(0.25, 0.68, -4.8), Vector3(0.28, 0.44, 6.8), stone_mat, false)
	_add_guard_wall(Vector3(-3.3, 2.2, -4.8), Vector3(0.4, 4.5, 7.2))
	_add_guard_wall(Vector3(0.3, 2.2, -4.8), Vector3(0.4, 4.5, 7.2))

	# Flight 1 (flush top at Z=-13.4, Y=4.10)
	_add_flush_ramp_z(-1.5, -7.1, 0.44, -13.4, 4.10, 3.4, stone_mat)
	_add_guard_wall(Vector3(-3.3, 3.8, -10.4), Vector3(0.4, 5.5, 7.6))
	_add_guard_wall(Vector3(0.3, 3.8, -10.4), Vector3(0.4, 5.5, 7.6))
	# Stone side coping walls + boulders flanking Flight 1
	_add_box(self, Vector3(-3.25, 2.40, -10.3), Vector3(0.30, 0.55, 7.4), stone_mat, false, Vector3(30.5, 0, 0))
	_add_box(self, Vector3(0.25, 2.40, -10.3), Vector3(0.30, 0.55, 7.4), stone_mat, false, Vector3(30.5, 0, 0))
	_add_boulder_cluster(Vector3(-3.8, 0.5, -9.0), 1.3, cliff_mat, grass_mat)
	_add_boulder_cluster(Vector3(1.1, 0.6, -11.5), 1.4, cliff_mat, grass_mat)

	for s in 12:
		var t := float(s) / 11.0
		var sp := Vector3(-1.5, lerpf(0.46, 3.88, t), lerpf(-7.3, -13.25, t))
		if s == 2:
			_third_step_broken_mesh = _add_box(self, sp + Vector3(0.12, -0.14, 0.0), Vector3(2.8, 0.28, 0.72), stone_mat, false, Vector3(6, 0, -8))
			_third_step_fixed_mesh = _add_box(self, sp, Vector3(3.0, 0.34, 0.85), _make_mat(Color(0.84, 0.75, 0.56), 0.7, true, Color.BLACK, 0.0, "stone", 0.35, 0.7), false)
			_third_step_fixed_mesh.visible = false
			_register_interactable("third_step", sp + Vector3(0, 0.35, 0), "ui_prompt_examine", false, false, 1.0)
			_stumble_area = Area3D.new()
			_stumble_area.collision_layer = 0
			_stumble_area.collision_mask = 1
			var sc := CollisionShape3D.new()
			var ss := SphereShape3D.new()
			ss.radius = 1.25
			sc.shape = ss
			_stumble_area.add_child(sc)
			_stumble_area.position = sp + Vector3(0, 0.6, 0)
			add_child(_stumble_area)
			_stumble_area.body_entered.connect(_on_third_step_entered)
		else:
			_add_box(self, sp, Vector3(3.0, 0.34, 0.82), stone_mat, false)

	# Mid-Landing Platform: X [-3.3..+2.7], Z [-16.8..-13.4], top Y = 4.10
	_add_box(self, Vector3(-0.3, 2.05, -15.1), Vector3(6.0, 4.10, 3.4), cliff_mat, true)
	_add_box(self, Vector3(-0.3, 4.06, -15.1), Vector3(6.1, 0.14, 3.5), stone_mat, false)
	_add_guard_wall(Vector3(-3.35, 5.2, -15.1), Vector3(0.4, 4.0, 3.8))
	_add_guard_wall(Vector3(2.75, 5.2, -15.1), Vector3(0.4, 4.0, 3.8))
	_add_guard_wall(Vector3(1.4, 5.2, -13.45), Vector3(2.9, 4.0, 0.4))
	_add_guard_wall(Vector3(-2.05, 5.2, -16.75), Vector3(2.8, 4.0, 0.4))
	_register_interactable("item_lens_shard", Vector3(1.8, 4.15, -15.0), "ui_prompt_pick_up", false, true, 0.95)

	# Flight 2 (flush top at Z=-22.68, Y=7.84)
	_add_flush_ramp_z(0.9, -16.4, 4.10, -22.68, 7.84, 3.2, stone_mat)
	_add_guard_wall(Vector3(-0.75, 7.4, -19.5), Vector3(0.4, 5.5, 7.8))
	_add_guard_wall(Vector3(2.55, 7.4, -19.5), Vector3(0.4, 5.5, 7.8))
	_add_box(self, Vector3(-0.75, 6.12, -19.5), Vector3(0.28, 0.55, 7.4), stone_mat, false, Vector3(31.0, 0, 0))
	_add_box(self, Vector3(2.55, 6.12, -19.5), Vector3(0.28, 0.55, 7.4), stone_mat, false, Vector3(31.0, 0, 0))
	for s in 12:
		var t := float(s) / 11.0
		var sp := Vector3(0.9, lerpf(4.12, 7.62, t), lerpf(-16.6, -22.5, t))
		_add_box(self, sp, Vector3(2.8, 0.34, 0.82), stone_mat, false)

	# Lighthouse Crag & Summit Deck: center (0.0, 7.84, -28.0), radius = 5.4m
	_add_cyl(self, Vector3(0.0, 3.6, -28.0), 5.3, 6.8, 8.2, cliff_mat, false, 18)
	_add_cyl(self, Vector3(0.0, 3.6, -28.0), 4.6, 4.6, 8.0, cliff_mat, true, 12)
	_add_cyl(self, Vector3(0.0, 7.72, -28.0), 5.4, 5.4, 0.24, grass_mat, true, 18)
	_add_boulder_cluster(Vector3(-5.8, 0.2, -26.5), 1.9, cliff_mat, grass_mat)
	_add_boulder_cluster(Vector3(5.6, 0.3, -29.2), 1.8, cliff_mat, grass_mat)

	# Summit stone parapet + guard segments
	for i in 16:
		var ang := (float(i) / 16.0) * TAU
		var px := sin(ang) * 5.15
		var pz := -28.0 + cos(ang) * 5.15
		if pz > -23.6 and absf(px - 0.9) < 1.85:
			continue
		_add_box(self, Vector3(px, 8.3, pz), Vector3(1.9, 0.9, 0.45), stone_mat, true, Vector3(0, rad_to_deg(ang), 0))
		_add_guard_wall(Vector3(px, 9.2, pz), Vector3(2.3, 3.0, 0.6), Vector3(0, rad_to_deg(ang), 0))

	# Detailed Lighthouse Tower at (0, 7.8, -30.0)
	_add_cyl(self, Vector3(0.0, 8.15, -30.0), 1.95, 2.15, 0.70, stone_mat, false, 16) # Stone plinth
	_add_cyl(self, Vector3(0.0, 9.60, -30.0), 1.55, 1.85, 2.8, white_band_mat, true, 16)
	_add_cyl(self, Vector3(0.0, 11.7, -30.0), 1.38, 1.55, 1.5, red_band_mat, false, 16)
	_add_cyl(self, Vector3(0.0, 13.0, -30.0), 1.24, 1.38, 1.2, white_band_mat, false, 16)
	# Lighthouse arched wooden entrance door
	_add_box(self, Vector3(0.0, 8.70, -28.22), Vector3(0.95, 1.35, 0.28), stone_mat, false)
	_add_box(self, Vector3(0.0, 8.65, -28.14), Vector3(0.68, 1.15, 0.20), wood_mat, false)
	# Wrought-iron balcony ring & rail posts below lantern room
	_add_cyl(self, Vector3(0.0, 13.68, -30.0), 1.54, 1.44, 0.16, dark_iron, false, 16)
	for p in 12:
		var pang := (float(p) / 12.0) * TAU
		_add_cyl(self, Vector3(sin(pang) * 1.46, 13.98, -30.0 + cos(pang) * 1.46), 0.04, 0.04, 0.48, dark_iron, false, 6)
	# Lantern cupola + iron mullions + red conical roof + brass finial
	_add_cyl(self, Vector3(0.0, 14.3, -30.0), 1.12, 1.12, 1.05, beacon_mat, false, 14)
	for m in 8:
		var mang := (float(m) / 8.0) * TAU
		_add_cyl(self, Vector3(sin(mang) * 1.13, 14.3, -30.0 + cos(mang) * 1.13), 0.04, 0.04, 1.08, dark_iron, false, 6)
	_add_cyl(self, Vector3(0.0, 15.15, -30.0), 0.12, 1.38, 0.92, red_band_mat, false, 14)
	_add_cyl(self, Vector3(0.0, 15.72, -30.0), 0.03, 0.12, 0.35, brass_mat, false, 8)

	# Rotating light beam cone
	_lighthouse_beam = Node3D.new()
	_lighthouse_beam.position = Vector3(0.0, 14.3, -30.0)
	add_child(_lighthouse_beam)
	var beam_mesh := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 2.6
	cone.height = 14.0
	beam_mesh.mesh = cone
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.92, 0.62, 0.18)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mesh.material_override = bmat
	beam_mesh.rotation_degrees = Vector3(84, 0, 0)
	beam_mesh.position = Vector3(0, -0.6, 7.2)
	_lighthouse_beam.add_child(beam_mesh)

	# Keeper Memory Echo translucent lantern
	_keeper_echo_node = Node3D.new()
	_keeper_echo_node.position = Vector3(-2.4, 7.9, -27.0)
	add_child(_keeper_echo_node)
	var echo_mat := StandardMaterial3D.new()
	echo_mat.albedo_color = Color(1.0, 0.85, 0.45, 0.55)
	echo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	echo_mat.emission_enabled = true
	echo_mat.emission = Color(1.0, 0.82, 0.42)
	echo_mat.emission_energy_multiplier = 1.6
	var elantern := MeshInstance3D.new()
	var ebox := BoxMesh.new()
	ebox.size = Vector3(0.32, 0.48, 0.32)
	elantern.mesh = ebox
	elantern.material_override = echo_mat
	elantern.position = Vector3(0, 0.85, 0)
	_keeper_echo_node.add_child(elantern)

	_echo_area = Area3D.new()
	_echo_area.collision_layer = 0
	_echo_area.collision_mask = 1
	var ec := CollisionShape3D.new()
	var es := SphereShape3D.new()
	es.radius = 2.5
	ec.shape = es
	_echo_area.add_child(ec)
	_echo_area.position = Vector3(0.0, 8.2, -26.8)
	add_child(_echo_area)
	_echo_area.body_entered.connect(_on_keeper_echo_entered)

	# Survey Point brass compass pedestal
	_add_cyl(self, Vector3(0.0, 8.35, -26.2), 0.38, 0.46, 1.0, stone_mat, true, 12)
	_add_cyl(self, Vector3(0.0, 8.90, -26.2), 0.42, 0.42, 0.12, brass_mat, false, 12)
	_register_interactable("survey_point", Vector3(0.0, 7.9, -26.2), "ui_prompt_survey", false, false, 1.55)


func _build_gull_cliffs() -> void:
	var cliff_mat := _make_mat(Color(0.60, 0.52, 0.44), 0.90, false, Color.BLACK, 0.0, "stone", 0.25, 0.86)
	var grass_mat := _make_mat(Color(0.55, 0.74, 0.45), 0.88, false, Color.BLACK, 0.0, "grass", 0.25, 0.85)
	var wood_mat := _make_mat(Color(0.56, 0.40, 0.26), 0.86, false, Color.BLACK, 0.0, "timber", 0.4, 0.8)

	_add_cyl(self, Vector3(-25.0, 2.2, -10.5), 3.6, 5.2, 6.2, cliff_mat, false, 12)
	_add_cyl(self, Vector3(-25.0, 5.35, -10.5), 3.7, 3.7, 0.22, grass_mat, false, 12)
	_add_cyl(self, Vector3(-29.0, 1.4, -5.5), 2.4, 3.6, 4.6, cliff_mat, false, 10)
	_add_cyl(self, Vector3(-29.0, 3.75, -5.5), 2.5, 2.5, 0.20, grass_mat, false, 10)
	_add_boulder_cluster(Vector3(-23.5, 0.0, -7.5), 1.9, cliff_mat, grass_mat)

	_add_cyl(self, Vector3(-14.6, 1.2, -0.4), 0.12, 0.14, 1.1, wood_mat, false, 6)
	_add_cyl(self, Vector3(-13.4, 1.2, -1.2), 0.12, 0.14, 1.1, wood_mat, false, 6)
	_register_interactable("gull_cliffs", Vector3(-13.8, 0.9, -0.4), "ui_prompt_examine", false, false, 1.2)

	var gull_mat := _make_mat(Color(0.95, 0.94, 0.91), 0.6)
	for i in 3:
		var g := Node3D.new()
		g.position = Vector3(-24.0, 8.2 + i * 0.7, -9.0)
		add_child(g)
		_add_box(g, Vector3(-0.28, 0, 0), Vector3(0.52, 0.04, 0.18), gull_mat, false, Vector3(0, 0, 14))
		_add_box(g, Vector3(0.28, 0, 0), Vector3(0.52, 0.04, 0.18), gull_mat, false, Vector3(0, 0, -14))
		_gull_nodes.append(g)


func _build_actors() -> void:
	player = DioramaPlayer.new()
	player.position = GameState.player_position
	add_child(player)
	player.interact_requested.connect(func(inter): interactable_triggered.emit(inter))

	ember = EmberFollower.new()
	ember.position = player.position + Vector3(-1.1, 0.0, 0.6)
	add_child(ember)
	ember.target_player = player
	player.set_ember_follower(ember)

	for npc in _npc_animators:
		npc.player_ref = player

	camera = DioramaCamera.new()
	add_child(camera)
	camera.target_node = player

	if pocha != null:
		pocha.bind_player(player)

	# Warm golden harbor sun-motes
	_mote_particles = CPUParticles3D.new()
	_mote_particles.position = Vector3(0.0, 2.2, 3.0)
	_mote_particles.amount = 24
	_mote_particles.lifetime = 4.2
	_mote_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_mote_particles.emission_box_extents = Vector3(14.0, 1.5, 10.0)
	_mote_particles.direction = Vector3(0.2, 0.6, 0.1)
	_mote_particles.spread = 35.0
	_mote_particles.gravity = Vector3(0, 0.05, 0)
	_mote_particles.initial_velocity_min = 0.2
	_mote_particles.initial_velocity_max = 0.45
	var mm := QuadMesh.new()
	mm.size = Vector2(0.11, 0.11)
	var mmat := StandardMaterial3D.new()
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color(1.0, 0.88, 0.48, 0.72)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.material = mmat
	_mote_particles.mesh = mm
	add_child(_mote_particles)


func _process(delta: float) -> void:
	_time += delta
	var show_lit := GameState.is_coast_restored or _title_showcase
	if _mote_particles != null:
		_mote_particles.emitting = show_lit
	if _boat_node != null:
		_boat_node.position.y = -0.18 + sin(_time * 1.4) * 0.05
		_boat_node.rotation.z = sin(_time * 1.1) * 0.045
	if _pennant_node != null:
		_pennant_node.rotation.y = sin(_time * 5.2) * 0.25
	for i in _tree_crowns.size():
		_tree_crowns[i].rotation.z = sin(_time * 1.6 + float(i) * 1.3) * 0.035
	if _lighthouse_beam != null:
		_lighthouse_beam.visible = show_lit
		_lighthouse_beam.rotation.y += delta * 0.45
	if _ferry_bell_pivot != null:
		if show_lit:
			_ferry_bell_pivot.rotation.z = sin(_time * 2.3) * 0.18
		else:
			_ferry_bell_pivot.rotation.z = 0.0
	for i in _gull_nodes.size():
		var ang := _time * 0.45 + float(i) * 2.1
		_gull_nodes[i].position.x = -24.5 + cos(ang) * 4.5
		_gull_nodes[i].position.z = -9.5 + sin(ang) * 4.0
		_gull_nodes[i].rotation.y = -ang


func _on_third_step_entered(body: Node3D) -> void:
	if body == player and not GameState.spent_ink_props.get("third_step", false) and GameState.phase == GameState.Phase.EXPLORING:
		third_step_stumbled.emit()


func _on_keeper_echo_entered(body: Node3D) -> void:
	if body == player and not GameState.keeper_memory_seen and GameState.phase == GameState.Phase.EXPLORING:
		keeper_echo_entered.emit()


func get_landmark_world_positions() -> Dictionary:
	return {
		"landmark_bakery": Vector3(-11.8, 3.6, 1.8),
		"landmark_bell": Vector3(12.4, 2.0, 7.8),
		"landmark_pools": Vector3(11.8, 0.3, -4.2)
	}


func set_title_showcase_mode(enabled: bool) -> void:
	_title_showcase = enabled
	if enabled:
		RenderingServer.global_shader_parameter_set("restoration_wave_active", 0.0)
		RenderingServer.global_shader_parameter_set("restoration_origin", Vector3(0.0, 7.8, -28.0))
		RenderingServer.global_shader_parameter_set("restoration_radius", 68.0)
		for m in _lantern_emissive_mats:
			m.set_shader_parameter("emission_strength", 1.35)
		if _bakery_sign_label != null:
			_bakery_sign_label.text = "Brinewick Bakery\n潮風パン屋"
	else:
		sync_with_game_state()


func sync_with_game_state() -> void:
	_title_showcase = false
	RenderingServer.global_shader_parameter_set("restoration_wave_active", 0.0)
	if GameState.is_coast_restored:
		RenderingServer.global_shader_parameter_set("restoration_origin", Vector3(0.0, 7.8, -28.0))
		RenderingServer.global_shader_parameter_set("restoration_radius", 68.0)
	else:
		RenderingServer.global_shader_parameter_set("restoration_origin", Vector3(-2.0, 0.4, 10.0))
		RenderingServer.global_shader_parameter_set("restoration_radius", 6.5)

	for m in _lantern_emissive_mats:
		m.set_shader_parameter("emission_strength", 1.35 if GameState.is_coast_restored else 0.25)

	var sign_restored := GameState.is_coast_restored or bool(GameState.spent_ink_props.get("bakery_sign", false))
	if _bakery_sign_label != null:
		_bakery_sign_label.text = ("Brinewick Bakery\n潮風パン屋" if sign_restored else "...")
	if _bakery_sign_board_mat != null:
		_bakery_sign_board_mat.set_shader_parameter("always_restored", 1.0 if sign_restored else 0.0)

	var step_repaired := bool(GameState.spent_ink_props.get("third_step", false))
	if _third_step_broken_mesh != null:
		_third_step_broken_mesh.visible = not step_repaired
	if _third_step_fixed_mesh != null:
		_third_step_fixed_mesh.visible = step_repaired

	if _keeper_echo_node != null:
		_keeper_echo_node.visible = not GameState.is_coast_restored

	for item_id in GameState.ITEM_ORDER:
		if _interactables.has(item_id):
			_interactables[item_id].set_collected(bool(GameState.collected_ever.get(item_id, false)))

	if _interactables.has("survey_point"):
		_interactables["survey_point"].set_collected(GameState.is_coast_restored)

	if pocha != null and GameState.pocha_befriended:
		pocha.set_befriended()

	if player != null:
		player.global_position = GameState.player_position


func play_restoration_wave() -> void:
	RenderingServer.global_shader_parameter_set("restoration_origin", Vector3(0.0, 7.8, -28.0))
	RenderingServer.global_shader_parameter_set("restoration_radius", 0.0)
	RenderingServer.global_shader_parameter_set("restoration_wave_active", 1.0)
	AudioManager.play_sfx("ink_restore", 0.0)
	var tw := create_tween()
	tw.tween_method(
		func(r: float): RenderingServer.global_shader_parameter_set("restoration_radius", r),
		0.0,
		68.0,
		4.4
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(1.5).timeout
	AudioManager.play_sfx("ferry_bell", 0.02)
	await tw.finished
	var fade_tw := create_tween()
	fade_tw.tween_method(
		func(w: float): RenderingServer.global_shader_parameter_set("restoration_wave_active", w),
		1.0,
		0.0,
		0.8
	)
	await fade_tw.finished
	GameState.mark_coast_restored()
	sync_with_game_state()
