class_name PochaEncounter
extends Node3D

signal spooked(spook_count: int)
signal bravery_changed(ratio: float, world_pos: Vector3, is_visible: bool, is_ready: bool)
signal offer_requested
signal need_shell_requested
signal pocha_chatted

enum State {
	HIDDEN_IN_FOG,
	PEEKING,
	BUILDING_BRAVERY,
	SPOOKED_RELOCATE,
	READY_TO_OFFER,
	BEFRIENDED
}

const BRAVERY_REQUIRED := 3.0
const REVEAL_RADIUS := 4.8
const SPOOK_RADIUS := 4.3
const CALM_RADIUS := 3.8
const FAST_SPEED_THRESHOLD := 2.45

var state: int = State.HIDDEN_IN_FOG
var active_pool_idx: int = 0
var bravery_timer: float = 0.0
var spook_count: int = 0
var relocate_timer: float = 0.0

var pool_positions: Array[Vector3] = [
	Vector3(10.5, -0.05, -2.8),
	Vector3(13.6, -0.05, -4.4),
	Vector3(11.4, -0.05, -6.2)
]

var _fog_nodes: Array[Node3D] = []
var _ripple_meshes: Array[MeshInstance3D] = []
var _pocha_sprite: Sprite3D
var _pocha_bubbles: CPUParticles3D
var _interact_area: DioramaInteractable
var _player_ref: DioramaPlayer = null
var _pulse: float = 0.0


func _ready() -> void:
	_build_pools()
	_sync_visuals()


func bind_player(p: DioramaPlayer) -> void:
	_player_ref = p


func _build_pools() -> void:
	for i in pool_positions.size():
		var pos := pool_positions[i]
		# Fog puff cluster
		var fog_root := Node3D.new()
		fog_root.position = pos + Vector3(0, 0.45, 0)
		for j in 3:
			var puff := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.72 if j == 0 else 0.52
			sph.height = 0.65
			puff.mesh = sph
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = Color(0.92, 0.96, 0.98, 0.78)
			fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			puff.material_override = fmat
			puff.position = Vector3((j - 1) * 0.45, (j % 2) * 0.1, (j - 1) * -0.25)
			fog_root.add_child(puff)
		add_child(fog_root)
		_fog_nodes.append(fog_root)

		# Water ripple ring
		var rip := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.42
		torus.outer_radius = 0.50
		rip.mesh = torus
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.85, 0.98, 1.0, 0.75)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rip.material_override = rmat
		rip.position = pos + Vector3(0, 0.06, 0)
		add_child(rip)
		_ripple_meshes.append(rip)

	# Pocha Animated 4-Frame Sprite3D (AI-drawn idle squish/blink)
	_pocha_sprite = Sprite3D.new()
	_pocha_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_pocha_sprite.shaded = true
	_pocha_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_pocha_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_pocha_sprite.pixel_size = 0.0056
	_pocha_sprite.hframes = 4
	_pocha_sprite.vframes = 1
	_pocha_sprite.frame = 0
	_pocha_sprite.texture = LocalizationManager.load_texture_safe("res://assets/sprites/pocha_idle.png")
	_pocha_sprite.position = pool_positions[0] + Vector3(0, 0.62, 0)
	add_child(_pocha_sprite)

	_pocha_bubbles = CPUParticles3D.new()
	_pocha_bubbles.amount = 6
	_pocha_bubbles.lifetime = 1.4
	_pocha_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_pocha_bubbles.emission_sphere_radius = 0.32
	_pocha_bubbles.direction = Vector3(0, 1, 0)
	_pocha_bubbles.spread = 20.0
	_pocha_bubbles.gravity = Vector3(0, 0.25, 0)
	_pocha_bubbles.initial_velocity_min = 0.25
	_pocha_bubbles.initial_velocity_max = 0.45
	var bm := SphereMesh.new()
	bm.radius = 0.055
	bm.height = 0.11
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.75, 0.94, 1.0, 0.72)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = bmat
	_pocha_bubbles.mesh = bm
	add_child(_pocha_bubbles)

	_interact_area = DioramaInteractable.new()
	_interact_area.interact_id = "pocha_npc"
	_interact_area.prompt_key = "ui_prompt_offer_shell"
	_interact_area.position = pool_positions[0]
	_interact_area.set_sparkle_height(1.1)
	add_child(_interact_area)


func set_befriended() -> void:
	state = State.BEFRIENDED
	bravery_timer = BRAVERY_REQUIRED
	active_pool_idx = 0
	_interact_area.prompt_key = "ui_prompt_talk"
	_interact_area.collected = false
	_sync_visuals()
	bravery_changed.emit(1.0, _pocha_sprite.global_position, false, false)


func handle_interact() -> void:
	if state == State.BEFRIENDED:
		pocha_chatted.emit()
	elif state == State.READY_TO_OFFER:
		if GameState.has_item("item_tide_shell"):
			offer_requested.emit()
		else:
			need_shell_requested.emit()


func _process(delta: float) -> void:
	_pulse += delta
	for i in _ripple_meshes.size():
		var r := _ripple_meshes[i]
		var s := 0.85 + 0.35 * sin(_pulse * 2.5 + float(i))
		r.scale = Vector3(s, 1.0, s)

	if _pocha_sprite != null and _pocha_sprite.visible:
		_pocha_sprite.frame = int(_pulse * 4.2) % 4
	if _pocha_bubbles != null:
		_pocha_bubbles.emitting = _pocha_sprite != null and _pocha_sprite.visible
		_pocha_bubbles.position = _pocha_sprite.position + Vector3(0, 0.2, 0)

	if _player_ref != null and GameState.phase == GameState.Phase.EXPLORING:
		step_encounter(
			delta,
			_player_ref.global_position,
			_player_ref.current_speed,
			_player_ref.is_tiptoe,
			GameState.lantern_lit
		)


func step_encounter(delta: float, player_pos: Vector3, player_speed: float, is_tiptoe: bool, lantern_on: bool) -> void:
	if GameState.pocha_befriended and state != State.BEFRIENDED:
		set_befriended()
		return
	if state == State.BEFRIENDED:
		_pocha_sprite.position = pool_positions[0] + Vector3(0, 0.64, 0)
		return

	var active_pos := pool_positions[active_pool_idx]
	var dist := Vector2(player_pos.x - active_pos.x, player_pos.z - active_pos.z).length()

	match state:
		State.SPOOKED_RELOCATE:
			relocate_timer -= delta
			if relocate_timer <= 0.0:
				active_pool_idx = (active_pool_idx + 1) % pool_positions.size()
				state = State.HIDDEN_IN_FOG
				_sync_visuals()
			bravery_changed.emit(0.0, active_pos + Vector3(0, 1.2, 0), false, false)
			return

		State.HIDDEN_IN_FOG:
			if dist <= REVEAL_RADIUS and lantern_on:
				state = State.PEEKING
				bravery_timer = 0.0
				AudioManager.play_sfx("pocha_ripple", 0.05)
				_sync_visuals()
			bravery_changed.emit(0.0, active_pos + Vector3(0, 1.2, 0), false, false)

		State.PEEKING:
			if not lantern_on or dist > REVEAL_RADIUS + 1.2:
				state = State.HIDDEN_IN_FOG
				_sync_visuals()
				bravery_changed.emit(0.0, active_pos + Vector3(0, 1.2, 0), false, false)
				return
			if dist <= SPOOK_RADIUS and player_speed > FAST_SPEED_THRESHOLD and not is_tiptoe:
				_trigger_spook()
				return
			if dist <= CALM_RADIUS and (is_tiptoe or player_speed <= 0.35):
				state = State.BUILDING_BRAVERY
				_sync_visuals()

		State.BUILDING_BRAVERY:
			if not lantern_on or dist > REVEAL_RADIUS + 0.8:
				bravery_timer = maxf(0.0, bravery_timer - delta * 1.2)
				if bravery_timer <= 0.01:
					state = State.HIDDEN_IN_FOG
					_sync_visuals()
				bravery_changed.emit(bravery_timer / BRAVERY_REQUIRED, active_pos + Vector3(0, 1.35, 0), true, false)
				return
			if dist <= SPOOK_RADIUS and player_speed > FAST_SPEED_THRESHOLD and not is_tiptoe:
				_trigger_spook()
				return
			if dist <= CALM_RADIUS and (is_tiptoe or player_speed <= 0.35):
				bravery_timer = minf(BRAVERY_REQUIRED, bravery_timer + delta)
				if bravery_timer >= BRAVERY_REQUIRED:
					state = State.READY_TO_OFFER
					AudioManager.play_sfx("pocha_happy", 0.03)
					_sync_visuals()
			else:
				bravery_timer = maxf(0.0, bravery_timer - delta * 0.6)
			bravery_changed.emit(bravery_timer / BRAVERY_REQUIRED, active_pos + Vector3(0, 1.35, 0), true, state == State.READY_TO_OFFER)

		State.READY_TO_OFFER:
			if dist <= SPOOK_RADIUS and player_speed > FAST_SPEED_THRESHOLD and not is_tiptoe:
				_trigger_spook()
				return
			bravery_changed.emit(1.0, active_pos + Vector3(0, 1.35, 0), true, true)


func _trigger_spook() -> void:
	state = State.SPOOKED_RELOCATE
	bravery_timer = 0.0
	relocate_timer = 1.15
	spook_count += 1
	AudioManager.play_sfx("pocha_spook", 0.06)
	_sync_visuals()
	spooked.emit(spook_count)
	bravery_changed.emit(0.0, pool_positions[active_pool_idx], false, false)


func _sync_visuals() -> void:
	var active_pos := pool_positions[active_pool_idx]
	for i in _fog_nodes.size():
		if state == State.BEFRIENDED:
			_fog_nodes[i].visible = false
		elif i == active_pool_idx and state != State.HIDDEN_IN_FOG and state != State.SPOOKED_RELOCATE:
			_fog_nodes[i].visible = false
		else:
			_fog_nodes[i].visible = true

	_pocha_sprite.position = active_pos + Vector3(0, 0.50 if state == State.PEEKING else 0.64, 0)
	_pocha_sprite.visible = state in [State.PEEKING, State.BUILDING_BRAVERY, State.READY_TO_OFFER, State.BEFRIENDED]

	_interact_area.position = active_pos
	var can_talk := (state == State.READY_TO_OFFER or state == State.BEFRIENDED)
	_interact_area.collected = not can_talk
	_interact_area.prompt_key = "ui_prompt_talk" if state == State.BEFRIENDED else "ui_prompt_offer_shell"
