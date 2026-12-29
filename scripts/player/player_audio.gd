extends RefCounted

## Manages player 3D SFX players, AudioBank drop-in loading, bus routing
## (SFX / Voice), and 8-surface footstep detection (tile, wood, stairs,
## concrete, gravel, grass, dirt, metal).

const AUDIO_BANK := preload("res://scripts/audio_bank.gd")

const SURFACE_VOLUME_DB := {
	"tile": 2.0,
	"wood": 2.5,
	"stairs": 2.8,
	"concrete": 2.0,
	"gravel": 2.5,
	"grass": 1.5,
	"dirt": 1.8,
	"metal": 2.5,
}

const SURFACE_VARIANT_COUNT := {
	"tile": 5,
	"wood": 5,
	"stairs": 5,
	"concrete": 4,
	"gravel": 5,
	"grass": 6,
	"dirt": 5,
	"metal": 5,
}

var p: CharacterBody3D = null
var _last_step_variant: int = -1
var _last_step_surface: String = ""


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	p = null


static func detect_surface(pos: Vector3) -> String:
	# Attic floor & raised animal barn
	if pos.y >= 4.4:
		return "wood"
	if pos.x >= 34.0 and pos.x <= 50.0 and pos.z >= 25.5 and pos.z <= 33.5 and pos.y >= 0.4:
		return "wood"
	# Attic wooden stairs
	if pos.x >= 24.5 and pos.x <= 31.0 and pos.z >= 6.0 and pos.z <= 9.5 and pos.y > 0.35:
		return "stairs"
	# Cellar, underground tunnel, roofed garage, garage back shack
	if pos.y < -0.6:
		return "concrete"
	if (pos.x >= 40.0 and pos.x <= 45.35 and pos.z >= -12.8 and pos.z <= 1.6) or (pos.x >= 45.25 and pos.x <= 49.90 and pos.z >= -3.55 and pos.z <= -1.05):
		return "concrete"
	# Ground-floor ancestral house heritage tiles
	if pos.x >= -0.5 and pos.x <= 40.0 and pos.z >= -16.5 and pos.z <= 20.5:
		return "tile"
	# Driveway gravel path & main asphalt road
	if (pos.z <= -25.5 and absf(pos.x - 16.0) <= 3.6) or pos.z <= -121.5:
		return "gravel"
	# Barn-yard dirt ground
	if pos.x >= 32.0 and pos.z >= 21.0 and pos.y < 0.4:
		return "dirt"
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
	p.footstep_player_3d.unit_size = 5.5
	p.footstep_player_3d.max_distance = 20.0
	p.footstep_player_3d.volume_db = +3.0
	p.add_child(p.footstep_player_3d)


func play_footstep_sfx() -> void:
	if p == null or not p.footstep_player_3d:
		return
	var surface := detect_surface(p.global_position)
	var count: int = int(SURFACE_VARIANT_COUNT.get(surface, 2))
	var variant: int = randi_range(1, maxi(1, count))
	if count > 1 and surface == _last_step_surface and variant == _last_step_variant:
		variant = (variant % count) + 1
	_last_step_surface = surface
	_last_step_variant = variant
	p.step_counter += 1
	var stream: AudioStream = AUDIO_BANK.load_sound("sfx_footstep_%s_%d" % [surface, variant], false)
	if stream == null:
		stream = AUDIO_BANK.load_sound("sfx_footstep_wood_1", false)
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
		p.crank_player_3d.pitch_scale = randf_range(1.10, 1.24)
		p.crank_player_3d.play()
