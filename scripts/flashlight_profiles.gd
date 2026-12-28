extends RefCounted

## Central definitions for all 5 flashlight role profiles:
## normal, battery, crank, lantern, and uv.

const PROFILES := {
	"normal": {
		"display_name": "Standard Torch",
		"color": Color(1.0, 0.96, 0.88),
		"beam_color": Color(1.0, 0.96, 0.88, 0.05),
		"lens_color": Color(1.0, 0.95, 0.85, 0.75),
		"spot_range": 14.0,
		"spot_angle": 45.0,
		"base_energy": 2.0,
		"pontianak_sight": 18.0,
		"drains": false,
		"has_secondary": false,
		"secondary_mode": "none",
		"mobile_label": "",
		"lobby_desc": "Balanced beam with unlimited power.",
	},
	"battery": {
		"display_name": "Battery Torch",
		"color": Color(0.95, 0.98, 1.0),
		"beam_color": Color(1.0, 0.96, 0.88, 0.05),
		"lens_color": Color(1.0, 0.95, 0.85, 0.75),
		"spot_range": 18.0,
		"spot_angle": 38.0,
		"base_energy": 2.0,
		"overdrive_range": 28.0,
		"overdrive_angle": 26.0,
		"overdrive_energy": 3.4,
		"drain_speed": 0.5,
		"overdrive_drain_speed": 1.6,
		"pontianak_sight": 18.0,
		"overdrive_sight": 24.0,
		"flinch_range": 14.0,
		"flinch_hold_time": 0.45,
		"drains": true,
		"has_secondary": true,
		"secondary_mode": "hold",
		"mobile_label": "BOOST",
		"lobby_desc": "Long 18m beam. Hold special action for High-Beam Overdrive that can briefly flinch the Pontianak. Refill with spare batteries.",
	},
	"crank": {
		"display_name": "Pull-Cord Dynamo",
		"color": Color(1.0, 0.95, 0.82),
		"beam_color": Color(1.0, 0.96, 0.88, 0.05),
		"lens_color": Color(1.0, 0.95, 0.85, 0.75),
		"spot_range": 12.0,
		"spot_angle": 42.0,
		"base_energy": 2.0,
		"drain_speed": 0.75,
		"pontianak_sight": 18.0,
		"stabilize_duration": 2.5,
		"drains": true,
		"has_secondary": true,
		"secondary_mode": "hold",
		"mobile_label": "PULL",
		"lobby_desc": "Chest-mounted dynamo torch. Hold special action to yank the ripcord for infinite power and steady haunt flicker. Makes loud pull-cord noise.",
	},
	"lantern": {
		"display_name": "Lantern",
		"color": Color(1.0, 0.82, 0.52),
		"beam_color": Color(1.0, 0.82, 0.52, 0.05),
		"lens_color": Color(1.0, 0.86, 0.56, 0.80),
		"omni_range": 9.0,
		"omni_attenuation": 1.25,
		"base_energy": 2.0,
		"ignite_delay": 0.38,
		"held_ward_radius": 3.5,
		"held_ward_drain_mult": 0.75,
		"held_ward_regen_rate": 1.5,
		"ward_radius": 6.5,
		"ward_drain_mult": 0.45,
		"ward_regen_rate": 3.5,
		"ward_bleedout_mult": 0.45,
		"ward_revive_grace": 8.0,
		"pontianak_sight": 24.0,
		"drains": false,
		"has_secondary": true,
		"secondary_mode": "tap",
		"mobile_label": "PLACE",
		"lobby_desc": "Warm 360 degree light with a mild held aura. Place it down to unlock the full Sanity Ward (slows bleedout, boosts revive grace) at the risk of luring Pontianak.",
	},
	"uv": {
		"display_name": "UV Blacklight",
		"color": Color(0.68, 0.28, 0.98),
		"beam_color": Color(0.68, 0.28, 0.98, 0.08),
		"lens_color": Color(0.7, 0.3, 1.0, 0.85),
		"spot_range": 10.0,
		"spot_angle": 32.0,
		"base_energy": 1.3,
		"sweep_range": 16.0,
		"sweep_angle": 46.0,
		"sweep_energy": 2.2,
		"sweep_duration": 2.5,
		"sweep_cooldown": 10.0,
		"pontianak_sight": 13.5,
		"pocong_pull_mult": 0.60,
		"pocong_drain_mult": 0.75,
		"drains": false,
		"has_secondary": true,
		"secondary_mode": "tap",
		"mobile_label": "PULSE",
		"lobby_desc": "Low-profile purple beam that resists Pocong gaze pull and reveals hidden trails and item residue. Trigger special action to pulse.",
	},
}


static func get_profile(mode: String) -> Dictionary:
	var key := mode.to_lower()
	if PROFILES.has(key):
		return PROFILES[key]
	return PROFILES["normal"]


static func get_role_display_name(mode: String) -> String:
	var key := mode.to_lower()
	if key == "random" or key.is_empty():
		return "Random Role"
	return str(get_profile(key).get("display_name", "Standard Torch"))


static func get_lobby_role_desc(mode: String) -> String:
	var key := mode.to_lower()
	if key == "random" or key.is_empty():
		return "Mystery pick. Assigned an unpicked role when match begins."
	return str(get_profile(key).get("lobby_desc", "Balanced beam with unlimited power."))


static func get_pontianak_sight_range(mode: String, is_high_beam: bool = false) -> float:
	var prof := get_profile(mode)
	if mode.to_lower() == "battery" and is_high_beam:
		return float(prof.get("overdrive_sight", 24.0))
	return float(prof.get("pontianak_sight", 18.0))


static func is_draining_mode(mode: String) -> bool:
	return bool(get_profile(mode).get("drains", false))


static func get_tooltip_info(mode: String, is_touch: bool) -> Dictionary:
	var light_action := "Tap LIGHT" if is_touch else "Left-Click or press [F]"
	var hold_sec := "Hold LIGHT" if is_touch else "Hold Right-Click"
	var tap_sec := "Hold LIGHT" if is_touch else "Right-Click"

	match mode.to_lower():
		"battery":
			return {
				"title": "BATTERY FLASHLIGHT",
				"desc": "%s to toggle your shoulder-mounted 18m beam (works while carrying items).\n%s for High-Beam Overdrive (can briefly flinch the Pontianak). Refill with spare batteries." % [light_action, hold_sec],
			}
		"crank":
			return {
				"title": "PULL-CORD DYNAMO",
				"desc": "%s to toggle your chest-mounted torch (works while carrying items).\n%s to yank the ripcord and recharge (makes loud noise, steadies haunt flicker)." % [light_action, hold_sec],
			}
		"lantern":
			var lantern_sec := "Hold LIGHT to aim placement (keep holding to quick-place, or tap LIGHT to confirm)." if is_touch else "Right-Click to aim placement (hold to quick-place, or click to confirm)."
			return {
				"title": "KEROSENE LANTERN",
				"desc": "%s for a handheld 360 degree sanity ward with infinite fuel (set it down to free your hands).\n%s" % [light_action, lantern_sec],
			}
		"uv":
			return {
				"title": "UV BLACKLIGHT",
				"desc": "%s to shine your shoulder-mounted UV beam and reveal hidden trails and item residue.\n%s for a wide UV sweep pulse (works while carrying items). Resists Pocong gaze pull." % [light_action, tap_sec],
			}
		_:
			return {
				"title": "STANDARD TORCH",
				"desc": "%s to toggle your shoulder-mounted beam (works even while carrying items).\nUnlimited power, switch off when hiding." % light_action,
			}
