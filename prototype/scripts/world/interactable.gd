class_name DioramaInteractable
extends Area3D

@export var interact_id: String = ""
@export var prompt_key: String = "ui_prompt_examine"
@export var requires_lantern: bool = false
@export var is_coastal_collectible: bool = false

var collected: bool = false
var _sparkle: MeshInstance3D
var _sparkle_mat: StandardMaterial3D
var _time: float = 0.0
var _base_y: float = 0.9


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.15
	col.shape = sphere
	add_child(col)

	_sparkle = MeshInstance3D.new()
	var oct := SphereMesh.new()
	oct.radius = 0.095
	oct.height = 0.19
	oct.radial_segments = 6
	oct.rings = 3
	_sparkle.mesh = oct
	_sparkle_mat = StandardMaterial3D.new()
	_sparkle_mat.albedo_color = Color(1.0, 0.88, 0.45)
	_sparkle_mat.emission_enabled = true
	_sparkle_mat.emission = Color(1.0, 0.84, 0.35)
	_sparkle_mat.emission_energy_multiplier = 1.6
	_sparkle.material_override = _sparkle_mat
	_sparkle.position = Vector3(0.0, _base_y, 0.0)
	add_child(_sparkle)


func _process(delta: float) -> void:
	_time += delta
	var avail := is_available(GameState.lantern_lit)
	_sparkle.visible = avail
	if not avail:
		return
	var pocha_boost := is_coastal_collectible and GameState.pocha_befriended
	var amp := 0.16 if pocha_boost else 0.10
	_sparkle.position.y = _base_y + sin(_time * 2.6) * amp
	_sparkle.rotation.y += delta * (2.6 if pocha_boost else 1.4)
	var sc := 1.45 if pocha_boost else 1.0
	_sparkle.scale = Vector3.ONE * sc
	if pocha_boost:
		_sparkle_mat.albedo_color = Color(0.55, 0.95, 1.0)
		_sparkle_mat.emission = Color(0.45, 0.92, 1.0)
		_sparkle_mat.emission_energy_multiplier = 2.4
	else:
		_sparkle_mat.albedo_color = Color(1.0, 0.88, 0.45)
		_sparkle_mat.emission = Color(1.0, 0.84, 0.35)
		_sparkle_mat.emission_energy_multiplier = 1.4


func set_sparkle_height(y: float) -> void:
	_base_y = y
	if _sparkle != null:
		_sparkle.position.y = y


func set_collected(flag: bool) -> void:
	collected = flag
	if _sparkle != null:
		_sparkle.visible = not flag


func is_available(lantern_on: bool) -> bool:
	if collected:
		return false
	if requires_lantern and not lantern_on:
		return false
	return true
