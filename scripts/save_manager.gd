class_name SaveManagerClass
extends Node

## SaveManager handles Solo Campaign saves, Checkpoints, and Co-op Chapter Progression.

signal campaign_saved()
signal campaign_loaded(save_data: Dictionary)
signal chapter_unlocked(chapter_id: int, chapter_title: String)

const SAVE_DIR: String = "user://saves/"
const CAMPAIGN_SAVE_PATH: String = "user://saves/campaign_save.json"
const COOP_HOST_SAVE_PATH: String = "user://saves/coop_host_save.json"
const PROFILE_PATH: String = "user://saves/player_profile.json"

# Chapter Definitions
const CHAPTERS: Array[Dictionary] = [
	{
		"id": 1,
		"title": "Chapter 1: The Midnight Return",
		"subtitle": "The Midnight Return • Solo Story Campaign",
		"scene": "res://scenes/main.tscn"
	},
	{
		"id": 2,
		"title": "Chapter 2: The Beach Chalet",
		"subtitle": "Kandiez Sunrise Beach Resort • Gathering Clues",
		"scene": "res://scenes/main.tscn"
	}
]

var campaign_data: Dictionary = {}
var profile_data: Dictionary = {}


func _ready() -> void:
	_ensure_save_directory()
	_load_profile()
	_apply_cli_player_name()
	_load_campaign_data_silent()


func _apply_cli_player_name() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_user_args()
	all_args.append_array(OS.get_cmdline_args())
	for arg in all_args:
		if arg.begins_with("--name="):
			var raw_name := arg.substr(7).strip_edges()
			if raw_name.length() > 24:
				raw_name = raw_name.substr(0, 24)
			if not raw_name.is_empty():
				profile_data["player_name"] = raw_name
				_save_profile()
				var net := get_node_or_null("/root/NetworkManager")
				if net:
					net.local_player_name = raw_name
				print("SaveManager: Applied launcher player name '%s'" % raw_name)
			break


func _ensure_save_directory() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)


# --- Solo Campaign Save Management ---

func has_campaign_save() -> bool:
	return FileAccess.file_exists(CAMPAIGN_SAVE_PATH)


func get_campaign_save_summary() -> Dictionary:
	if not has_campaign_save():
		return {}
	
	var file := FileAccess.open(CAMPAIGN_SAVE_PATH, FileAccess.READ)
	if not file:
		return {}
	
	var json_str := file.get_as_text()
	var json := JSON.new()
	if json.parse(json_str) == OK and json.data is Dictionary:
		return json.data
	return {}


func load_campaign_save() -> Dictionary:
	var summary := get_campaign_save_summary()
	if not summary.is_empty():
		campaign_data = summary
		campaign_loaded.emit(campaign_data)
		print("SaveManager: Loaded campaign save - %s (%s)" % [
			campaign_data.get("chapter_title", "Chapter 1"),
			campaign_data.get("checkpoint_display", "Start")
		])
		return campaign_data
	return {}


func save_campaign_progress(chapter_id: int, chapter_title: String, checkpoint_id: String, checkpoint_display: String, story_flags: Dictionary = {}) -> bool:
	_ensure_save_directory()
	
	var net := get_node_or_null("/root/NetworkManager")
	var p_name: String = "Player"
	if net and not net.local_player_name.is_empty():
		p_name = net.local_player_name

	# Merge existing flags if available
	var merged_flags: Dictionary = campaign_data.get("story_flags", {}).duplicate()
	for k in story_flags:
		merged_flags[k] = story_flags[k]

	var save_obj := {
		"version": 1,
		"chapter_id": chapter_id,
		"chapter_title": chapter_title,
		"checkpoint_id": checkpoint_id,
		"checkpoint_display": checkpoint_display,
		"player_name": p_name,
		"timestamp": Time.get_datetime_string_from_system(),
		"story_flags": merged_flags
	}

	var file := FileAccess.open(CAMPAIGN_SAVE_PATH, FileAccess.WRITE)
	if not file:
		push_error("SaveManager: Failed to open save file for writing at %s" % CAMPAIGN_SAVE_PATH)
		return false

	var json_text := JSON.stringify(save_obj, "\t")
	file.store_string(json_text)
	file.close()

	campaign_data = save_obj
	campaign_saved.emit()
	print("SaveManager: Saved campaign progress -> %s : %s" % [chapter_title, checkpoint_display])

	# Also unlock in player profile
	unlock_chapter(chapter_id, chapter_title)
	return true


func delete_campaign_save() -> bool:
	if FileAccess.file_exists(CAMPAIGN_SAVE_PATH):
		var err := DirAccess.remove_absolute(CAMPAIGN_SAVE_PATH)
		campaign_data = {}
		print("SaveManager: Deleted campaign save.")
		return err == OK
	return false


# --- Player Profile & Chapter Progression ---

func _load_profile() -> void:
	if not FileAccess.file_exists(PROFILE_PATH):
		profile_data = {
			"version": 1,
			"unlocked_chapters": [1], # Chapter 1 unlocked by default
			"achievements": [],
			"player_name": ""
		}
		_save_profile()
		return

	var file := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if file:
		var json := JSON.new()
		if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
			profile_data = json.data
		file.close()

	if not profile_data.has("unlocked_chapters"):
		profile_data["unlocked_chapters"] = [1]

	var saved_name := str(profile_data.get("player_name", "")).strip_edges()
	if not saved_name.is_empty():
		var net := get_node_or_null("/root/NetworkManager")
		if net:
			net.local_player_name = saved_name


func get_player_name() -> String:
	return str(profile_data.get("player_name", "")).strip_edges()


func set_player_name(p_name: String) -> void:
	var clean := p_name.strip_edges()
	profile_data["player_name"] = clean
	_save_profile()
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_player_name = clean


func has_player_name() -> bool:
	var n: String = get_player_name()
	return not n.is_empty() and n.to_lower() != "player"


const DEFAULT_CUSTOM_AVATAR := {
	"gender": 0,         # 0 = Male, 1 = Female
	"skin": 1,
	"skin_color": "#d6a682",
	"face_style": 0,     # 0..10: Calm, Stern, Tired, Cheerful, Scared, Derp, Shocked, Smug, Gremlin, Silly Wink, Dizzy
	"hair_style": 0,     # 0..11: Short, Parted, Long, Bald, Afro, Spiky, Mohawk, Ponytail, Pigtails, Curly Bob, Pompadour, Bowl Cut
	"hair_color": "#1c1c21",
	"top_style": 0,      # 0..14: Tee, Hoodie, Jacket, Hi-Vis Vest, Tuxedo, Hospital Gown, Cardboard Armor, Rider, Firefighter, Sequin, Glow Skeleton, UV Lab Coat, UV Splatter, ECG Tech, Star Pajamas
	"top_color": "#24344d",
	"pants_color": "#1c2438",
	"shoes_style": 0,    # 0 = Classic, 1 = LED Sneakers, 2 = Glow-in-the-Dark
	"accessory": 0,      # 0..25: Hats/Helmets/Masks/Eyewear/Wings/Interactive Gear
}


func get_custom_avatar() -> Dictionary:
	var result := DEFAULT_CUSTOM_AVATAR.duplicate()
	var saved = profile_data.get("custom_avatar", null)
	if saved is Dictionary:
		for k in DEFAULT_CUSTOM_AVATAR:
			if saved.has(k):
				result[k] = saved[k]
	return result


func set_custom_avatar(avatar: Dictionary) -> void:
	var clean := DEFAULT_CUSTOM_AVATAR.duplicate()
	for k in DEFAULT_CUSTOM_AVATAR:
		if avatar.has(k):
			clean[k] = avatar[k]
	profile_data["custom_avatar"] = clean
	_save_profile()


const MAX_SAVED_AVATARS: int = 3


func get_saved_avatars() -> Array:
	var raw = profile_data.get("saved_avatars", [])
	var out: Array = []
	if raw is Array:
		for i in range(mini(raw.size(), MAX_SAVED_AVATARS)):
			out.append(raw[i])
	while out.size() < MAX_SAVED_AVATARS:
		out.append(null)
	return out


func save_avatar_slot(slot_idx: int, slot_name: String, avatar: Dictionary) -> void:
	if slot_idx < 0 or slot_idx >= MAX_SAVED_AVATARS:
		return
	var slots := get_saved_avatars()
	var clean := DEFAULT_CUSTOM_AVATAR.duplicate()
	for k in DEFAULT_CUSTOM_AVATAR:
		if avatar.has(k):
			clean[k] = avatar[k]
	var clean_name := slot_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Survivor %d" % (slot_idx + 1)
	slots[slot_idx] = { "name": clean_name.left(20), "avatar": clean }
	profile_data["saved_avatars"] = slots
	profile_data["active_avatar_slot"] = slot_idx
	profile_data["custom_avatar"] = clean
	_save_profile()


func get_active_avatar_slot() -> int:
	return int(profile_data.get("active_avatar_slot", 0))


func set_active_avatar_slot(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= MAX_SAVED_AVATARS:
		return
	profile_data["active_avatar_slot"] = slot_idx
	var slots := get_saved_avatars()
	if slots[slot_idx] is Dictionary and slots[slot_idx].get("avatar") is Dictionary:
		profile_data["custom_avatar"] = (slots[slot_idx]["avatar"] as Dictionary).duplicate()
	_save_profile()


func delete_avatar_slot(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= MAX_SAVED_AVATARS:
		return
	var slots := get_saved_avatars()
	slots[slot_idx] = null
	profile_data["saved_avatars"] = slots
	_save_profile()


func _save_profile() -> void:
	_ensure_save_directory()
	var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(profile_data, "\t"))
		file.close()


func unlock_chapter(chapter_id: int, chapter_title: String) -> void:
	var unlocked: Array = profile_data.get("unlocked_chapters", [1])
	if not unlocked.has(chapter_id):
		unlocked.append(chapter_id)
		profile_data["unlocked_chapters"] = unlocked
		_save_profile()
		chapter_unlocked.emit(chapter_id, chapter_title)
		print("SaveManager: Unlocked %s!" % chapter_title)


func get_unlocked_chapters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var unlocked: Array = profile_data.get("unlocked_chapters", [1])
	for ch in CHAPTERS:
		if unlocked.has(ch["id"]):
			result.append(ch)
	return result


# --- Co-op Host Save Management ---

func save_coop_host_progress(chapter_id: int, chapter_title: String, checkpoint_id: String, checkpoint_display: String) -> bool:
	_ensure_save_directory()
	var save_obj := {
		"version": 1,
		"chapter_id": chapter_id,
		"chapter_title": chapter_title,
		"checkpoint_id": checkpoint_id,
		"checkpoint_display": checkpoint_display,
		"timestamp": Time.get_datetime_string_from_system()
	}
	var file := FileAccess.open(COOP_HOST_SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save_obj, "\t"))
		file.close()
		print("SaveManager: Saved Co-op host progress -> %s" % chapter_title)
		unlock_chapter(chapter_id, chapter_title)
		return true
	return false


func _load_campaign_data_silent() -> void:
	if has_campaign_save():
		var summary := get_campaign_save_summary()
		if not summary.is_empty():
			campaign_data = summary
