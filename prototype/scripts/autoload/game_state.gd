extends Node

signal state_changed
signal objective_changed(objective_key: String)
signal ink_changed(amount: int)
signal spirit_unlocked(spirit_id: String)
signal item_collected(item_id: String)
signal margin_note_added(note_key: String)
signal coast_restored
signal touch_override_changed(mode: String)

enum Phase { TITLE, OPENING, EXPLORING, SURVEY, RESTORING, END_CARD }

const SPIRIT_ORDER := ["ember", "pocha", "komugi", "soyokaze", "suzu", "watari"]
const ITEM_ORDER := [
	"item_tide_shell",
	"item_recipe_card",
	"item_ferry_token",
	"item_lens_shard",
	"item_fox_rubbing"
]

var phase: int = Phase.TITLE
var objective_key: String = "obj_survey_lighthouse"
var memory_ink: int = 0
var inventory: Dictionary = {}
var collected_ever: Dictionary = {}
var spent_ink_props: Dictionary = {"third_step": false, "bakery_sign": false}
var spirits: Dictionary = {
	"ember": true,
	"pocha": false,
	"komugi": false,
	"soyokaze": false,
	"suzu": false,
	"watari": false
}
var is_coast_restored: bool = false
var pocha_befriended: bool = false
var keeper_memory_seen: bool = false
var mrs_wen_finale_seen: bool = false
var opening_choice: int = 0
var margin_notes: Array[String] = []
var player_position: Vector3 = Vector3(-2.0, 0.4, 10.0)
var lantern_lit: bool = false

# Settings (persisted separately from save slot)
var text_speed: String = "normal" # normal | fast | instant
var ambient_volume: float = 0.65
var bgm_volume: float = 0.55
var sfx_volume: float = 0.80
var touch_controls_mode: String = "auto" # auto | on | off


func reset_new_game() -> void:
	phase = Phase.OPENING
	objective_key = "obj_survey_lighthouse"
	memory_ink = 0
	inventory.clear()
	collected_ever.clear()
	spent_ink_props = {"third_step": false, "bakery_sign": false}
	spirits = {
		"ember": true,
		"pocha": false,
		"komugi": false,
		"soyokaze": false,
		"suzu": false,
		"watari": false
	}
	is_coast_restored = false
	pocha_befriended = false
	keeper_memory_seen = false
	mrs_wen_finale_seen = false
	opening_choice = 0
	margin_notes.clear()
	player_position = Vector3(-2.0, 0.4, 10.0)
	lantern_lit = false
	state_changed.emit()


func set_objective(key: String) -> void:
	if objective_key == key:
		return
	objective_key = key
	objective_changed.emit(key)
	state_changed.emit()


func add_margin_note(note_key: String) -> void:
	if not margin_notes.has(note_key):
		margin_notes.append(note_key)
		margin_note_added.emit(note_key)
		state_changed.emit()


func collect_item(item_id: String, ink_reward: int = 1) -> bool:
	if collected_ever.get(item_id, false):
		return false
	collected_ever[item_id] = true
	inventory[item_id] = true
	memory_ink += ink_reward
	item_collected.emit(item_id)
	ink_changed.emit(memory_ink)
	state_changed.emit()
	return true


func has_item(item_id: String) -> bool:
	return inventory.get(item_id, false)


func consume_item(item_id: String) -> void:
	if inventory.has(item_id):
		inventory.erase(item_id)
		state_changed.emit()


func spend_ink_for(prop_id: String) -> bool:
	if spent_ink_props.get(prop_id, false):
		return false
	if memory_ink <= 0:
		return false
	memory_ink -= 1
	spent_ink_props[prop_id] = true
	ink_changed.emit(memory_ink)
	state_changed.emit()
	return true


func unlock_spirit(spirit_id: String) -> void:
	if not spirits.get(spirit_id, false):
		spirits[spirit_id] = true
		if spirit_id == "pocha":
			pocha_befriended = true
		spirit_unlocked.emit(spirit_id)
		state_changed.emit()


func mark_coast_restored() -> void:
	if is_coast_restored:
		return
	is_coast_restored = true
	spent_ink_props["bakery_sign"] = true
	set_objective("obj_return_wen")
	add_margin_note("margin_lighthouse")
	coast_restored.emit()
	state_changed.emit()


func set_touch_controls_mode(mode: String) -> void:
	if mode not in ["auto", "on", "off"]:
		mode = "auto"
	touch_controls_mode = mode
	touch_override_changed.emit(mode)


func should_show_touch_controls() -> bool:
	if touch_controls_mode == "on":
		return true
	if touch_controls_mode == "off":
		return false
	return DisplayServer.is_touchscreen_available()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"objective_key": objective_key,
		"memory_ink": memory_ink,
		"inventory": inventory.duplicate(true),
		"collected_ever": collected_ever.duplicate(true),
		"spent_ink_props": spent_ink_props.duplicate(true),
		"spirits": spirits.duplicate(true),
		"is_coast_restored": is_coast_restored,
		"pocha_befriended": pocha_befriended,
		"keeper_memory_seen": keeper_memory_seen,
		"mrs_wen_finale_seen": mrs_wen_finale_seen,
		"opening_choice": opening_choice,
		"margin_notes": margin_notes.duplicate(),
		"player_pos": [player_position.x, player_position.y, player_position.z],
		"lantern_lit": lantern_lit,
		"locale": LocalizationManager.current_locale
	}


func from_dict(d: Dictionary) -> void:
	objective_key = str(d.get("objective_key", "obj_survey_lighthouse"))
	memory_ink = int(d.get("memory_ink", 0))
	inventory = d.get("inventory", {}).duplicate(true)
	collected_ever = d.get("collected_ever", {}).duplicate(true)
	spent_ink_props = d.get("spent_ink_props", {"third_step": false, "bakery_sign": false}).duplicate(true)
	spirits = d.get("spirits", {"ember": true}).duplicate(true)
	is_coast_restored = bool(d.get("is_coast_restored", false))
	pocha_befriended = bool(d.get("pocha_befriended", false))
	keeper_memory_seen = bool(d.get("keeper_memory_seen", false))
	mrs_wen_finale_seen = bool(d.get("mrs_wen_finale_seen", false))
	opening_choice = int(d.get("opening_choice", 0))
	margin_notes.clear()
	for n in d.get("margin_notes", []):
		margin_notes.append(str(n))
	var pos_arr = d.get("player_pos", [-2.0, 0.4, 10.0])
	if pos_arr is Array and pos_arr.size() == 3:
		player_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	lantern_lit = bool(d.get("lantern_lit", false))
	if d.has("locale"):
		LocalizationManager.set_locale(str(d["locale"]))
	phase = Phase.EXPLORING
	state_changed.emit()
	objective_changed.emit(objective_key)
	ink_changed.emit(memory_ink)
	if is_coast_restored:
		coast_restored.emit()
