extends Node

var world: BrinewickWorld3D
var ui_layer: CanvasLayer
var ui_root: Control
var vignette: ColorRect
var hud: ExplorationHUD
var touch_controls: TouchControlsOverlay
var title_overlay: TitleOverlay
var survey_overlay: SurveyOverlay
var dialogue: DialogueController
var atlas_book: AtlasBookOverlay
var end_card: PrototypeEndCard
var page_turn: PageTurnTransition

var _pending_ink_target: String = ""
var _stumbled_this_session: bool = false


func _ready() -> void:
	_setup_world()
	_setup_ui()
	_wire_signals()
	_enter_title_screen()


func _exit_tree() -> void:
	if ui_root != null:
		ui_root.theme = null


func _setup_world() -> void:
	var packed := load("res://scenes/world/BrinewickWorld3D.tscn") as PackedScene
	world = packed.instantiate() as BrinewickWorld3D
	add_child(world)


func _setup_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = StorybookTheme.build_theme()
	ui_layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	vignette = ColorRect.new()
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/tilt_shift_vignette.gdshader")
	vignette.material = vmat
	ui_root.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	hud = ExplorationHUD.new()
	hud.bind_camera(world.camera)
	ui_root.add_child(hud)

	touch_controls = TouchControlsOverlay.new()
	ui_root.add_child(touch_controls)

	title_overlay = TitleOverlay.new()
	ui_root.add_child(title_overlay)

	survey_overlay = SurveyOverlay.new()
	ui_root.add_child(survey_overlay)

	dialogue = DialogueController.new()
	ui_root.add_child(dialogue)

	atlas_book = AtlasBookOverlay.new()
	ui_root.add_child(atlas_book)

	end_card = PrototypeEndCard.new()
	ui_root.add_child(end_card)

	page_turn = PageTurnTransition.new()
	ui_root.add_child(page_turn)


func _wire_signals() -> void:
	title_overlay.new_game_pressed.connect(_on_new_game)
	title_overlay.continue_pressed.connect(_on_continue_game)
	title_overlay.settings_pressed.connect(func(): atlas_book.open(3, true))

	hud.atlas_button_pressed.connect(_toggle_atlas_book)
	hud.settings_button_pressed.connect(_open_settings_book)

	touch_controls.move_vector_changed.connect(func(v): world.player.set_virtual_move(v))
	touch_controls.interact_pressed.connect(func(): world.player.trigger_interact())
	touch_controls.lantern_pressed.connect(func(): world.player.toggle_lantern())
	touch_controls.atlas_pressed.connect(_toggle_atlas_book)

	world.player.nearest_interactable_changed.connect(func(inter): hud.set_interact_prompt(inter))
	world.player.tiptoe_state_changed.connect(func(tt): hud.set_tiptoe_active(tt))
	world.player.lantern_toggled.connect(func(_lit): hud._refresh_all())

	world.interactable_triggered.connect(_on_interactable_triggered)
	world.third_step_stumbled.connect(_on_third_step_stumbled)
	world.keeper_echo_entered.connect(_on_keeper_echo_entered)

	world.pocha.bravery_changed.connect(func(r, wp, vis, rdy): hud.update_pocha_bravery(r, wp, vis, rdy))
	world.pocha.spooked.connect(_on_pocha_spooked)
	world.pocha.need_shell_requested.connect(func():
		_start_quick_lines("pocha_need_shell", [{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "dlg_pocha_need_shell"}])
	)
	world.pocha.offer_requested.connect(_on_pocha_befriend_requested)
	world.pocha.pocha_chatted.connect(func():
		_start_quick_lines("pocha_after", [{"speaker": "spk_pocha", "portrait": "res://assets/spirits/pocha.png", "side": "right", "text": "dlg_pocha_after"}])
	)

	dialogue.line_event_triggered.connect(_on_dialogue_event)
	dialogue.sequence_finished.connect(_on_dialogue_finished)

	survey_overlay.triangulation_completed.connect(_on_triangulation_completed)

	atlas_book.closed.connect(_on_atlas_closed)
	atlas_book.save_requested.connect(func():
		SaveManager.save_game()
		title_overlay.refresh_continue_state()
	)
	atlas_book.return_to_title_requested.connect(_enter_title_screen)

	end_card.keep_exploring_pressed.connect(func():
		GameState.phase = GameState.Phase.EXPLORING
		_set_exploration_active(true)
	)
	end_card.return_to_title_pressed.connect(_enter_title_screen)


func _enter_title_screen() -> void:
	GameState.phase = GameState.Phase.TITLE
	GameState.is_coast_restored = false
	world.set_title_showcase_mode(true)
	AudioManager.play_bgm("bgm_title", 1.2)
	world.player.can_move = false
	world.camera.set_mode(DioramaCamera.Mode.TITLE_ORBIT)
	hud.visible = false
	touch_controls.refresh_visibility()
	title_overlay.visible = true
	title_overlay.refresh_continue_state()


func _set_exploration_active(active: bool) -> void:
	world.player.can_move = active
	hud.visible = active
	touch_controls.refresh_visibility()
	if not active:
		world.player.set_virtual_move(Vector2.ZERO)


func _on_new_game() -> void:
	await page_turn.wipe_in()
	GameState.reset_new_game()
	_stumbled_this_session = false
	world.sync_with_game_state()
	AudioManager.play_bgm("bgm_brinewick_unrestored", 1.5)
	title_overlay.visible = false
	_set_exploration_active(false)
	dialogue.start_sequence(DialogueScripts.get_opening_scene())
	await page_turn.wipe_out()


func _on_continue_game() -> void:
	if not SaveManager.load_game():
		return
	await page_turn.wipe_in()
	title_overlay.visible = false
	world.sync_with_game_state()
	AudioManager.play_bgm("bgm_brinewick_restored" if GameState.is_coast_restored else "bgm_brinewick_unrestored", 1.2)
	world.camera.set_mode(DioramaCamera.Mode.FOLLOW_GUIDED)
	world.camera.snap_to_follow()
	_set_exploration_active(true)
	await page_turn.wipe_out()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("atlas_menu"):
		if atlas_book.is_open:
			atlas_book.close()
			get_viewport().set_input_as_handled()
		elif GameState.phase == GameState.Phase.EXPLORING and not dialogue.is_active and not survey_overlay.is_active and not end_card.visible:
			_toggle_atlas_book()
			get_viewport().set_input_as_handled()


func _toggle_atlas_book() -> void:
	if atlas_book.is_open:
		atlas_book.close()
	else:
		_set_exploration_active(false)
		atlas_book.open(0, false)


func _open_settings_book() -> void:
	if atlas_book.is_open:
		atlas_book.close()
	else:
		_set_exploration_active(false)
		atlas_book.open(3, false)


func _on_atlas_closed() -> void:
	if GameState.phase == GameState.Phase.EXPLORING and not dialogue.is_active and not survey_overlay.is_active and not end_card.visible:
		_set_exploration_active(true)


func _start_quick_lines(seq_id: String, lines: Array) -> void:
	_set_exploration_active(false)
	dialogue.start_sequence(DialogueScripts.get_quick_sequence(seq_id, lines))


func _on_dialogue_event(ev: String) -> void:
	if ev == "add_margin_soup":
		GameState.add_margin_note("margin_soup")


func _on_dialogue_finished(seq_id: String, last_choice: int) -> void:
	match seq_id:
		"opening_scene":
			GameState.opening_choice = last_choice
			await page_turn.wipe_in()
			GameState.phase = GameState.Phase.EXPLORING
			world.camera.set_mode(DioramaCamera.Mode.FOLLOW_GUIDED)
			world.camera.snap_to_follow()
			_set_exploration_active(true)
			SaveManager.save_game()
			await page_turn.wipe_out()
		"pocha_befriend":
			await page_turn.wipe_in()
			GameState.consume_item("item_tide_shell")
			GameState.unlock_spirit("pocha")
			GameState.add_margin_note("margin_pocha")
			AudioManager.play_sfx("pocha_happy", 0.02)
			world.sync_with_game_state()
			_set_exploration_active(true)
			hud.show_toast(LocalizationManager.tr_key("ui_discovered_badge") + ": " + LocalizationManager.tr_key("spr_pocha_name"))
			SaveManager.save_game()
			await page_turn.wipe_out()
		"ink_prompt":
			if last_choice == 1 and not _pending_ink_target.is_empty():
				if GameState.spend_ink_for(_pending_ink_target):
					AudioManager.play_sfx("ink_restore", 0.04)
					if _pending_ink_target == "third_step":
						GameState.add_margin_note("margin_third_step")
						world.sync_with_game_state()
						_pending_ink_target = ""
						hud.show_toast(LocalizationManager.tr_key("ui_ink_spent_toast") % [LocalizationManager.tr_key("ui_tab_atlas"), GameState.memory_ink])
						_start_quick_lines("third_step_done", [{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "dlg_third_step_repaired", "is_margin": true}])
						return
					elif _pending_ink_target == "bakery_sign":
						GameState.add_margin_note("margin_bakery_sign")
						world.sync_with_game_state()
						_pending_ink_target = ""
						hud.show_toast(LocalizationManager.tr_key("ui_ink_spent_toast") % [LocalizationManager.tr_key("ui_tab_atlas"), GameState.memory_ink])
						_start_quick_lines("bakery_sign_done", [{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "dlg_bakery_sign_restored", "is_margin": true}])
						return
			_pending_ink_target = ""
			_set_exploration_active(true)
		"restoration_cutin":
			await page_turn.wipe_in()
			world.camera.set_mode(DioramaCamera.Mode.SURVEY_PANORAMIC)
			await page_turn.wipe_out()
			AudioManager.play_bgm("bgm_brinewick_restored", 2.0)
			await world.play_restoration_wave()
			GameState.phase = GameState.Phase.EXPLORING
			world.camera.set_mode(DioramaCamera.Mode.FOLLOW_GUIDED)
			_set_exploration_active(true)
			SaveManager.save_game()
		"mrs_wen_finale":
			await page_turn.wipe_in()
			GameState.set_objective("obj_complete")
			SaveManager.save_game()
			GameState.phase = GameState.Phase.END_CARD
			end_card.show_end_card()
			await page_turn.wipe_out()
		"keeper_memory":
			await page_turn.wipe_in()
			_set_exploration_active(true)
			SaveManager.save_game()
			await page_turn.wipe_out()
		_:
			if GameState.phase == GameState.Phase.EXPLORING:
				_set_exploration_active(true)


func _on_pocha_spooked(count: int) -> void:
	var key := "dlg_pocha_spook_1" if count % 2 == 1 else "dlg_pocha_spook_2"
	_start_quick_lines("pocha_spook", [{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": key}])


func _on_pocha_befriend_requested() -> void:
	await page_turn.wipe_in()
	_set_exploration_active(false)
	dialogue.start_sequence(DialogueScripts.get_pocha_befriend_scene())
	await page_turn.wipe_out()


func _on_third_step_stumbled() -> void:
	if _stumbled_this_session or GameState.spent_ink_props.get("third_step", false):
		return
	_stumbled_this_session = true
	var lines := [
		{"speaker": "spk_narration", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "dlg_third_step_stumble"},
		{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "dlg_third_step_ember"}
	]
	if GameState.memory_ink > 0:
		_pending_ink_target = "third_step"
		lines.append({
			"speaker": "spk_atlas",
			"portrait": "res://assets/portraits/wren.png",
			"side": "left",
			"text": "dlg_third_step_ink_ask",
			"choices": [
				{"label": "dlg_ink_confirm_yes", "value": 1},
				{"label": "dlg_ink_confirm_no", "value": 2}
			]
		})
		_start_quick_lines("ink_prompt", lines)
	else:
		_start_quick_lines("third_step_stumble", lines)


func _on_keeper_echo_entered() -> void:
	if GameState.keeper_memory_seen:
		return
	GameState.keeper_memory_seen = true
	AudioManager.play_sfx("lantern_glow", 0.02)
	await page_turn.wipe_in()
	_set_exploration_active(false)
	dialogue.start_sequence(DialogueScripts.get_keeper_memory_scene())
	await page_turn.wipe_out()


func _on_triangulation_completed() -> void:
	GameState.phase = GameState.Phase.RESTORING
	await page_turn.wipe_in()
	dialogue.start_sequence(DialogueScripts.get_restoration_cutin_scene())
	await page_turn.wipe_out()


func _on_interactable_triggered(inter: DioramaInteractable) -> void:
	var id := inter.interact_id
	match id:
		"item_tide_shell":
			_pickup_collectible("item_tide_shell", "dlg_pickup_shell", "res://assets/portraits/wren.png")
		"item_recipe_card":
			_pickup_collectible("item_recipe_card", "dlg_pickup_recipe", "res://assets/portraits/wren.png")
		"item_ferry_token":
			_pickup_collectible("item_ferry_token", "dlg_pickup_token", "res://assets/portraits/wren.png")
		"item_lens_shard":
			_pickup_collectible("item_lens_shard", "dlg_pickup_shard", "res://assets/portraits/wren.png")
		"item_fox_rubbing":
			_pickup_collectible("item_fox_rubbing", "dlg_pickup_fox_mark", "res://assets/spirits/ember.png")
		"soup_bowl":
			_start_quick_lines("soup_bowl", [{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_soup_bowl_post" if GameState.is_coast_restored else "dlg_soup_bowl_pre"}])
		"ferry_bell":
			if GameState.is_coast_restored:
				AudioManager.play_sfx("ferry_bell", 0.03)
			_start_quick_lines("ferry_bell", [{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_ferry_bell_post" if GameState.is_coast_restored else "dlg_ferry_bell_pre"}])
		"kaia_npc":
			_set_exploration_active(false)
			dialogue.start_sequence(DialogueScripts.get_kaia_scene(GameState.is_coast_restored))
		"mrs_wen_npc":
			if GameState.is_coast_restored and not GameState.mrs_wen_finale_seen:
				GameState.mrs_wen_finale_seen = true
				await page_turn.wipe_in()
				_set_exploration_active(false)
				dialogue.start_sequence(DialogueScripts.get_mrs_wen_finale_scene())
				await page_turn.wipe_out()
			elif GameState.is_coast_restored:
				GameState.phase = GameState.Phase.END_CARD
				_set_exploration_active(false)
				end_card.show_end_card()
			elif GameState.spent_ink_props.get("bakery_sign", false):
				_start_quick_lines("wen_sign", [{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "right", "text": "dlg_wen_pre_sign"}])
			else:
				_start_quick_lines("wen_pre", [{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "right", "text": "dlg_wen_pre_1"}])
		"bakery_sign":
			if GameState.is_coast_restored or GameState.spent_ink_props.get("bakery_sign", false):
				_start_quick_lines("bakery_sign_ok", [{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_bakery_sign_restored"}])
			elif GameState.memory_ink > 0:
				_pending_ink_target = "bakery_sign"
				_start_quick_lines("ink_prompt", [
					{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_bakery_sign_blank"},
					{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "dlg_bakery_sign_ink_ask", "choices": [{"label": "dlg_ink_confirm_yes", "value": 1}, {"label": "dlg_ink_confirm_no", "value": 2}]}
				])
			else:
				_start_quick_lines("bakery_sign_blank", [{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_bakery_sign_blank"}])
		"third_step":
			if GameState.spent_ink_props.get("third_step", false):
				_start_quick_lines("third_step_safe", [{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_third_step_safe"}])
			elif GameState.memory_ink > 0:
				_pending_ink_target = "third_step"
				_start_quick_lines("ink_prompt", [
					{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_third_step_stumble"},
					{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "dlg_third_step_ink_ask", "choices": [{"label": "dlg_ink_confirm_yes", "value": 1}, {"label": "dlg_ink_confirm_no", "value": 2}]}
				])
			else:
				_start_quick_lines("third_step_broken", [{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_third_step_stumble"}])
		"gull_cliffs":
			_start_quick_lines("gull_cliffs", [
				{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_gull_cliffs_vista"},
				{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "dlg_gull_cliffs_ember"}
			])
		"pocha_npc":
			world.pocha.handle_interact()
		"survey_point":
			if not GameState.is_coast_restored:
				GameState.phase = GameState.Phase.SURVEY
				_set_exploration_active(false)
				world.camera.set_mode(DioramaCamera.Mode.SURVEY_PANORAMIC)
				survey_overlay.start_survey(world.camera, world.get_landmark_world_positions())


func _pickup_collectible(item_id: String, dlg_key: String, portrait: String) -> void:
	if GameState.collect_item(item_id, 1):
		AudioManager.play_sfx("lantern_glow", 0.05)
		world.sync_with_game_state()
		var item_name := LocalizationManager.tr_key(item_id + "_name")
		hud.show_toast("%s (%s)" % [LocalizationManager.tr_key("toast_got_item_ink") % item_name, LocalizationManager.tr_key("ui_items_progress") % GameState.collected_ever.size()])
		_start_quick_lines("pickup_" + item_id, [
			{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "item_card_id": item_id, "is_margin": true},
			{"speaker": "spk_ember" if portrait.contains("ember") else "spk_narration", "portrait": portrait, "side": "right" if portrait.contains("ember") else "left", "text": dlg_key}
		])
