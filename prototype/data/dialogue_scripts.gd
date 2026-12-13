class_name DialogueScripts
extends RefCounted


static func get_opening_scene() -> Dictionary:
	return {
		"id": "opening_scene",
		"mode": "storybook",
		"backdrop": "res://assets/backdrops/brinewick_dawn.png",
		"lines": [
			{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "op_narration_1"},
			{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "op_narration_2"},
			{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "op_narration_3"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "op_ember_1"},
			{"speaker": "spk_wren", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "op_wren_1"},
			{
				"speaker": "spk_ember",
				"portrait": "res://assets/spirits/ember.png",
				"side": "right",
				"text": "op_ember_2",
				"choices": [
					{"label": "op_choice_1", "value": 1},
					{"label": "op_choice_2", "value": 2},
					{"label": "op_choice_3", "value": 3}
				]
			},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "op_ember_3"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "op_ember_4"},
			{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "right", "text": "op_wen_1"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "left", "text": "op_ember_5"},
			{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "right", "text": "op_wen_2"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "left", "text": "op_ember_6"},
			{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "right", "text": "op_wen_3"},
			{"speaker": "spk_wren", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "op_wren_margin_soup", "is_margin": true, "event": "add_margin_soup"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "op_ember_7"},
			{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "op_atlas_shiver", "is_margin": true},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "op_ember_8"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "op_ember_9"}
		]
	}


static func get_pocha_befriend_scene() -> Dictionary:
	return {
		"id": "pocha_befriend",
		"mode": "storybook",
		"backdrop": "res://assets/backdrops/brinewick_dawn.png",
		"lines": [
			{"speaker": "spk_narration", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "dlg_pocha_befriend_1"},
			{"speaker": "spk_pocha", "portrait": "res://assets/spirits/pocha.png", "side": "right", "text": "dlg_pocha_befriend_2"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "left", "text": "dlg_pocha_befriend_3"}
		]
	}


static func get_keeper_memory_scene() -> Dictionary:
	return {
		"id": "keeper_memory",
		"mode": "storybook",
		"cutin": true,
		"cutin_title": "cutin_keeper_echo_title",
		"backdrop": "res://assets/backdrops/keeper_echo_cg.png",
		"lines": [
			{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_keeper_echo_1"},
			{"speaker": "spk_narration", "portrait": "", "side": "left", "text": "dlg_keeper_echo_2"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "dlg_keeper_echo_3"}
		]
	}


static func get_restoration_cutin_scene() -> Dictionary:
	return {
		"id": "restoration_cutin",
		"mode": "storybook",
		"backdrop": "res://assets/backdrops/brinewick_dawn.png",
		"lines": [
			{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "survey_cutin_1", "is_margin": true},
			{"speaker": "spk_atlas", "portrait": "res://assets/portraits/wren.png", "side": "left", "text": "survey_cutin_2", "is_margin": true}
		]
	}


static func get_mrs_wen_finale_scene() -> Dictionary:
	return {
		"id": "mrs_wen_finale",
		"mode": "storybook",
		"backdrop": "res://assets/backdrops/brinewick_dawn.png",
		"lines": [
			{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "left", "text": "dlg_wen_post_1"},
			{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "left", "text": "dlg_wen_post_2"},
			{"speaker": "spk_mrs_wen", "portrait": "res://assets/portraits/mrs_wen.png", "side": "left", "text": "dlg_wen_post_3"},
			{"speaker": "spk_ember", "portrait": "res://assets/spirits/ember.png", "side": "right", "text": "dlg_wen_ember_panic"}
		]
	}


static func get_kaia_scene(restored: bool) -> Dictionary:
	if restored:
		return {
			"id": "kaia_post",
			"mode": "quick",
			"lines": [
				{"speaker": "spk_kaia", "portrait": "res://assets/portraits/kaia.png", "side": "right", "text": "dlg_kaia_post_1"},
				{"speaker": "spk_kaia", "portrait": "res://assets/portraits/kaia.png", "side": "right", "text": "dlg_kaia_post_2"}
			]
		}
	return {
		"id": "kaia_pre",
		"mode": "quick",
		"lines": [
			{"speaker": "spk_kaia", "portrait": "res://assets/portraits/kaia.png", "side": "right", "text": "dlg_kaia_pre_1"},
			{"speaker": "spk_kaia", "portrait": "res://assets/portraits/kaia.png", "side": "right", "text": "dlg_kaia_pre_2"}
		]
	}


static func get_quick_sequence(seq_id: String, lines: Array) -> Dictionary:
	return {
		"id": seq_id,
		"mode": "quick",
		"lines": lines
	}


static func get_all_referenced_text_keys() -> Array[String]:
	var keys: Array[String] = []
	var seqs := [
		get_opening_scene(),
		get_pocha_befriend_scene(),
		get_keeper_memory_scene(),
		get_restoration_cutin_scene(),
		get_mrs_wen_finale_scene(),
		get_kaia_scene(false),
		get_kaia_scene(true)
	]
	for s in seqs:
		if s.has("cutin_title") and not str(s["cutin_title"]).is_empty():
			keys.append(str(s["cutin_title"]))
		for line in s["lines"]:
			keys.append(line["speaker"])
			keys.append(line["text"])
			if line.has("choices"):
				for ch in line["choices"]:
					keys.append(ch["label"])
	return keys
