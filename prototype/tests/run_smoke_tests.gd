extends SceneTree

var _failures: Array[String] = []


func _initialize() -> void:
	_run_async()


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT FAILED: " + msg)


func _run_async() -> void:
	await process_frame
	await process_frame

	var loc := root.get_node("LocalizationManager")
	var gs := root.get_node("GameState")
	var sm := root.get_node("SaveManager")

	# 1. Fonts & Glyphs
	var sb_font: Font = loc.get_storybook_font()
	var ui_font: Font = loc.get_ui_font()
	_assert(sb_font != null, "Storybook font loaded")
	_assert(ui_font != null, "UI font loaded")
	if ui_font != null:
		_assert(ui_font.has_char(ord("A")), "UI font supports ASCII")
		_assert(ui_font.has_char(0x7A7A), "UI font supports Japanese kanji 空")

	# 2. Bilingual Completeness, Exact 3-Column CSV Parity & Dialogue Key Audit
	var csv_file := FileAccess.open("res://data/localization.csv", FileAccess.READ)
	_assert(csv_file != null, "localization.csv readable")
	if csv_file != null:
		var line_num := 0
		while not csv_file.eof_reached():
			var cols: PackedStringArray = csv_file.get_csv_line()
			line_num += 1
			if cols.size() == 1 and cols[0].strip_edges().is_empty():
				continue
			_assert(cols.size() == 3, "CSV row %d must have exactly 3 columns (got %d: %s)" % [line_num, cols.size(), str(cols)])
		csv_file.close()

	loc.set_locale("ja")
	_assert(loc.tr_key("spr_pocha_bio").begins_with("「波と波のあいだの"), "Pocha JA bio displays Japanese text (got: %s)" % loc.tr_key("spr_pocha_bio"))
	loc.set_locale("en")

	var all_keys: Array = loc.get_all_keys()
	_assert(all_keys.size() >= 100, "Localization table has >= 100 keys (got %d)" % all_keys.size())
	for k in all_keys:
		var row: Dictionary = loc.get_raw_entry(k)
		_assert(not str(row.get("en", "")).strip_edges().is_empty(), "Missing EN for key: " + k)
		_assert(not str(row.get("ja", "")).strip_edges().is_empty(), "Missing JA for key: " + k)

	var dlg_scripts := load("res://data/dialogue_scripts.gd")
	for dk in dlg_scripts.get_all_referenced_text_keys():
		_assert(loc.has_key(dk), "Dialogue references missing key: " + dk)

	for iid in gs.ITEM_ORDER:
		_assert(loc.has_key(iid + "_name") and loc.has_key(iid + "_desc"), "Missing item keys for: " + iid)
	for sid in gs.SPIRIT_ORDER:
		_assert(loc.has_key("spr_%s_name" % sid) and loc.has_key("spr_%s_bio" % sid), "Missing spirit keys for: " + sid)

	# 2b. Polished Graphic & BGM Assets Load Cleanly
	for tid in ["grass", "cobble", "stone", "timber", "shingles", "plaster"]:
		_assert(loc.load_texture_safe("res://assets/textures/tex_%s.png" % tid) != null, "Loaded tile texture: " + tid)
	for sid in ["wren_walk", "wren_walk_back", "wren_idle", "ember_trot", "mrs_wen_idle", "kaia_idle", "pocha_idle"]:
		var stex: Texture2D = loc.load_texture_safe("res://assets/sprites/%s.png" % sid)
		_assert(stex != null and stex.get_width() >= 900 and stex.get_width() > stex.get_height(), "Loaded 4-frame sprite strip: " + sid)
	_assert(loc.load_texture_safe("res://assets/maps/brinewick_blank.png") != null, "Loaded blank Atlas map")
	_assert(loc.load_texture_safe("res://assets/maps/brinewick_restored.png") != null, "Loaded restored Atlas map")
	var cg_tex: Texture2D = loc.load_texture_safe("res://assets/backdrops/keeper_echo_cg.png")
	_assert(cg_tex != null and cg_tex.get_width() >= 1000 and cg_tex.get_height() >= 600, "Loaded Keeper Echo cut-in CG backdrop")
	var am := root.get_node("AudioManager")
	for bgm_id in ["bgm_title", "bgm_brinewick_unrestored", "bgm_brinewick_restored"]:
		am.play_bgm(bgm_id, 0.2)
		_assert(am.get_current_bgm_id() == bgm_id, "BGM switched cleanly to " + bgm_id)

	# 3. Main.tscn Instantiation
	var main_packed := load("res://scenes/Main.tscn") as PackedScene
	_assert(main_packed != null, "Main.tscn loads")
	var main_node := main_packed.instantiate()
	root.add_child(main_node)
	await process_frame
	await process_frame

	_assert(main_node.world != null, "World instantiated")
	_assert(main_node.world.player != null, "Player instantiated")
	_assert(main_node.world.ember != null, "Ember instantiated")
	_assert(main_node.world.pocha != null, "Pocha instantiated")
	_assert(main_node.dialogue != null, "DialogueController instantiated")
	_assert(main_node.survey_overlay != null, "SurveyOverlay instantiated")
	_assert(main_node.atlas_book != null, "AtlasBookOverlay instantiated")

	# 3b. Fullscreen UI Sizing, Settings Tab & Return-to-Title Visibility
	_assert(main_node.ui_root.size.x >= 1200.0 and main_node.ui_root.size.y >= 700.0, "ui_root spans full viewport (got %s)" % [str(main_node.ui_root.size)])
	_assert(main_node.dialogue.size.x >= 1200.0 and main_node.dialogue.size.y >= 700.0, "DialogueController spans full viewport")
	main_node.atlas_book.open(3, false)
	await process_frame
	_assert(main_node.atlas_book.size.x >= 1200.0 and main_node.atlas_book.size.y >= 700.0, "AtlasBook spans full viewport")
	_assert(main_node.atlas_book._title_btn.visible and main_node.atlas_book._title_btn.size.y >= 40.0, "Return to Title button visible & sized")
	_assert(main_node.atlas_book._save_btn.visible and main_node.atlas_book._save_btn.size.y >= 40.0, "Save button visible & sized")
	main_node.atlas_book.close()

	# 3c. Terrain Collision Continuity Raycasts (Harbour -> Bakery -> Pier -> Tide Pools -> Stairs -> Summit)
	var space: PhysicsDirectSpaceState3D = main_node.world.get_world_3d().direct_space_state
	var route_pts: Array[Vector3] = [
		Vector3(-2.0, 5.0, 10.0),   # Harbour Wall
		Vector3(-5.5, 5.0, 5.0),    # Harbour -> Bakery ramp
		Vector3(-11.0, 5.0, 4.5),   # Bakery Lane
		Vector3(5.6, 5.0, 7.8),     # Harbour -> Pier ramp
		Vector3(10.5, 5.0, 7.8),    # Pier
		Vector3(7.8, 5.0, 2.65),    # Harbour -> Tide Pools ramp
		Vector3(11.5, 5.0, -4.0),   # Tide Pools
		Vector3(-1.5, 5.0, -4.0),   # Causeway
		Vector3(-1.5, 8.0, -10.3),  # Flight 1 mid
		Vector3(-0.3, 8.0, -15.1),  # Mid-Landing
		Vector3(0.9, 10.0, -19.6),  # Flight 2 mid
		Vector3(0.0, 12.0, -26.5),  # Lighthouse Summit
	]
	for pt in route_pts:
		var q := PhysicsRayQueryParameters3D.create(pt, pt + Vector3(0, -15.0, 0), 1)
		var hit: Dictionary = space.intersect_ray(q)
		_assert(not hit.is_empty(), "Solid walkable floor exists below %s" % [str(pt)])

	# 3d. Physical CharacterBody3D Walk Simulation Across Every Ramp & Staircase
	var player: CharacterBody3D = main_node.world.player
	var orig_can_move: bool = player.can_move
	player.can_move = true
	# Walk 1: Harbour -> Bakery Terrace (Screenshot 1 fix) + verify walk animation frame advances
	player.global_position = Vector3(-3.8, 0.50, 5.0)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(-1.0, 0.0))
	var seen_frames: Dictionary = {}
	for _f in 90:
		await physics_frame
		seen_frames[player.get_anim_frame()] = true
	_assert(seen_frames.size() >= 3, "Wren walk cycles through multiple animation frames (saw %s)" % [str(seen_frames.keys())])
	_assert(not player.is_using_back_walk(), "Wren uses front walk sheet when moving west")
	_assert(player.is_showing_closed_book_walk() and not player.is_reading_atlas_idle(), "Wren holds closed book while walking")
	_assert(player.global_position.x <= -7.2 and player.global_position.y >= 0.80, "Player walks cleanly onto Bakery Terrace (got %s)" % [str(player.global_position)])

	# Walk 2: Harbour -> Tide Pools
	player.global_position = Vector3(4.5, 0.50, 2.65)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(1.0, 0.0))
	for _f in 90:
		await physics_frame
	_assert(player.global_position.x >= 9.0, "Player walks cleanly onto Tide Pools (got %s)" % [str(player.global_position)])

	# Walk 3: Causeway -> Flight 1 -> Mid-Landing (Screenshot 2 fix) + verify back-view walk sheet
	player.global_position = Vector3(-1.5, 0.50, -6.4)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(0.0, -1.0))
	for _f in 140:
		await physics_frame
	_assert(player.is_using_back_walk(), "Wren switches to back walk sheet when walking north")
	_assert(player.global_position.z <= -14.2 and player.global_position.y >= 4.0, "Player climbs Flight 1 onto Mid-Landing (got %s)" % [str(player.global_position)])

	# Walk 4: Mid-Landing -> Flight 2 -> Lighthouse Summit
	player.global_position = Vector3(0.9, 4.18, -15.6)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(0.0, -1.0))
	for _f in 140:
		await physics_frame
	_assert(player.global_position.z <= -23.2 and player.global_position.y >= 7.7, "Player climbs Flight 2 onto Summit (got %s)" % [str(player.global_position)])

	# Walk 5 (Return Down): Lighthouse Summit -> Flight 2 -> Mid-Landing (Screenshot 2 fix)
	player.global_position = Vector3(0.9, 7.90, -23.8)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(0.0, 1.0))
	for _f in 140:
		await physics_frame
	_assert(player.global_position.z >= -15.8 and player.global_position.y <= 4.3, "Player walks cleanly DOWN Flight 2 onto Mid-Landing (got %s)" % [str(player.global_position)])

	# Walk 6 (Return Down): Mid-Landing -> Flight 1 -> Causeway
	player.global_position = Vector3(-1.5, 4.18, -14.2)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(0.0, 1.0))
	for _f in 140:
		await physics_frame
	_assert(player.global_position.z >= -6.6 and player.global_position.y <= 0.65, "Player walks cleanly DOWN Flight 1 onto Causeway (got %s)" % [str(player.global_position)])

	# Walk 7 (Return Down): Bakery Terrace -> East -> Harbour
	player.global_position = Vector3(-7.6, 0.90, 5.0)
	player.velocity = Vector3.ZERO
	player.set_virtual_move(Vector2(1.0, 0.0))
	for _f in 90:
		await physics_frame
	_assert(player.global_position.x >= -3.8 and player.global_position.y <= 0.55, "Player walks cleanly DOWN Bakery ramp to Harbour (got %s)" % [str(player.global_position)])

	player.set_virtual_move(Vector2.ZERO)
	for _idle_f in 65:
		await physics_frame
	_assert(player.is_reading_atlas_idle(), "Wren returns to open-book idle after pausing > 0.65s")
	player.can_move = orig_can_move
	player.global_position = Vector3(-2.0, 0.45, 10.0)

	# 3e. Out-of-Bounds Fall Rescue
	main_node.world.player.global_position = Vector3(0.0, -2.5, 0.0)
	main_node.world.player.rescue_if_fallen()
	_assert(main_node.world.player.global_position.y >= 0.0, "Out-of-bounds rescue restores safe Y position")

	# 4. Analog Tip-Toe & Touch Controls
	var player_script := load("res://scripts/world/player_controller.gd")
	var p_slow: Dictionary = player_script.compute_move_params(Vector2(0.35, 0.0), false)
	_assert(p_slow["tiptoe"] == true and is_equal_approx(p_slow["speed"], player_script.SPEED_TIPTOE), "Analog gentle push triggers tip-toe")
	var p_fast: Dictionary = player_script.compute_move_params(Vector2(0.85, 0.0), false)
	_assert(p_fast["tiptoe"] == false and is_equal_approx(p_fast["speed"], player_script.SPEED_NORMAL), "Analog full push triggers normal speed")
	var p_shift: Dictionary = player_script.compute_move_params(Vector2(0.85, 0.0), true)
	_assert(p_shift["tiptoe"] == true, "Shift overrides to tip-toe")

	gs.phase = gs.Phase.EXPLORING
	gs.set_touch_controls_mode("on")
	_assert(main_node.touch_controls.visible == true, "Touch controls show when mode is on")
	gs.set_touch_controls_mode("off")
	_assert(main_node.touch_controls.visible == false, "Touch controls hide when mode is off")

	# 5. Mid-Dialogue Live EN <-> JA Toggle + Mouse Click Advance
	loc.set_locale("en")
	main_node.dialogue.start_sequence(dlg_scripts.get_opening_scene())
	for _i in 3:
		main_node.dialogue._advance()
	_assert(main_node.dialogue.get_current_line_index() == 3, "Dialogue advanced to index 3")
	_assert(main_node.dialogue.get_current_rendered_text() == "You're doing the face.", "EN line at index 3 matches")
	loc.set_locale("ja")
	_assert(main_node.dialogue.get_current_line_index() == 3, "Locale switch preserves dialogue index")
	_assert(main_node.dialogue.get_current_rendered_text() == "ねえ、その顔。", "JA line updates live mid-dialogue")
	# Simulate left mouse click on dialogue box (first finishes typing if typing, second advances)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = Vector2(640, 620)
	main_node.dialogue._gui_input(mb)
	main_node.dialogue._gui_input(mb)
	_assert(main_node.dialogue.get_current_line_index() == 4, "Mouse click advances dialogue line cleanly")
	loc.set_locale("en")
	main_node.dialogue.is_active = false
	main_node.dialogue.visible = false

	# 5b. Keeper Memory Echo Cut-In CG Storybook Mode
	main_node.dialogue.start_sequence(dlg_scripts.get_keeper_memory_scene())
	_assert(main_node.dialogue._storybook_root.visible, "Keeper Echo uses Storybook CG stage")
	_assert(main_node.dialogue._backdrop.texture != null and main_node.dialogue._backdrop.modulate.a >= 0.99, "Keeper Echo renders opaque cut-in CG backdrop")
	_assert(main_node.dialogue._cutin_title_panel.visible and main_node.dialogue._cutin_title_lbl.text.contains("Keeper") == false and main_node.dialogue._cutin_title_lbl.text.contains("Memory Echo"), "Keeper Echo shows EN cut-in title ribbon")
	loc.set_locale("ja")
	_assert(main_node.dialogue._cutin_title_lbl.text.contains("記憶の残像"), "Keeper Echo cut-in title updates live to JA")
	loc.set_locale("en")
	main_node.dialogue.is_active = false
	main_node.dialogue.visible = false

	# 6. Pocha 3-Stage Puzzle State Machine
	gs.reset_new_game()
	gs.phase = gs.Phase.EXPLORING
	var pocha = main_node.world.pocha
	var pocha_state = pocha.State
	var pool0: Vector3 = pocha.pool_positions[0]
	pocha.step_encounter(0.1, pool0 + Vector3(1.5, 0, 0), 0.0, false, false)
	_assert(pocha.state == pocha_state.HIDDEN_IN_FOG, "Pocha stays hidden without lantern")
	pocha.step_encounter(0.1, pool0 + Vector3(1.5, 0, 0), 0.0, false, true)
	_assert(pocha.state == pocha_state.PEEKING, "Lantern reveals Pocha into PEEKING")
	pocha.step_encounter(0.1, pool0 + Vector3(1.5, 0, 0), 4.4, false, true)
	_assert(pocha.state == pocha_state.SPOOKED_RELOCATE and pocha.spook_count == 1, "Fast walk spooks Pocha")
	pocha.step_encounter(1.3, pool0 + Vector3(1.5, 0, 0), 0.0, false, true)
	_assert(pocha.active_pool_idx == 1 and pocha.state == pocha_state.HIDDEN_IN_FOG, "Pocha relocates to PoolB")
	var pool1: Vector3 = pocha.pool_positions[1]
	pocha.step_encounter(0.1, pool1 + Vector3(1.5, 0, 0), 1.8, true, true)
	_assert(pocha.state == pocha_state.PEEKING, "Lantern reveals Pocha at PoolB")
	for _s in 32:
		pocha.step_encounter(0.1, pool1 + Vector3(1.5, 0, 0), 1.8, true, true)
	_assert(pocha.state == pocha_state.READY_TO_OFFER, "3s gentle walk reaches READY_TO_OFFER")

	# 7. Collectibles, Item Discovery Card & Memory Ink
	main_node._pickup_collectible("item_tide_shell", "dlg_pickup_shell", "res://assets/portraits/wren.png")
	_assert(main_node.dialogue.is_active and main_node.dialogue.get_current_rendered_text().contains("Tide Shell"), "Pickup dialogue shows item name")
	_assert(main_node.dialogue.get_current_rendered_text().contains("1 / 5"), "Pickup dialogue shows 1 / 5 progress")
	main_node.dialogue.is_active = false
	main_node.dialogue.visible = false
	for iid in gs.ITEM_ORDER:
		if iid != "item_tide_shell":
			_assert(gs.collect_item(iid, 1), "Collected " + iid)
	_assert(gs.memory_ink == 5, "5 collectibles grant 5 Memory Ink")
	_assert(gs.spend_ink_for("third_step"), "Spend 1 ink on third_step")
	_assert(gs.spend_ink_for("bakery_sign"), "Spend 1 ink on bakery_sign")
	_assert(gs.memory_ink == 3, "Memory ink decremented to 3")
	gs.consume_item("item_tide_shell")
	gs.unlock_spirit("pocha")
	pocha.set_befriended()
	_assert(gs.spirits["pocha"] == true and pocha.state == pocha_state.BEFRIENDED, "Pocha befriended")

	# 8. Triangulation, Survey Camera Framing & Restoration
	main_node.world.camera.snap_to_mode(main_node.world.camera.Mode.SURVEY_PANORAMIC)
	await process_frame
	var vp_rect: Rect2 = main_node.get_viewport().get_visible_rect()
	var lms: Dictionary = main_node.world.get_landmark_world_positions()
	for lm_key in lms.keys():
		var wp: Vector3 = lms[lm_key]
		_assert(not main_node.world.camera.is_position_behind(wp), "Survey landmark in front of camera: " + lm_key)
		var sp: Vector2 = main_node.world.camera.unproject_position(wp)
		var ny: float = sp.y / maxf(1.0, vp_rect.size.y)
		_assert(sp.x >= 110.0 and sp.x <= vp_rect.size.x - 110.0 and ny >= 0.18 and ny <= 0.80, "Survey landmark %s comfortably framed (sp=%s, vp=%s)" % [lm_key, str(sp), str(vp_rect.size)])
	main_node.survey_overlay.start_survey(main_node.world.camera, lms)
	_assert(not main_node.survey_overlay.lock_landmark_for_test("landmark_bakery"), "Lock 1/3")
	_assert(not main_node.survey_overlay.lock_landmark_for_test("landmark_bell"), "Lock 2/3")
	_assert(main_node.survey_overlay.lock_landmark_for_test("landmark_pools"), "Lock 3/3 completes triangulation")
	gs.mark_coast_restored()
	main_node.world.sync_with_game_state()
	_assert(gs.is_coast_restored == true and gs.objective_key == "obj_return_wen", "Coast restored & objective updated")

	# 9. Save / Load Round-Trip
	loc.set_locale("ja")
	gs.add_margin_note("margin_soup")
	_assert(sm.save_game(), "Save game succeeded")
	gs.reset_new_game()
	loc.set_locale("en")
	_assert(sm.load_game(), "Load game succeeded")
	_assert(gs.is_coast_restored == true, "Loaded restored flag")
	_assert(gs.pocha_befriended == true, "Loaded Pocha befriended")
	_assert(gs.memory_ink == 3, "Loaded memory ink == 3")
	_assert(loc.current_locale == "ja", "Loaded locale == ja")
	_assert(gs.margin_notes.has("margin_soup"), "Loaded margin notes")

	# Clean up test save so player's first launch starts fresh
	var abs_save := ProjectSettings.globalize_path("user://save_slot_1.json")
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
	loc.set_locale("en")
	sm.save_settings()

	_assert(main_node.end_card.has_signal("return_to_title_pressed"), "EndCard signal verified")

	if _failures.is_empty():
		print("ALL SMOKE TESTS PASSED (9/9 groups verified).")
		quit(0)
	else:
		print("SMOKE TESTS FAILED: ", _failures.size())
		for f in _failures:
			print(" - ", f)
		quit(1)
