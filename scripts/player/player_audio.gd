extends RefCounted

## Manages player 3D SFX players, AudioBank drop-in loading, bus routing
## (SFX / Voice), and 5-surface footstep detection (tile, wood, concrete,
## gravel, grass).

const AUDIO_BANK := preload("res://scripts/audio_bank.gd")

const SURFACE_VOLUME_DB := {
	"tile": 2.5,
	"wood": 3.0,
	"concrete": 2.0,
	"gravel": 2.5,
	"grass": -1.0,
}

var p: CharacterBody3D = null


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	p = null


static func detect_surface(pos: Vector3) -> String:
	# Attic floor, raised animal barn & ramp, attic wooden stairs
	if pos.y >= 4.4:
		return "wood"
	if pos.x >= 34.0 and pos.x <= 50.0 and pos.z >= 25.5 and pos.z <= 33.5 and pos.y >= 0.4:
		return "wood"
	if pos.x >= 24.5 and pos.x <= 31.0 and pos.z >= 6.0 and pos.z <= 9.5 and pos.y > 0.35:
		return "wood"
	# Cellar, underground tunnel, roofed garage, garage back shack
	if pos.y < -0.6:
		return "concrete"
	if pos.x >= 40.0 and pos.x <= 49.5 and pos.z >= -16.5 and pos.z <= 1.6:
		return "concrete"
	# Ground-floor ancestral house heritage tiles
	if pos.x >= -0.5 and pos.x <= 40.0 and pos.z >= -16.5 and pos.z <= 20.5:
		return "tile"
	# Driveway gravel path & main asphalt road
	if (pos.z <= -25.5 and absf(pos.x - 16.0) <= 3.6) or pos.z <= -121.5:
		return "gravel"
	return "grass"


func setup_players() -> void:
	if p == null:
		return
	var sfx_bus := AUDIO_BANK.resolve_bus(&"SFX")
	var voice_bus := AUDIO_BANK.resolve_bus(&"Voice")

	if p.voice_player_3d:
		p.voice_player_3d.bus = voice_bus

	p.click_player_3d = AudioStreamPlayer3D.new()
	p.click_player_3d.name = "ClickPlayer3D"
	p.click_player_3d.bus = sfx_bus
	p.click_player_3d.stream = AUDIO_BANK.load_sound("sfx_click_switch", false)
	p.click_player_3d.unit_size = 5.0
	p.click_player_3d.max_distance = 18.0
	p.click_player_3d.volume_db = +2.0
	p.add_child(p.click_player_3d)

	p.crouch_player_3d = AudioStreamPlayer3D.new()
	p.crouch_player_3d.name = "CrouchPlayer3D"
	p.crouch_player_3d.bus = sfx_bus
	p.crouch_player_3d.stream = AUDIO_BANK.load_sound("sfx_crouch", false)
	p.crouch_player_3d.unit_size = 4.5
	p.crouch_player_3d.max_distance = 16.0
	p.crouch_player_3d.volume_db = +4.0
	p.add_child(p.crouch_player_3d)

	p.crank_player_3d = AudioStreamPlayer3D.new()
	p.crank_player_3d.name = "CrankPlayer3D"
	p.crank_player_3d.bus = sfx_bus
	p.crank_player_3d.stream = AUDIO_BANK.load_sound("sfx_crank_tick", false)
	p.crank_player_3d.unit_size = 6.0
	p.crank_player_3d.max_distance = 22.0
	p.crank_player_3d.volume_db = +5.0
	p.add_child(p.crank_player_3d)

	p.footstep_player_3d = AudioStreamPlayer3D.new()
	p.footstep_player_3d.name = "FootstepPlayer3D"
	p.footstep_player_3d.bus = sfx_bus
	p.footstep_player_3d.unit_size = 5.0
	p.footstep_player_3d.max_distance = 20.0
	p.footstep_player_3d.volume_db = +3.0
	p.add_child(p.footstep_player_3d)


func play_footstep_sfx() -> void:
	if p == null or not p.footstep_player_3d:
		return
	var surface := detect_surface(p.global_position)
	var variant := 1 if (int(p.step_counter) % 2 == 0) else 2
	p.step_counter += 1
	var stream: AudioStream = AUDIO_BANK.load_sound("sfx_footstep_%s_%d" % [surface, variant], false)
	if stream == null:
		stream = AUDIO_BANK.load_sound("sfx_footstep_wood_%d" % variant, false)
	if stream == null:
		return
	p.footstep_player_3d.stream = stream
	p.footstep_player_3d.volume_db = float(SURFACE_VOLUME_DB.get(surface, 2.5)) + randf_range(-0.8, 0.8)
	p.footstep_player_3d.pitch_scale = randf_range(0.93, 1.07)
	p.footstep_player_3d.play()


func play_click_sfx() -> void:
	if p != null and p.click_player_3d and p.click_player_3d.stream:
		p.click_player_3d.pitch_scale = randf_range(0.96, 1.04)
		p.click_player_3d.play()


func play_crouch_sfx() -> void:
	if p != null and p.crouch_player_3d and p.crouch_player_3d.stream:
		p.crouch_player_3d.pitch_scale = randf_range(0.94, 1.06)
		p.crouch_player_3d.play()


func play_crank_sfx() -> void:
	if p != null and p.crank_player_3d and p.crank_player_3d.stream:
		p.crank_player_3d.pitch_scale = randf_range(0.95, 1.05)
		p.crank_player_3d.play()
