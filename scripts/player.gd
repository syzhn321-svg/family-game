extends CharacterBody3D


class RadialProgressRing extends Control:
	var progress: float = 0.0:
		set(val):
			var clamped := clampf(val, 0.0, 1.0)
			if not is_equal_approx(progress, clamped):
				progress = clamped
				queue_redraw()
	var ring_radius: float = 24.0
	var ring_width: float = 3.5

	func _draw() -> void:
		var center := size * 0.5
		draw_arc(center, ring_radius, 0.0, TAU, 64, Color(0.0, 0.0, 0.0, 0.45), ring_width + 2.0, true)
		draw_arc(center, ring_radius, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.20), ring_width, true)
		if progress > 0.002:
			var start_a := -PI * 0.5
			var end_a := start_a + progress * TAU
			draw_arc(center, ring_radius, start_a, end_a, maxi(12, int(ceil(64.0 * progress))), Color(0.96, 0.97, 0.99, 0.96), ring_width, true)


# --- Player Nodes ---
@onready var nek: Node3D = $nek
@onready var head: Node3D = $nek/head
@onready var standing_collision_shape: CollisionShape3D = $standing_collision_shape
@onready var crouching_collision_shape: CollisionShape3D = $crouching_collision_shape
@onready var ray_cast_3d: RayCast3D = $RayCast3D
@onready var camera_3d: Camera3D = $nek/head/eyes/Camera3D
@onready var eyes: Node3D = $nek/head/eyes
@onready var visuals: Node3D = $visuals
@onready var body_mesh: MeshInstance3D = $visuals/body_mesh
@onready var head_mesh: MeshInstance3D = $visuals/head_mesh
@onready var synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer
@onready var flashlight: SpotLight3D = $nek/head/eyes/Camera3D/Flashlight
@onready var torch_body: MeshInstance3D = $nek/head/eyes/Camera3D/TorchBody
@onready var lantern_light: OmniLight3D = $nek/head/eyes/Camera3D/LanternLight
@onready var lantern_body: Node3D = $nek/head/eyes/Camera3D/LanternBody
@onready var beam_ray_cast: RayCast3D = $nek/head/eyes/Camera3D/Flashlight/BeamRayCast
@onready var lens_glow: MeshInstance3D = $nek/head/eyes/Camera3D/Flashlight/LensGlow
@onready var beam_mesh: MeshInstance3D = $nek/head/eyes/Camera3D/Flashlight/BeamMesh
@onready var name_tag: Label3D = $NameTag
const RETRO_SKELETON_SCRIPT := preload("res://scripts/retro_skeleton.gd")
const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
var retro_skeleton: Node3D = null
var _cosmetic_voip_level: float = 0.0

# --- First-Person Item Viewmodel Rig ---
var fp_rig: Node3D = null
var fp_item_container: Node3D = null
var fp_item_model: Node3D = null
var fp_right_arm: Node3D = null
var fp_left_arm: Node3D = null
var fp_crank_arm: Node3D = null
var _fp_crank_knob: Node3D = null
var _net_mgr: Node = null
var fp_sway_timer: float = 0.0
var fp_bob_timer: float = 0.0

# --- Proximity Voice Chat & Audio Nodes ---
const SFX_CLICK: AudioStream = preload("res://assets/audio/sfx_click_switch.wav")
const SFX_CROUCH: AudioStream = preload("res://assets/audio/sfx_crouch.wav")
const SFX_CRANK: AudioStream = preload("res://assets/audio/sfx_crank_tick.wav")
const SFX_STEP_1: AudioStream = preload("res://assets/audio/sfx_footstep_wood_1.wav")
const SFX_STEP_2: AudioStream = preload("res://assets/audio/sfx_footstep_wood_2.wav")

@onready var voice_player_3d: AudioStreamPlayer3D = $nek/head/VoicePlayer3D
@onready var voice_indicator: Label3D = $VoiceIndicator
@onready var voice_hud: CanvasLayer = $VoiceHUD
@onready var voice_mic_icon: Label = get_node_or_null("VoiceHUD/VoiceRoot/MarginContainer/VoiceHUDRow/VoicePanel/VoiceRow/MicIcon") if has_node("VoiceHUD/VoiceRoot/MarginContainer/VoiceHUDRow/VoicePanel/VoiceRow/MicIcon") else (get_node_or_null("VoiceHUD/VoiceRoot/MarginContainer/VoicePanel/VoiceRow/MicIcon") if has_node("VoiceHUD/VoiceRoot/MarginContainer/VoicePanel/VoiceRow/MicIcon") else get_node_or_null("VoiceHUD/MarginContainer/VoicePanel/VoiceRow/MicIcon"))
@onready var voice_label: Label = get_node_or_null("VoiceHUD/VoiceRoot/MarginContainer/VoiceHUDRow/VoicePanel/VoiceRow/VoiceLabel") if has_node("VoiceHUD/VoiceRoot/MarginContainer/VoiceHUDRow/VoicePanel/VoiceRow/VoiceLabel") else (get_node_or_null("VoiceHUD/VoiceRoot/MarginContainer/VoicePanel/VoiceRow/VoiceLabel") if has_node("VoiceHUD/VoiceRoot/MarginContainer/VoicePanel/VoiceRow/VoiceLabel") else get_node_or_null("VoiceHUD/MarginContainer/VoicePanel/VoiceRow/VoiceLabel"))
@onready var noise_waveform: Control = get_node_or_null("VoiceHUD/VoiceRoot/MarginContainer/VoiceHUDRow/NoiseWaveform")
@onready var crosshair_layer: CanvasLayer = $CrosshairLayer
@onready var crosshair_ring: TextureRect = $CrosshairLayer/CenterContainer/CrosshairRing if has_node("CrosshairLayer/CenterContainer/CrosshairRing") else null
@onready var crosshair_dot: ColorRect = $CrosshairLayer/CenterContainer/CrosshairDot if has_node("CrosshairLayer/CenterContainer/CrosshairDot") else null
var _action_progress_ring: RadialProgressRing = null
var _action_progress_active: bool = false
@onready var mobile_controls: CanvasLayer = $MobileControls

var _noise_wave_bars: Array[ColorRect] = []
var _noise_visual_level: float = 0.0
var _noise_wave_alpha: float = 0.0
var _noise_wave_t: float = 0.0

var click_player_3d: AudioStreamPlayer3D = null
var crouch_player_3d: AudioStreamPlayer3D = null
var crank_player_3d: AudioStreamPlayer3D = null
var footstep_player_3d: AudioStreamPlayer3D = null
var step_distance: float = 0.0
var step_counter: int = 0
var noise_impulse: float = 0.0
var base_nametag_y: float = 1.84
var _prev_flashlight_on: bool = false
var _was_crouching: bool = false
var _smoothed_aim_dist: float = 12.0

# --- Flashlight HUD Nodes ---
const SKETCHY_BATTERY_ICON_SCRIPT := preload("res://scripts/sketchy_battery_icon.gd")
@onready var flashlight_hud: CanvasLayer = $FlashlightHUD
var _flash_hud_root: Control = null
var _flash_battery_icon: Control = null
var _hud_size_preset: String = "Normal"

const VOIP_TRANSMITTER_SCRIPT := preload("res://scripts/voip_transmitter.gd")
const TWOVOIP_SPEAKER_SCENE: PackedScene = preload("res://addons/twovoip/voiphelper/two_voip_speaker.tscn")
const MINDSCAPE_REALM_SCRIPT := preload("res://scripts/mindscape_realm.gd")

enum VoiceMode { PUSH_TO_TALK, OPEN_MIC, ALWAYS_ON }
var voice_mode: VoiceMode = VoiceMode.OPEN_MIC
var is_mic_muted: bool = false
var voice_transmitter: VoipTransmitter = null
var voice_speaker: Node = null

# --- Mobile Touch Input State ---
var touch_move_vector: Vector2 = Vector2.ZERO
var touch_crouch_active: bool = false
var touch_crank_held: bool = false
var touch_interact_held: bool = false
var is_pouring_petrol: bool = false
var _pour_blend: float = 0.0
var _pour_anim_t: float = 0.0
var is_in_cutscene: bool = false
var seated_car: Node3D = null
var seated_car_slot: int = -1
enum HideState { NONE = 0, ENTERING = 1, HIDING = 2, EXITING = 3 }
var hiding_spot: Node3D = null
var is_hiding: bool = false
var _pocong_was_manifested: bool = false
var _pocong_hide_immune: bool = false
@export var hide_mode: int = 0
var _hide_state: int = HideState.NONE
var _hide_transition_t: float = 0.0
const HIDE_ENTER_DURATION: float = 0.72
const HIDE_EXIT_DURATION: float = 0.62
var _inside_wardrobe_spot: Node3D = null
var _wardrobe_fov_blend: float = 0.0
var _hide_start_pos: Vector3 = Vector3.ZERO
var _hide_target_pos: Vector3 = Vector3.ZERO
var _hide_exit_pos: Vector3 = Vector3.ZERO
var _hide_start_yaw: float = 0.0
var _hide_target_yaw: float = 0.0
var _hide_start_head_y: float = 0.0
var _hide_target_head_y: float = 0.0
var _hide_peek_limit_rad: float = deg_to_rad(45.0)
var _hide_pitch_min_rad: float = deg_to_rad(-26.0)
var _hide_pitch_max_rad: float = deg_to_rad(24.0)
var _pre_hide_pos: Vector3 = Vector3.ZERO
var _hide_vignette_layer: CanvasLayer = null
var _hide_vignette_rect: ColorRect = null
var _hide_vignette_mat: ShaderMaterial = null
var _hide_heartbeat_player: AudioStreamPlayer = null
var _hide_heartbeat_timer: float = 0.0
static var _cached_heartbeat_wav: AudioStreamWAV = null
var external_interact_available: bool = false
var external_interact_text: String = "USE"
var external_drop_available: bool = false
var interact_ray_cast: RayCast3D = null
var interact_prompt_label: Label = null
@export var is_lockpicking: bool = false
var _lockpick_target_pos: Vector3 = Vector3.ZERO
var _has_lockpick_target: bool = false
var _lockpick_stand_pos: Vector3 = Vector3.ZERO
var _lockpick_approaching: bool = false
var _lockpick_approach_timer: float = 0.0
var _lockpick_stall_timer: float = 0.0
const LOCKPICK_STAND_DIST: float = 0.56
const LOCKPICK_APPROACH_SPEED: float = 2.6
const LOCKPICK_APPROACH_MAX_TIME: float = 1.4
var _lockpick_fp_tool_r: Node3D = null
var _lockpick_fp_tool_l: Node3D = null
const DOOR_REACH_DURATION: float = 0.30
var _door_reach_timer: float = 0.0
var _door_reach_rattle: bool = false
var is_tooltip_open: bool = false
var _tooltip_layer: CanvasLayer = null
var _queued_tooltip_pages: Array[Dictionary] = []
const TOOLTIP_DISMISS_GRACE_MSEC: int = 700
var _tooltip_opened_msec: int = 0

# --- Laying / Waking Up Sequence (Synced across peers) ---
enum WakeState { LAYING = 0, WAKING = 1, AWAKE = 2 }
@export var wake_state: int = WakeState.AWAKE

enum LifeState { ALIVE = 0, DOWNED = 1, DEAD = 2 }
@export var life_state: int = LifeState.ALIVE:
	set(val):
		if life_state == val:
			return
		life_state = val
		if is_inside_tree() and not is_multiplayer_authority():
			_apply_remote_life_visuals()
const DOWNED_BLEEDOUT_DURATION: float = 105.0
var _downed_bleedout: float = DOWNED_BLEEDOUT_DURATION
var _revives_used_today: int = 0
var _revive_grace_timer: float = 0.0
var sanity_pills_count: int = 0
var _scream_player_3d: AudioStreamPlayer3D = null
static var _cached_scream_wav: AudioStreamWAV = null
var _paranoid_pulse_t: float = 0.0
var _life_overlay: CanvasLayer = null
var _life_label: Label = null
var _life_sub_label: Label = null

const MAX_SANITY: float = 100.0
const POCONG_SANITY_DRAIN_RATE: float = 28.0
const POCONG_LOCK_MAX_DIST: float = 24.0
const POCONG_ENTER_DOT: float = 0.72
const POCONG_EXIT_DOT: float = 0.42
const POCONG_EXIT_DOT_MOBILE: float = 0.50
const POCONG_DRAG_DAMPING: float = 0.68
const POCONG_DRAG_DAMPING_MOBILE: float = 0.86
const POCONG_ZOOM_FOV_NEAR: float = 38.0
const POCONG_ZOOM_FOV_FAR: float = 26.0
const POCONG_ZOOM_IN_SPEED: float = 8.5
const POCONG_ZOOM_OUT_SPEED: float = 7.5

@export var sanity: float = MAX_SANITY
var _base_camera_fov: float = 75.0
var _pocong_locked: bool = false
var _pocong_locked_node: Node3D = null
var _pocong_report_accum: float = 0.0
var _pocong_resist_timer: float = 0.0
@export var _pocong_stare_intensity: float = 0.0
@export var _sync_pos: Vector3 = Vector3.ZERO
@export var _sync_rot_y: float = 0.0
@export var _sync_nek_y: float = 0.0
@export var _sync_head_x: float = 0.0
var _has_remote_sync_init: bool = false
var _sanity_overlay_layer: CanvasLayer = null
var _sanity_overlay_rect: ColorRect = null
var _sanity_overlay_mat: ShaderMaterial = null
var _sanity_dread_player: AudioStreamPlayer = null
var _sanity_anim_t: float = 0.0
static var _cached_pocong_dread_wav: AudioStreamWAV = null
var _spectate_cam: Camera3D = null
var _spectate_idx: int = 0
var _spectate_target: Node3D = null
var _spectate_mindscape: Node3D = null
var _spectate_mindscape_target: Node3D = null
var _spectated_fp: bool = false
var _empty_spectate_recheck_timer: float = 0.0
var _last_spectate_cycle_msec: int = 0
var _remote_is_moving: bool = false
var _last_fp_has_flashlight: bool = false
var _last_fp_mode: String = ""
var _last_fp_light_on: bool = false
var _last_fp_slot: int = -1
var _last_fp_carried: String = ""

enum HotbarSlot { FLASHLIGHT = 0, ITEM = 1 }
const ITEM_DISPLAY_NAMES := {
	"sanity_pills": "Sanity Pills",
	"key_grille_living": "Living Grille Key",
	"key_grille_guest": "Guest Grille Key",
	"key_grille_porch": "Porch Side Key",
	"key_grille_garage": "Garage Grille Key",
	"key_grille_kitchen": "Back Door Key",
	"key_front_gate": "Front Gate Key",
	"key_back_gate": "Back Gate Key",
	"bolt_cutter": "Bolt Cutter",
	"crowbar": "Crowbar",
	"gate_fuse": "Gate Fuse",
	"car_battery": "Car Battery",
	"spark_plug": "Spark Plug",
	"petrol_can": "Petrol Can",
	"air_gun": "Air Gun",
	"car_key": "Car Key",
	"well_crank": "Well Crank",
}
# Items that can be used directly on self while held (shows mobile USE button;
# world-target items like keys are NOT listed here and instead unlock via door interact).
const SELF_USABLE_ITEMS: Array[String] = ["sanity_pills"]

@export var active_slot: int = HotbarSlot.FLASHLIGHT:
	set(val):
		var clamped := clampi(val, HotbarSlot.FLASHLIGHT, HotbarSlot.ITEM)
		if active_slot == clamped:
			return
		active_slot = clamped
		if is_inside_tree() and not is_multiplayer_authority():
			_update_light_visibility()
			_update_fp_item_model()

@export var carried_item_id: String = "":
	set(val):
		if carried_item_id == val:
			return
		carried_item_id = val
		sanity_pills_count = 1 if val == "sanity_pills" else 0
		if is_inside_tree() and not is_multiplayer_authority():
			_update_light_visibility()
			_update_fp_item_model()
var _hotbar_root: Control = null
var _last_hotbar_slot_sz: float = -1.0
var _item_slot_btn: Button = null
var _item_slot_label: Label = null
var _slot_corner_rects: Array[ColorRect] = []
var _hotbar_feedback_label: Label = null
var _hotbar_feedback_timer: float = 0.0
var _mindscape: Node3D = null
var _mindscape_sync_timer: float = 0.0
var _remote_mindscape_state: Array = []
var _remote_mindscape_time: float = DOWNED_BLEEDOUT_DURATION
@export var wake_progress: float = 1.0
const WAKE_UP_DURATION: float = 3.8
var _wake_overlay_layer: CanvasLayer = null
var _wake_overlay_rect: ColorRect = null

@export var has_flashlight: bool = false:
	set(val):
		has_flashlight = val
		if not has_flashlight:
			flashlight_is_on = false
		if is_inside_tree():
			_update_light_visibility()
			_update_fp_item_model()
			if is_multiplayer_authority():
				_update_flashlight_hud(0.0)
				_update_inventory_hud()

var mic_threshold: float = -36.0
var mic_sensitivity: float = 1.0
var mic_auto_sensitivity: bool = true
var remote_talking_timer: float = 0.0

# --- Identity & Host Sync ---
var crosshair_enabled: bool = false
@export var player_name: String = "Player":
	set(val):
		player_name = val
		if name_tag:
			name_tag.text = val

@export var character_name: String = "Syazril":
	set(val):
		character_name = val
		if is_inside_tree() and (retro_skeleton == null or not is_instance_valid(retro_skeleton) or retro_skeleton.character_name != val):
			setup_character_model(val)

@export var flashlight_is_on: bool = false:
	set(val):
		flashlight_is_on = val
		_update_light_visibility()

@export var flashlight_energy: float = 2.0:
	set(val):
		flashlight_energy = val
		_apply_flashlight_energy(val)

# --- Flashlight & Crank Battery System ---
@export var flashlight_mode: String = "normal":
	set(val):
		flashlight_mode = val
		_apply_role_profile()
		_update_light_visibility()
		_update_fp_item_model()
		if is_inside_tree() and is_multiplayer_authority():
			_update_flashlight_hud(0.0)

@export var flashlight_enabled_by_host: bool = true
@export var is_chased_by_pontianak: bool = false
var _haunt_light_mult: float = 1.0
var _haunt_flicker_phase: float = 0.0
@export var flashlight_battery: float = 100.0
const battery_drain_speed: float = 0.5        # ~3.3 minutes continuous use (Standard battery)
const crank_battery_drain_speed: float = 0.75  # ~2.2 minutes continuous use (Reduced longevity by 1/3)

# --- Hand-Crank Holding State (3-Phase Progression) ---
@export var is_cranking: bool = false
@export var crank_reach_blend: float = 0.0
var prev_remote_position: Vector3 = Vector3.ZERO
var crank_hold_timer: float = 0.0
var crank_tick_timer: float = 0.0
const CRANK_PHASE_1_DURATION: float = 0.35  # Phase 1: Movement slows down immediately
const CRANK_PHASE_2_DURATION: float = 0.55  # Phase 2: Second hand slowly reaches for crank
const CRANK_START_DELAY: float = 0.90       # Phase 3: Actual cranking & charging begins at 0.90s
const CRANK_TICK_INTERVAL: float = 0.34     # Nerfed: slower tick frequency
const CRANK_CHARGE_PER_TICK: float = 1.8    # Nerfed: down from 6.0! (takes ~19 ticks to full charge)
const CRANK_SLOWDOWN_FACTOR: float = 0.35   # Noticeable movement deceleration while cranking

# --- Movement Speeds (Horror Pacing) ---
const walking_speed: float = 2.45
const crouching_speed: float = 1.2
var current_speed: float = walking_speed

# --- Stealth & Noise (For Monster AI Detection) ---
var noise_level: float = 0.0  # 0.0 = silent/crouch, 1.0 = normal walk

# --- States ---
var walking: bool = false
var sprinting: bool = false  # Kept as false for any remote player/packet compatibility
var crouching: bool = false
var free_looking: bool = false

# --- Head Bobbing (Grounded Cadence) ---
const head_bobbing_walking_speed: float = 10.0
const head_bobbing_crouching_speed: float = 6.0

const head_bobbing_walking_intensity: float = 0.05
const head_bobbing_crouching_intensity: float = 0.02

var head_bobbing_vector: Vector2 = Vector2.ZERO
var head_bobbing_index: float = 0.0
var head_bobbing_current_intensity: float = 0.0

# --- Camera & Movement Vars ---
var crouching_depth: float = -0.5
var lerp_speed: float = 10.0
var free_look_tilt_amount: float = 5.0
var mouse_sens: float = 0.25
var direction: Vector3 = Vector3.ZERO


func _enter_tree() -> void:
	var id := name.to_int()
	if id != 0:
		set_multiplayer_authority(id)
	else:
		set_multiplayer_authority(1)


func _ready() -> void:
	_net_mgr = get_node_or_null("/root/NetworkManager")
	add_to_group("players")
	if synchronizer:
		synchronizer.set_multiplayer_authority(get_multiplayer_authority())

	# Duplicate beam and glow materials so individual player flicker/crank doesn't leak
	if beam_mesh and beam_mesh.mesh and beam_mesh.mesh.material:
		beam_mesh.material_override = beam_mesh.mesh.material.duplicate()
	if lens_glow and lens_glow.mesh and lens_glow.mesh.material:
		lens_glow.material_override = lens_glow.mesh.material.duplicate()
	if beam_ray_cast:
		beam_ray_cast.collision_mask = 1 | 2 | 4 | 8
		beam_ray_cast.add_exception(self)

	# Positional Audio Players for Flashlight Click, Crouch Rustle, Cranking Ratchet, and Footsteps
	click_player_3d = AudioStreamPlayer3D.new()
	click_player_3d.name = "ClickPlayer3D"
	click_player_3d.stream = SFX_CLICK
	click_player_3d.unit_size = 5.0
	click_player_3d.max_distance = 18.0
	click_player_3d.volume_db = +2.0
	add_child(click_player_3d)

	crouch_player_3d = AudioStreamPlayer3D.new()
	crouch_player_3d.name = "CrouchPlayer3D"
	crouch_player_3d.stream = SFX_CROUCH
	crouch_player_3d.unit_size = 4.5
	crouch_player_3d.max_distance = 16.0
	crouch_player_3d.volume_db = +4.0
	add_child(crouch_player_3d)

	crank_player_3d = AudioStreamPlayer3D.new()
	crank_player_3d.name = "CrankPlayer3D"
	crank_player_3d.stream = SFX_CRANK
	crank_player_3d.unit_size = 6.0
	crank_player_3d.max_distance = 22.0
	crank_player_3d.volume_db = +5.0
	add_child(crank_player_3d)

	footstep_player_3d = AudioStreamPlayer3D.new()
	footstep_player_3d.name = "FootstepPlayer3D"
	footstep_player_3d.unit_size = 5.0
	footstep_player_3d.max_distance = 20.0
	footstep_player_3d.volume_db = +3.0
	add_child(footstep_player_3d)

	var net := get_node_or_null("/root/NetworkManager")
	crosshair_enabled = false
	var v_mode_str: String = "ptt"
	if net:
		var settings: Dictionary = net.host_settings
		var my_id := get_multiplayer_authority()
		if net.players.has(my_id) and not str(net.players[my_id].get("role", "")).is_empty() and str(net.players[my_id].get("role", "")) != "random":
			flashlight_mode = str(net.players[my_id].get("role"))
		else:
			flashlight_mode = settings.get("flashlight_mode", "normal")
		flashlight_enabled_by_host = (flashlight_mode != "disabled") and settings.get("flashlight_enabled", true)
		_apply_role_profile()
		var show_tags: bool = settings.get("show_name_tags", true)
		if not is_multiplayer_authority():
			name_tag.visible = show_tags
		else:
			name_tag.visible = false

		if net.get("local_settings") != null:
			crosshair_enabled = bool(net.local_settings.get("crosshair_enabled", false))
			v_mode_str = str(net.local_settings.get("voice_mode", "open_mic"))
			mouse_sens = float(net.local_settings.get("mouse_sensitivity", 0.25))
			var raw_t: float = float(net.local_settings.get("mic_threshold", -36.0))
			if raw_t > 0.0:
				mic_threshold = 20.0 * (log(raw_t) / log(10.0))
			else:
				mic_threshold = raw_t
			mic_sensitivity = float(net.local_settings.get("mic_sensitivity", 1.0))
			mic_auto_sensitivity = bool(net.local_settings.get("mic_auto_sensitivity", true))

	if not flashlight_enabled_by_host:
		if torch_body:
			torch_body.visible = false
		if lantern_body:
			lantern_body.visible = false
		if flashlight:
			flashlight.visible = false
		if lantern_light:
			lantern_light.visible = false

	if camera_3d:
		_base_camera_fov = camera_3d.fov

	if is_multiplayer_authority():
		camera_3d.current = not is_in_cutscene
		if not (mobile_controls and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open()):
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _is_mobile_profile() else Input.MOUSE_MODE_CAPTURED)
		name_tag.visible = false
		if body_mesh:
			body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if head_mesh:
			head_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if voice_hud:
			voice_hud.visible = true
			if _is_mobile_profile():
				var v_margin := voice_hud.get_node_or_null("VoiceRoot/MarginContainer") as Control
				if v_margin:
					v_margin.offset_top = -62.0
					v_margin.offset_right = 340.0
				var v_mic := voice_hud.get_node_or_null("VoiceRoot/MarginContainer/VoiceHUDRow/VoicePanel/VoiceRow/MicIcon") as Label
				if v_mic:
					v_mic.add_theme_font_size_override("font_size", 19)
				var v_lbl := voice_hud.get_node_or_null("VoiceRoot/MarginContainer/VoiceHUDRow/VoicePanel/VoiceRow/VoiceLabel") as Label
				if v_lbl:
					v_lbl.add_theme_font_size_override("font_size", 19)
		if crosshair_layer:
			crosshair_layer.visible = true
			if crosshair_dot:
				crosshair_dot.visible = crosshair_enabled
			if crosshair_ring:
				crosshair_ring.visible = false
			var center_box := crosshair_layer.get_node_or_null("CenterContainer")
			if center_box and not _action_progress_ring:
				var is_mob_ring := _is_mobile_profile()
				_action_progress_ring = RadialProgressRing.new()
				_action_progress_ring.name = "ActionProgressRing"
				_action_progress_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_action_progress_ring.custom_minimum_size = Vector2(84, 84) if is_mob_ring else Vector2(64, 64)
				_action_progress_ring.ring_radius = 32.0 if is_mob_ring else 24.0
				_action_progress_ring.ring_width = 4.5 if is_mob_ring else 3.5
				_action_progress_ring.visible = false
				center_box.add_child(_action_progress_ring)
			if not interact_prompt_label:
				var is_mob_prompt := _is_mobile_profile()
				interact_prompt_label = Label.new()
				interact_prompt_label.name = "InteractPromptLabel"
				interact_prompt_label.anchor_left = 0.14 if is_mob_prompt else 0.20
				interact_prompt_label.anchor_right = 0.86 if is_mob_prompt else 0.80
				interact_prompt_label.anchor_top = 0.54 if is_mob_prompt else 0.55
				interact_prompt_label.anchor_bottom = 0.65 if is_mob_prompt else 0.63
				interact_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				interact_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
				interact_prompt_label.add_theme_font_size_override("font_size", 25 if is_mob_prompt else 14)
				interact_prompt_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88))
				interact_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
				interact_prompt_label.add_theme_constant_override("outline_size", 5 if is_mob_prompt else 4)
				interact_prompt_label.visible = false
				crosshair_layer.add_child(interact_prompt_label)
			_ensure_inventory_hud()
			_update_inventory_hud()
		if voice_indicator:
			voice_indicator.visible = false

		if v_mode_str == "always_on":
			voice_mode = VoiceMode.ALWAYS_ON
		elif v_mode_str == "open_mic":
			voice_mode = VoiceMode.OPEN_MIC
		else:
			voice_mode = VoiceMode.PUSH_TO_TALK

		_update_voice_hud_status(false, 0.0)
		_setup_voice_capture()

		if mobile_controls:
			mobile_controls.setup(self)
			mobile_controls.move_vector_changed.connect(func(v: Vector2) -> void: touch_move_vector = v)
			mobile_controls.look_dragged.connect(apply_touch_look)
			mobile_controls.crouch_toggled.connect(func(active: bool) -> void: touch_crouch_active = active)
			mobile_controls.flashlight_pressed.connect(_on_mobile_flashlight_pressed)
			mobile_controls.crank_held.connect(func(active: bool) -> void: touch_crank_held = active)
			mobile_controls.interact_pressed.connect(_trigger_interact)
			if mobile_controls.has_signal("interact_held"):
				mobile_controls.interact_held.connect(func(active: bool) -> void: touch_interact_held = active)
			mobile_controls.drop_pressed.connect(_trigger_drop)
			if mobile_controls.has_signal("use_item_pressed"):
				mobile_controls.use_item_pressed.connect(_trigger_use_item)
			if mobile_controls.has_signal("mic_mute_toggled"):
				mobile_controls.mic_mute_toggled.connect(toggle_mic_mute)

		if camera_3d and not interact_ray_cast:
			interact_ray_cast = RayCast3D.new()
			interact_ray_cast.name = "InteractRayCast"
			interact_ray_cast.target_position = Vector3(0.0, 0.0, -2.8)
			interact_ray_cast.collision_mask = 1 | 2 | 4 | 8
			interact_ray_cast.collide_with_areas = true
			interact_ray_cast.enabled = true
			camera_3d.add_child(interact_ray_cast)

		_ensure_flashlight_hud()
		_update_flashlight_hud(0.0)
	else:
		if flashlight_hud:
			flashlight_hud.visible = false
		camera_3d.current = false
		if body_mesh:
			body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if head_mesh:
			head_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if voice_hud:
			voice_hud.visible = false
		if crosshair_layer:
			crosshair_layer.visible = false
		if mobile_controls:
			mobile_controls.queue_free()
		_setup_voice_playback()

	_update_light_visibility()
	_apply_flashlight_energy(flashlight_energy)

	# Initialize Fears to Fathom retro character skeleton
	var char_to_use := character_name
	if has_meta("character_name"):
		char_to_use = str(get_meta("character_name"))
	elif net and net.players.has(get_multiplayer_authority()):
		char_to_use = str(net.players[get_multiplayer_authority()].get("character", character_name))
	if char_to_use.is_empty() or char_to_use == "random":
		char_to_use = "Syazril"
	prev_remote_position = global_position
	if is_multiplayer_authority() or _sync_pos == Vector3.ZERO:
		_sync_pos = position
		_sync_rot_y = rotation.y
		_sync_nek_y = nek.rotation.y if nek else 0.0
		_sync_head_x = head.rotation.x if head else 0.0
	character_name = char_to_use
	setup_character_model(char_to_use)


func setup_character_model(char_name: String) -> void:
	if char_name.is_empty() or char_name == "random":
		char_name = "Custom"
	if body_mesh:
		body_mesh.visible = false
	if head_mesh:
		head_mesh.visible = false

	if retro_skeleton and is_instance_valid(retro_skeleton):
		retro_skeleton.queue_free()

	var avatar_dict: Dictionary = {}
	if has_meta("custom_avatar") and get_meta("custom_avatar") is Dictionary:
		avatar_dict = get_meta("custom_avatar") as Dictionary
	if avatar_dict.is_empty():
		var net := get_node_or_null("/root/NetworkManager")
		var pid := name.to_int()
		if pid <= 0:
			pid = get_multiplayer_authority()
		if net and net.players.has(pid) and net.players[pid].get("avatar") is Dictionary:
			avatar_dict = net.players[pid]["avatar"]
	if avatar_dict.is_empty() and is_multiplayer_authority():
		var save_mgr := get_node_or_null("/root/SaveManager")
		if save_mgr and save_mgr.has_method("get_custom_avatar"):
			avatar_dict = save_mgr.get_custom_avatar()

	retro_skeleton = RETRO_SKELETON_SCRIPT.create_character(char_name, avatar_dict)
	if visuals:
		visuals.add_child(retro_skeleton)

	# Male characters are taller/wider than female characters (matched directly to RetroSkeleton geometry)
	var is_male_char: bool = (int(avatar_dict.get("gender", 0)) == 0) if (char_name.to_lower() in ["custom", "survivor"]) else not (char_name.to_lower() in ["amelya", "aleysa"])
	var col_radius: float = 0.24 if is_male_char else 0.20
	var stand_h: float = 1.76 if is_male_char else 1.58
	var crouch_h: float = 1.16 if is_male_char else 1.06

	if nek:
		nek.position.y = 1.64 if is_male_char else 1.48
	if standing_collision_shape:
		standing_collision_shape.position.y = stand_h * 0.5
		if standing_collision_shape.shape is CapsuleShape3D:
			var s_cap := standing_collision_shape.shape.duplicate() as CapsuleShape3D
			s_cap.radius = col_radius
			s_cap.height = stand_h
			standing_collision_shape.shape = s_cap
	if crouching_collision_shape:
		crouching_collision_shape.position.y = crouch_h * 0.5
		if crouching_collision_shape.shape is CapsuleShape3D:
			var c_cap := crouching_collision_shape.shape.duplicate() as CapsuleShape3D
			c_cap.radius = col_radius
			c_cap.height = crouch_h
			crouching_collision_shape.shape = c_cap
	if ray_cast_3d:
		ray_cast_3d.target_position = Vector3(0.0, stand_h + 0.02, 0.0)
	base_nametag_y = 1.84 if is_male_char else 1.66
	if name_tag:
		name_tag.position.y = base_nametag_y

	if is_multiplayer_authority() and not is_in_cutscene:
		retro_skeleton.set_first_person(true)
	else:
		retro_skeleton.set_first_person(false)

	# Ensure player body is perfectly upright with 0 pitch or roll lean
	rotation.x = 0.0
	rotation.z = 0.0

	_setup_fp_rig()


func _setup_fp_rig() -> void:
	if (not is_multiplayer_authority() and not _spectated_fp) or is_in_cutscene or life_state == LifeState.DEAD:
		if fp_rig and is_instance_valid(fp_rig):
			fp_rig.visible = false
		return

	if fp_rig == null or not is_instance_valid(fp_rig):
		fp_rig = Node3D.new()
		fp_rig.name = "FPRig"
		camera_3d.add_child(fp_rig)

		fp_item_container = Node3D.new()
		fp_item_container.name = "FPItemContainer"
		fp_rig.add_child(fp_item_container)

	fp_rig.visible = true
	_update_fp_arm_models()
	_update_fp_item_model()


func _update_fp_arm_models() -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return

	if fp_right_arm and is_instance_valid(fp_right_arm):
		fp_right_arm.queue_free()
		fp_right_arm = null
	if fp_left_arm and is_instance_valid(fp_left_arm):
		fp_left_arm.queue_free()
		fp_left_arm = null

	var palette: Dictionary = RETRO_SKELETON_SCRIPT.get_character_palette(character_name)
	var skin_col: Color = palette.get("skin", Color(0.80, 0.62, 0.48))
	var sleeve_col: Color = palette.get("shirt", Color(0.25, 0.25, 0.30))

	fp_right_arm = ITEM_MODELS_SCRIPT.build_fp_arm(skin_col, sleeve_col, false)
	fp_rig.add_child(fp_right_arm)

	fp_left_arm = ITEM_MODELS_SCRIPT.build_fp_arm(skin_col, sleeve_col, true)
	fp_left_arm.visible = false
	fp_rig.add_child(fp_left_arm)


func _update_fp_item_model() -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return

	if fp_item_model and is_instance_valid(fp_item_model):
		fp_item_model.queue_free()
		fp_item_model = null
		fp_crank_arm = null
		_fp_crank_knob = null

	if torch_body:
		torch_body.visible = false
	if lantern_body:
		lantern_body.visible = false

	if active_slot == HotbarSlot.ITEM:
		if fp_left_arm:
			fp_left_arm.visible = false
		if carried_item_id.is_empty():
			if fp_right_arm:
				fp_right_arm.visible = false
			return
		if fp_right_arm:
			fp_right_arm.visible = true
		fp_item_model = ITEM_MODELS_SCRIPT.create_item(carried_item_id, true, false)
		if fp_item_model:
			fp_item_container.add_child(fp_item_model)
			fp_item_container.position = Vector3(0.20, -0.22, -0.36)
			fp_item_container.rotation_degrees = Vector3(4.0, -14.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.20, -0.22, -0.36)
				fp_right_arm.rotation_degrees = Vector3(10.0, -10.0, 2.0)
		return

	if not has_flashlight or not flashlight_enabled_by_host or flashlight_mode == "disabled":
		if fp_right_arm:
			fp_right_arm.visible = false
		if fp_left_arm:
			fp_left_arm.visible = false
		return

	if fp_right_arm:
		fp_right_arm.visible = true

	fp_item_model = ITEM_MODELS_SCRIPT.create_item(flashlight_mode, true, flashlight_is_on and flashlight_enabled_by_host and (flashlight_energy > 0.05))
	if fp_item_model:
		fp_item_container.add_child(fp_item_model)
		fp_crank_arm = fp_item_model.get_meta("crank_arm") if fp_item_model.has_meta("crank_arm") else null
		_fp_crank_knob = fp_crank_arm.get_node_or_null("Knob") as Node3D if (fp_crank_arm and is_instance_valid(fp_crank_arm)) else null
		ITEM_MODELS_SCRIPT.set_item_light_state(fp_item_model, flashlight_is_on and flashlight_enabled_by_host and (flashlight_energy > 0.05), flashlight_mode)

		# Position item container and arms in camera screen view
		if flashlight_mode == "lantern":
			fp_item_container.position = Vector3(0.24, -0.11, -0.38)
			fp_item_container.rotation_degrees = Vector3(4.0, -8.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.24, -0.11, -0.38)
				fp_right_arm.rotation_degrees = Vector3(12.0, -12.0, 4.0)
		elif flashlight_mode == "crank":
			fp_item_container.position = Vector3(0.20, -0.20, -0.38)
			fp_item_container.rotation_degrees = Vector3(3.0, -5.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.20, -0.20, -0.38)
				fp_right_arm.rotation_degrees = Vector3(8.0, -8.0, 2.0)
		else:
			# Normal flashlight, UV flashlight, Battery
			fp_item_container.position = Vector3(0.20, -0.20, -0.38)
			fp_item_container.rotation_degrees = Vector3(3.0, -5.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.20, -0.20, -0.38)
				fp_right_arm.rotation_degrees = Vector3(8.0, -8.0, 2.0)

		# Align dynamic light sources to match lens or lantern mantle
		var offset: Vector3 = fp_item_model.get_meta("light_offset") if fp_item_model.has_meta("light_offset") else Vector3(0, 0, -0.1)
		var world_light_pos: Vector3 = fp_item_container.position + fp_item_container.transform.basis * offset
		if flashlight:
			flashlight.position = world_light_pos
		if lantern_light:
			lantern_light.position = world_light_pos


func _update_fp_rig(delta: float) -> void:
	if (not is_multiplayer_authority() and not _spectated_fp) or is_in_cutscene or not fp_rig or not is_instance_valid(fp_rig):
		return

	if life_state == LifeState.DEAD:
		fp_rig.visible = false
		if fp_item_container:
			fp_item_container.visible = false
		return

	if life_state == LifeState.DOWNED:
		_update_paranoid_fp_hands(delta)
		return

	if is_lockpicking:
		_update_lockpick_fp_hands(delta)
		return

	if is_under_bed_hiding():
		return

	if _lockpick_fp_tool_r and is_instance_valid(_lockpick_fp_tool_r):
		_lockpick_fp_tool_r.visible = false
	if _lockpick_fp_tool_l and is_instance_valid(_lockpick_fp_tool_l):
		_lockpick_fp_tool_l.visible = false

	if fp_item_container and not fp_item_container.visible:
		fp_item_container.visible = true

	if wake_state != WakeState.AWAKE:
		if wake_state == WakeState.WAKING:
			_update_wake_fp_arms(wake_progress)
		else:
			fp_rig.visible = false
		return
	elif not fp_rig.visible:
		fp_rig.visible = true
		fp_rig.position = Vector3.ZERO
		_update_fp_item_model()

	fp_sway_timer += delta
	# Subtle natural breathing sway in first person
	var sway_x := cos(fp_sway_timer * 1.4) * 0.003
	var sway_y := sin(fp_sway_timer * 2.8) * 0.003

	# Movement bobbing in first person
	var bob_x: float = 0.0
	var bob_y: float = 0.0
	var is_moving_fp: bool = (is_on_floor() and walking and velocity.length() > 0.1) if is_multiplayer_authority() else _remote_is_moving
	if is_moving_fp:
		var bob_cadence := 9.0
		var bob_amp := 0.008
		fp_bob_timer += delta * bob_cadence
		bob_y = sin(fp_bob_timer) * bob_amp
		bob_x = cos(fp_bob_timer * 0.5) * (bob_amp * 0.6)
	else:
		fp_bob_timer = 0.0

	var crouch_off_y := -0.04 if crouching else 0.0

	fp_rig.position = fp_rig.position.lerp(
		Vector3(sway_x + bob_x, sway_y + bob_y + crouch_off_y, 0.0),
		delta * 12.0
	)

	# Cranking animation in first person (3-stage visual progression, only when Flashlight slot is active)
	if is_flashlight_slot_active() and flashlight_mode == "crank" and (is_cranking or crank_reach_blend > 0.01):
		if fp_left_arm:
			fp_left_arm.visible = true
			var knob_node: Node3D = _fp_crank_knob if (_fp_crank_knob and is_instance_valid(_fp_crank_knob)) else null
			var crank_target_pos: Vector3
			if knob_node and is_instance_valid(knob_node):
				# Lock hand directly to the 3D position of the crank knob on the right side of the flashlight!
				var target_pos: Vector3 = fp_rig.to_local(knob_node.global_position)
				crank_target_pos = target_pos + Vector3(0.012, 0.0, 0.038)
			else:
				var crank_rot: float = fp_crank_arm.rotation.x if (fp_crank_arm and is_instance_valid(fp_crank_arm)) else 0.0
				var knob_y: float = -0.20 + cos(crank_rot) * 0.045
				var knob_z: float = -0.36 + sin(crank_rot) * 0.045
				crank_target_pos = Vector3(0.252, knob_y, knob_z)

			# Resting / start pose off to the bottom-left of screen
			var rest_pos := Vector3(-0.06, -0.40, -0.36)
			var rest_rot := Vector3(12.0, 20.0, -8.0)
			var crank_rot_deg := Vector3(18.0, 38.0, -14.0)

			var blend_val := 1.0 if is_cranking else clampf(crank_reach_blend, 0.0, 1.0)
			fp_left_arm.position = rest_pos.lerp(crank_target_pos, blend_val)
			fp_left_arm.rotation_degrees = rest_rot.lerp(crank_rot_deg, blend_val)

		# Phase 3: Only rotate crank arm when actually cranking
		if is_cranking and fp_crank_arm and is_instance_valid(fp_crank_arm):
			fp_crank_arm.rotation.x += delta * 24.0
	elif _door_reach_timer > 0.0:
		if fp_left_arm and is_instance_valid(fp_left_arm):
			fp_left_arm.visible = true
			var p := clampf(1.0 - (_door_reach_timer / DOOR_REACH_DURATION), 0.0, 1.0)
			var reach_in := _get_door_reach_blend()
			var rest_pos := Vector3(-0.26, -0.34, -0.18)
			var rest_rot := Vector3(8.0, -14.0, -6.0)
			var peak_pos := Vector3(-0.13, -0.17, -0.33)
			var peak_rot := Vector3(18.0, -24.0, -12.0)
			if _door_reach_rattle:
				var rattle_t := clampf((p - 0.22) / 0.44, 0.0, 1.0)
				var jiggle := sin(rattle_t * TAU * 2.5) * sin(rattle_t * PI)
				peak_pos += Vector3(0.010 * jiggle, 0.006 * jiggle, -0.012 * absf(jiggle))
				peak_rot += Vector3(3.0 * jiggle, -5.0 * jiggle, -11.0 * jiggle)
			else:
				var turn_t := sin(clampf((p - 0.22) / 0.44, 0.0, 1.0) * PI)
				peak_pos += Vector3(0.015 * turn_t, -0.010 * turn_t, -0.025 * turn_t)
				peak_rot += Vector3(-5.0 * turn_t, -6.0 * turn_t, -16.0 * turn_t)
			fp_left_arm.position = rest_pos.lerp(peak_pos, reach_in)
			fp_left_arm.rotation_degrees = rest_rot.lerp(peak_rot, reach_in)
	else:
		if fp_left_arm and fp_left_arm.visible:
			fp_left_arm.visible = false

	# Petrol can pouring animation in first person
	var want_pour := is_pouring_petrol and active_slot == HotbarSlot.ITEM and carried_item_id == "petrol_can"
	var prev_pour := _pour_blend
	_pour_blend = move_toward(_pour_blend, 1.0 if want_pour else 0.0, delta * 6.0)
	if _pour_blend > 0.002:
		_pour_anim_t += delta
		var glug := sin(_pour_anim_t * 9.5) * 3.5
		if fp_item_container and is_instance_valid(fp_item_container):
			fp_item_container.position = Vector3(0.20, -0.22, -0.36).lerp(Vector3(0.06, -0.17, -0.45), _pour_blend)
			fp_item_container.rotation_degrees = Vector3(4.0, -14.0, 0.0).lerp(Vector3(-26.0 + glug, 10.0, 48.0), _pour_blend)
		if fp_right_arm and is_instance_valid(fp_right_arm):
			fp_right_arm.position = Vector3(0.20, -0.22, -0.36).lerp(Vector3(0.11, -0.19, -0.43), _pour_blend)
			fp_right_arm.rotation_degrees = Vector3(10.0, -10.0, 2.0).lerp(Vector3(-12.0 + glug * 0.5, 4.0, 32.0), _pour_blend)
	elif prev_pour > 0.002 and active_slot == HotbarSlot.ITEM and carried_item_id == "petrol_can":
		if fp_item_container and is_instance_valid(fp_item_container):
			fp_item_container.position = Vector3(0.20, -0.22, -0.36)
			fp_item_container.rotation_degrees = Vector3(4.0, -14.0, 0.0)
		if fp_right_arm and is_instance_valid(fp_right_arm):
			fp_right_arm.position = Vector3(0.20, -0.22, -0.36)
			fp_right_arm.rotation_degrees = Vector3(10.0, -10.0, 2.0)


func _process(delta: float) -> void:
	if is_in_cutscene:
		if retro_skeleton and is_instance_valid(retro_skeleton):
			retro_skeleton.update_pose(0.0, false, false, delta, false, "", false, 0.0, false, 0.0, wake_state, wake_progress)
		return

	if is_lockpicking or life_state != LifeState.ALIVE or wake_state != WakeState.AWAKE:
		_door_reach_timer = 0.0
	elif _door_reach_timer > 0.0:
		_door_reach_timer = maxf(0.0, _door_reach_timer - delta)
	var door_reach_blend: float = _get_door_reach_blend()

	var active_held_mode: String = carried_item_id if (active_slot == HotbarSlot.ITEM and not carried_item_id.is_empty()) else (flashlight_mode if is_flashlight_slot_active() else "")
	var head_pitch: float = head.rotation.x if head else 0.0
	var is_light_active: bool = is_flashlight_slot_active() and flashlight_is_on and (flashlight_energy > 0.05)

	if is_multiplayer_authority():
		if wake_state == WakeState.WAKING and life_state == LifeState.ALIVE:
			wake_progress = minf(wake_progress + delta / WAKE_UP_DURATION, 1.0)
			_update_wake_first_person()
			if wake_progress >= 1.0:
				wake_state = WakeState.AWAKE
				wake_progress = 1.0
				_clear_wake_overlay()
				if nek:
					nek.rotation.y = 0.0
				if head:
					head.position = Vector3.ZERO
					head.rotation.x = 0.0
					head.rotation.y = 0.0
				if eyes:
					eyes.position = Vector3.ZERO
					eyes.rotation.z = 0.0
				if fp_rig and is_instance_valid(fp_rig):
					fp_rig.visible = true
					fp_rig.position = Vector3.ZERO
					fp_rig.rotation = Vector3.ZERO
				_update_fp_item_model()
		_update_fp_rig(delta)
		_sync_light_positions()

		if retro_skeleton and is_instance_valid(retro_skeleton):
			retro_skeleton.update_pose(
				current_speed,
				walking and is_on_floor(),
				crouching,
				delta,
				false,
				active_held_mode,
				is_cranking and is_flashlight_slot_active(),
				head_pitch,
				is_light_active,
				crank_reach_blend,
				wake_state,
				wake_progress,
				life_state == LifeState.DOWNED,
				life_state == LifeState.DEAD,
				is_lockpicking,
				door_reach_blend,
				hide_mode
			)
			_update_cosmetic_reactivity(delta, current_speed)
	else:
		# Smoothly interpolate remote peer transform & camera orientation from throttled 20Hz sync
		if _sync_pos != Vector3.ZERO or position == Vector3.ZERO:
			if not _has_remote_sync_init or position.distance_squared_to(_sync_pos) > 16.0:
				position = _sync_pos
				rotation.y = _sync_rot_y
				if nek:
					nek.rotation.y = _sync_nek_y
				if head:
					head.rotation.x = _sync_head_x
				prev_remote_position = global_position
				_has_remote_sync_init = true
			else:
				var interp_t := 1.0 - exp(-18.0 * delta)
				position = position.lerp(_sync_pos, interp_t)
				rotation.y = lerp_angle(rotation.y, _sync_rot_y, interp_t)
				if nek:
					nek.rotation.y = lerp_angle(nek.rotation.y, _sync_nek_y, interp_t)
				if head:
					head.rotation.x = lerp_angle(head.rotation.x, _sync_head_x, interp_t)

		if head:
			if life_state == LifeState.DOWNED:
				head.position.y = lerpf(head.position.y, -0.35, clampf(delta * 12.0, 0.0, 1.0))
			elif hide_mode == 2 or hide_mode == 3:
				var prone_y := -(nek.position.y - 0.20) if nek else -1.44
				head.position.y = lerpf(head.position.y, prone_y, clampf(delta * 12.0, 0.0, 1.0))
			elif life_state == LifeState.ALIVE and wake_state == WakeState.AWAKE:
				head.position.y = lerpf(head.position.y, crouching_depth if crouching else 0.0, clampf(delta * 12.0, 0.0, 1.0))

		if prev_remote_position == Vector3.ZERO:
			prev_remote_position = global_position
		var moved_dist := (global_position - prev_remote_position).length()
		prev_remote_position = global_position
		var remote_speed: float = moved_dist / maxf(delta, 0.001)
		var remote_moving: bool = remote_speed > 0.15
		_remote_is_moving = remote_moving

		# Remote peer footsteps in 3D positional audio
		if remote_moving and not crouching:
			step_distance += remote_speed * delta
			if step_distance >= 1.40:
				step_distance -= 1.40
				_play_footstep_sfx()
		else:
			step_distance = 0.0

		if flashlight_is_on != _prev_flashlight_on:
			_prev_flashlight_on = flashlight_is_on
			_play_click_sfx()

		if _spectated_fp:
			_update_fp_rig(delta)

		if retro_skeleton and is_instance_valid(retro_skeleton):
			_paranoid_pulse_t += delta
			retro_skeleton.update_pose(
				remote_speed,
				remote_moving,
				crouching,
				delta,
				false,
				active_held_mode,
				is_cranking and is_flashlight_slot_active(),
				head_pitch,
				is_light_active,
				crank_reach_blend,
				wake_state,
				wake_progress,
				life_state == LifeState.DOWNED,
				life_state == LifeState.DEAD,
				is_lockpicking,
				door_reach_blend,
				hide_mode
			)
			retro_skeleton.set_paranoid_outline(life_state == LifeState.DOWNED, _paranoid_pulse_t)
			_update_cosmetic_reactivity(delta, remote_speed)

		_sync_light_positions()

	# Nametag & Voice Indicator follow player posture (laying, waking up, crouching, standing)
	if name_tag:
		var target_tag_y: float = base_nametag_y
		if wake_state == WakeState.LAYING:
			target_tag_y = 0.65
		elif wake_state == WakeState.WAKING:
			target_tag_y = lerpf(0.65, base_nametag_y, _wake_smootherstep(wake_progress))
		elif crouching:
			target_tag_y = base_nametag_y - 0.45
		name_tag.position.y = lerpf(name_tag.position.y, target_tag_y, delta * 12.0)
		if voice_indicator:
			voice_indicator.position.y = name_tag.position.y + 0.18
		# Proximity and distance culling:
		# Closer than 2.0m: hide completely so it NEVER obstructs camera or touch HUD controls
		# 2.0m to 3.0m: smoothly fade in
		# 3.0m to 14.0m: fully visible with natural 3D perspective scaling
		# 14.0m to 18.0m: fade into darkness
		# Beyond 18.0m: hidden
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if life_state == LifeState.DEAD or is_multiplayer_authority() or _spectated_fp or hide_mode == 1 or hide_mode == 2:
			name_tag.visible = false
			if voice_indicator:
				voice_indicator.visible = false
		elif cam:
			var dist := cam.global_position.distance_to(name_tag.global_position)
			var net := _get_net_mgr()
			var show_tags: bool = true
			if net:
				show_tags = bool(net.host_settings.get("show_name_tags", true))
			if not show_tags or dist < 2.0 or dist > 18.0:
				name_tag.visible = false
			else:
				name_tag.visible = true
				var alpha: float = 0.85
				if dist < 3.0:
					alpha = clampf((dist - 2.0) / 1.0, 0.0, 1.0) * 0.85
				elif dist > 14.0:
					alpha = clampf((18.0 - dist) / 4.0, 0.0, 1.0) * 0.85
				name_tag.modulate.a = alpha
				name_tag.outline_modulate.a = alpha * 0.90


func _get_aim_target(origin: Vector3, fwd: Vector3) -> Vector3:
	var space_state := get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() else null
	var target_dist := 20.0
	if space_state:
		# Start 0.35m ahead of origin to never intersect own body/colliders
		var ray_start: Vector3 = origin + fwd * 0.35
		var ray_end: Vector3 = origin + fwd * 25.0
		var excludes: Array[RID] = [get_rid()]
		# Ignore players/characters for aim convergence so walking in front of the beam
		# never jerks the flashlight angle sideways.
		for _i in range(4):
			var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
			query.exclude = excludes
			query.collision_mask = 1 | 2 | 4 | 8
			var result := space_state.intersect_ray(query)
			if result.is_empty():
				break
			var col = result.get("collider")
			if col is CharacterBody3D:
				excludes.append(result.get("rid"))
				continue
			var hit_pos: Vector3 = result.get("position", ray_end)
			# Minimum distance of 1.2m prevents extreme light angling when hugging walls
			target_dist = clampf(origin.distance_to(hit_pos), 1.2, 20.0)
			break
	var dt := get_physics_process_delta_time() if is_inside_tree() else 0.016
	_smoothed_aim_dist = lerpf(_smoothed_aim_dist, target_dist, clampf(dt * 10.0, 0.0, 1.0))
	return origin + fwd * _smoothed_aim_dist


func _sync_light_positions() -> void:
	if not flashlight and not lantern_light:
		return

	if is_multiplayer_authority() or _spectated_fp:
		# Local First-Person: Lights emanate from first-person viewmodel in camera
		if fp_item_model and is_instance_valid(fp_item_model) and fp_item_container:
			var offset: Vector3 = fp_item_model.get_meta("light_offset") if fp_item_model.has_meta("light_offset") else Vector3(0, 0, -0.1)
			var world_light_pos: Vector3 = fp_item_container.position + fp_item_container.transform.basis * offset
			if flashlight:
				flashlight.position = world_light_pos
				# Dynamic surface convergence: hits the exact same spot on walls/doors
				var cam_node: Camera3D = camera_3d if camera_3d else (head.get_node_or_null("eyes/Camera3D") as Camera3D)
				if cam_node:
					var cam_fwd: Vector3 = -cam_node.global_transform.basis.z
					var aim_target_world: Vector3 = _get_aim_target(cam_node.global_position, cam_fwd)
					flashlight.look_at(aim_target_world, cam_node.global_transform.basis.y)
				else:
					flashlight.rotation = Vector3.ZERO
			if lantern_light:
				var cam_node_l: Camera3D = camera_3d if camera_3d else (head.get_node_or_null("eyes/Camera3D") as Camera3D)
				if cam_node_l:
					# Prevent steep camera downward pitch from plunging the OmniLight below waist/table height
					var safe_local := world_light_pos
					safe_local.y = maxf(safe_local.y, -0.32)
					var desired_world: Vector3 = cam_node_l.to_global(safe_local)
					desired_world.y = maxf(desired_world.y, cam_node_l.global_position.y - 0.36)
					lantern_light.global_position = _get_safe_lantern_world_pos(cam_node_l.global_position, desired_world)
				else:
					lantern_light.position = world_light_pos
	else:
		# Remote Third-Person: Lights, lens flare orb and volumetric beam emanate directly from 3D item in character's hand
		if retro_skeleton and is_instance_valid(retro_skeleton) and retro_skeleton.held_item_mount:
			var mount: Node3D = retro_skeleton.held_item_mount
			var item_mdl: Node3D = retro_skeleton.held_item_model
			var target_node: Node3D = item_mdl if (item_mdl and is_instance_valid(item_mdl)) else mount
			var offset: Vector3 = target_node.get_meta("light_offset") if target_node.has_meta("light_offset") else Vector3(0.0, 0.0, -0.09)

			var emit_pos: Vector3 = target_node.global_position + target_node.global_transform.basis * offset
			if flashlight:
				flashlight.global_position = emit_pos
				if flashlight_mode == "lantern":
					flashlight.global_rotation = target_node.global_rotation
				else:
					var aim_fwd: Vector3 = -head.global_transform.basis.z if head else -global_transform.basis.z
					var aim_up: Vector3 = head.global_transform.basis.y if head else Vector3.UP
					var head_pos: Vector3 = head.global_position if head else (global_position + Vector3(0.0, 1.8, 0.0))
					# Dynamic surface convergence: matches 1st person aim target on walls/doors perfectly!
					var aim_target: Vector3 = _get_aim_target(head_pos, aim_fwd)
					flashlight.look_at(aim_target, aim_up)
					if item_mdl and is_instance_valid(item_mdl) and not is_cranking:
						item_mdl.global_rotation = flashlight.global_rotation
			if lantern_light:
				var chest_pos: Vector3 = head.global_position if head else (global_position + Vector3(0.0, 1.4, 0.0))
				lantern_light.global_position = _get_safe_lantern_world_pos(chest_pos, emit_pos)


func _get_safe_lantern_world_pos(origin_global: Vector3, desired_global: Vector3) -> Vector3:
	if not is_inside_tree() or not get_world_3d():
		return desired_global
	var space := get_world_3d().direct_space_state
	if not space:
		return desired_global

	var safe_pos := desired_global
	var delta := safe_pos - origin_global
	var dist := delta.length()
	if dist > 0.01:
		var query := PhysicsRayQueryParameters3D.create(origin_global, safe_pos, 1, [get_rid()])
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit.get("position", safe_pos)
			var hit_dist := origin_global.distance_to(hit_pos)
			var clamped_dist := maxf(0.0, hit_dist - 0.18)
			safe_pos = origin_global + (delta / dist) * clamped_dist

	# Keep OmniLight at least 16cm above any low surface (desks/tables/counters) directly beneath it
	var down_from := safe_pos + Vector3(0.0, 0.24, 0.0)
	var down_to := safe_pos - Vector3(0.0, 0.16, 0.0)
	var down_q := PhysicsRayQueryParameters3D.create(down_from, down_to, 1, [get_rid()])
	var down_hit := space.intersect_ray(down_q)
	if not down_hit.is_empty():
		var surf_y: float = (down_hit.get("position", safe_pos) as Vector3).y
		if safe_pos.y < surf_y + 0.16:
			safe_pos.y = minf(origin_global.y + 0.05, surf_y + 0.16)

	return safe_pos


func setup_role(role_name: String) -> void:
	flashlight_mode = role_name
	flashlight_enabled_by_host = (flashlight_mode != "disabled")
	_apply_role_profile()
	_update_light_visibility()
	_update_fp_item_model()
	if flashlight_hud:
		flashlight_hud.visible = is_multiplayer_authority() and has_flashlight and flashlight_enabled_by_host and _is_draining_flashlight_mode(flashlight_mode) and not is_in_cutscene
	if is_multiplayer_authority() and mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()
	_update_flashlight_hud(0.0)


func pickup_flashlight(mode: String) -> void:
	if not mode.is_empty():
		flashlight_mode = mode
	flashlight_enabled_by_host = (flashlight_mode != "disabled")
	has_flashlight = true
	flashlight_battery = 100.0
	active_slot = HotbarSlot.FLASHLIGHT
	_apply_role_profile()
	flashlight_is_on = true
	_prev_flashlight_on = true
	_update_light_visibility()
	_update_fp_item_model()
	if is_multiplayer_authority():
		if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
			mobile_controls._check_platform_visibility()
		_update_flashlight_hud(0.0)
		_update_inventory_hud()
		_sync_inventory_rpc()
		_play_click_sfx()
		_show_flashlight_tooltip(flashlight_mode)


func play_door_reach_anim(is_locked_rattle: bool = false) -> void:
	if life_state != LifeState.ALIVE or wake_state != WakeState.AWAKE or is_in_cutscene or is_lockpicking:
		return
	_door_reach_timer = DOOR_REACH_DURATION
	_door_reach_rattle = is_locked_rattle
	if is_multiplayer_authority():
		var mp := get_tree().get_multiplayer() if is_inside_tree() else null
		if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
			_rpc_play_door_reach_anim.rpc(is_locked_rattle)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_play_door_reach_anim(is_locked_rattle: bool = false) -> void:
	if life_state != LifeState.ALIVE or wake_state != WakeState.AWAKE or is_in_cutscene or is_lockpicking:
		return
	_door_reach_timer = DOOR_REACH_DURATION
	_door_reach_rattle = is_locked_rattle


func _get_door_reach_blend() -> float:
	if _door_reach_timer <= 0.0:
		return 0.0
	var p := clampf(1.0 - (_door_reach_timer / DOOR_REACH_DURATION), 0.0, 1.0)
	if p < 0.42:
		return smoothstep(0.0, 0.42, p)
	return 1.0 - smoothstep(0.42, 1.0, p)


func set_lockpicking(active: bool, target_pos: Vector3 = Vector3.ZERO, stand_pos: Vector3 = Vector3.ZERO) -> void:
	is_lockpicking = active
	if active:
		velocity = Vector3.ZERO
		walking = false
		crouching = true
		if not _was_crouching:
			_play_crouch_sfx()
			_was_crouching = true
		_has_lockpick_target = (target_pos != Vector3.ZERO)
		_lockpick_target_pos = target_pos
		_lockpick_approach_timer = 0.0
		_lockpick_stall_timer = 0.0
		if stand_pos != Vector3.ZERO:
			_lockpick_stand_pos = stand_pos
		elif _has_lockpick_target:
			var away_xz := Vector2(global_position.x - target_pos.x, global_position.z - target_pos.z)
			if away_xz.length_squared() > 0.001:
				var away_dir := away_xz.normalized()
				_lockpick_stand_pos = Vector3(target_pos.x + away_dir.x * LOCKPICK_STAND_DIST, global_position.y, target_pos.z + away_dir.y * LOCKPICK_STAND_DIST)
			else:
				_lockpick_stand_pos = global_position
		_lockpick_approaching = _has_lockpick_target and Vector2(_lockpick_stand_pos.x - global_position.x, _lockpick_stand_pos.z - global_position.z).length() > 0.06
	else:
		_has_lockpick_target = false
		_lockpick_approaching = false
		_lockpick_approach_timer = 0.0
		_lockpick_stall_timer = 0.0
		if _lockpick_fp_tool_r and is_instance_valid(_lockpick_fp_tool_r):
			_lockpick_fp_tool_r.visible = false
		if _lockpick_fp_tool_l and is_instance_valid(_lockpick_fp_tool_l):
			_lockpick_fp_tool_l.visible = false
		_update_fp_item_model()
	if is_multiplayer_authority():
		var menu_open: bool = mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open()
		if active:
			if not _is_mobile_profile() and not menu_open:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			if crosshair_ring:
				crosshair_ring.visible = false
			if crosshair_dot:
				crosshair_dot.visible = false
			set_action_progress(false, 0.0)
			if interact_prompt_label:
				interact_prompt_label.visible = false
			if voice_hud:
				voice_hud.visible = false
			if crosshair_layer:
				crosshair_layer.visible = false
			if flashlight_hud:
				flashlight_hud.visible = false
			if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
				mobile_controls._check_platform_visibility()
		else:
			if not is_in_cutscene:
				if not menu_open:
					Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _is_mobile_profile() else Input.MOUSE_MODE_CAPTURED)
				if voice_hud:
					voice_hud.visible = true
				if crosshair_layer:
					crosshair_layer.visible = true
				if flashlight_hud:
					flashlight_hud.visible = has_flashlight and flashlight_enabled_by_host and _is_draining_flashlight_mode(flashlight_mode)
				if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
					mobile_controls._check_platform_visibility()


func show_hint_notice(msg: String) -> void:
	if not is_multiplayer_authority() or is_tooltip_open:
		return
	if _tooltip_layer and is_instance_valid(_tooltip_layer):
		_tooltip_layer.queue_free()
		_tooltip_layer = null

	_tooltip_layer = CanvasLayer.new()
	_tooltip_layer.name = "FlashlightTooltipLayer"
	_tooltip_layer.layer = 30
	add_child(_tooltip_layer)

	var is_touch := _is_mobile_profile()
	var lbl := Label.new()
	lbl.text = msg
	lbl.anchor_left = 0.12 if is_touch else 0.20
	lbl.anchor_right = 0.88 if is_touch else 0.80
	lbl.anchor_top = 0.63
	lbl.anchor_bottom = 0.73
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 23 if is_touch else 13)
	lbl.add_theme_color_override("font_color", Color(0.78, 0.80, 0.82))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	lbl.add_theme_constant_override("outline_size", 5 if is_touch else 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_layer.add_child(lbl)

	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		if not is_tooltip_open and _tooltip_layer and is_instance_valid(_tooltip_layer):
			_tooltip_layer.queue_free()
			_tooltip_layer = null
	)


func _get_net_mgr() -> Node:
	if _net_mgr == null or not is_instance_valid(_net_mgr):
		_net_mgr = get_node_or_null("/root/NetworkManager")
	return _net_mgr


func _is_mobile_profile() -> bool:
	if mobile_controls != null and mobile_controls.get("is_touch_active") == true:
		return true
	var net := _get_net_mgr()
	if net and net.has_method("is_mobile_ui"):
		return bool(net.is_mobile_ui())
	return OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func close_flashlight_tooltip(force_close: bool = false) -> void:
	if force_close:
		_queued_tooltip_pages.clear()
	elif not _queued_tooltip_pages.is_empty():
		var next_page: Dictionary = _queued_tooltip_pages.pop_front()
		_display_tooltip_page(next_page)
		return
	is_tooltip_open = false
	if _tooltip_layer and is_instance_valid(_tooltip_layer):
		_tooltip_layer.queue_free()
		_tooltip_layer = null
	if is_multiplayer_authority():
		var menu_open: bool = mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open()
		if not is_in_cutscene and not is_lockpicking and not _is_mobile_profile() and not menu_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _show_flashlight_tooltip(mode: String) -> void:
	if not is_multiplayer_authority():
		return
	_queued_tooltip_pages.clear()

	var is_touch: bool = _is_mobile_profile()
	var light_action := "Tap LIGHT" if is_touch else "Left-Click or press [F]"
	var crank_action := "Hold CRANK" if is_touch else "Hold [C] or [R]"

	var title_txt := "STANDARD TORCH"
	var desc_txt := "%s to toggle your beam.\nUnlimited power, switch off when hiding." % light_action
	match mode.to_lower():
		"battery":
			title_txt = "BATTERY FLASHLIGHT"
			desc_txt = "%s to toggle a focused beam.\nBattery drains over time, turn off when hiding." % light_action
		"crank":
			title_txt = "HAND-CRANK DYNAMO"
			desc_txt = "%s to toggle light.\n%s to wind and recharge (makes loud noise)." % [light_action, crank_action]
		"lantern":
			title_txt = "KEROSENE LANTERN"
			desc_txt = "%s for a 360 degree glow with infinite fuel.\nIlluminates the room, but makes you easy to spot." % light_action
		"uv":
			title_txt = "UV BLACKLIGHT"
			desc_txt = "%s to shine ultraviolet light.\nInfinite charge, reveals hidden paranormal traces." % light_action

	if not is_touch:
		_queued_tooltip_pages.append({
			"title": "FLASHLIGHT & INVENTORY CONTROLS",
			"desc": "Left-Click or press [F] to toggle your light while holding it.\nPress [TAB] or [Q] to switch between your flashlight and inventory slot.",
			"page_tag": "2 / 2",
		})

	_display_tooltip_page({
		"title": title_txt,
		"desc": desc_txt,
		"page_tag": "" if is_touch else "1 / 2",
	})


func _display_tooltip_page(page: Dictionary) -> void:
	if _tooltip_layer and is_instance_valid(_tooltip_layer):
		_tooltip_layer.queue_free()
		_tooltip_layer = null

	var is_touch: bool = _is_mobile_profile()
	is_tooltip_open = true
	_tooltip_opened_msec = Time.get_ticks_msec()
	if not is_touch:
		var menu_open: bool = mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open()
		if not menu_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if crosshair_ring:
		crosshair_ring.visible = false
	if crosshair_dot:
		crosshair_dot.visible = false
	set_action_progress(false, 0.0)
	if interact_prompt_label:
		interact_prompt_label.visible = false

	_tooltip_layer = CanvasLayer.new()
	_tooltip_layer.name = "FlashlightTooltipLayer"
	_tooltip_layer.layer = 30
	add_child(_tooltip_layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.0, 0.0, 0.0, 0.58)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_layer.add_child(center)

	var panel := Panel.new()
	panel.name = "TooltipModalPanel"
	panel.custom_minimum_size = Vector2(860, 380) if is_touch else Vector2(580, 260)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.03, 0.96)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.28)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 12)
	vbox.add_child(header_row)

	var header := Label.new()
	header.text = str(page.get("title", ""))
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_font_size_override("font_size", 28 if is_touch else 19)
	header.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	header_row.add_child(header)

	var page_tag := str(page.get("page_tag", ""))
	if not page_tag.is_empty():
		var page_lbl := Label.new()
		page_lbl.text = page_tag
		page_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_lbl.add_theme_font_size_override("font_size", 18 if is_touch else 13)
		page_lbl.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62, 0.92))
		header_row.add_child(page_lbl)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(1.0, 1.0, 1.0, 0.78)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(divider)

	var body := Label.new()
	body.text = str(page.get("desc", ""))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("font_size", 24 if is_touch else 15)
	body.add_theme_color_override("font_color", Color(0.88, 0.88, 0.88, 0.96))
	vbox.add_child(body)

	var sub_rule := ColorRect.new()
	sub_rule.custom_minimum_size = Vector2(0, 1)
	sub_rule.color = Color(1.0, 1.0, 1.0, 0.18)
	sub_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sub_rule)

	var hint_lbl := Label.new()
	hint_lbl.text = "Tap anywhere to continue" if is_touch else "Click anywhere or press any key to continue"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_font_size_override("font_size", 19 if is_touch else 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.68, 0.68, 0.90))
	vbox.add_child(hint_lbl)


func is_seated_in_car() -> bool:
	return seated_car != null and is_instance_valid(seated_car) and seated_car_slot >= 0


func enter_car_seat(car: Node3D, slot: int) -> void:
	if car == null or not is_instance_valid(car) or slot < 0:
		return
	seated_car = car
	seated_car_slot = slot
	crouching = false
	walking = false
	velocity = Vector3.ZERO
	flashlight_is_on = false
	if standing_collision_shape:
		standing_collision_shape.disabled = true
	if crouching_collision_shape:
		crouching_collision_shape.disabled = true
	if fp_rig and is_instance_valid(fp_rig):
		fp_rig.visible = false
	if car.has_method("get_seat_world_transform"):
		var seat_xf: Transform3D = car.get_seat_world_transform(slot)
		global_position = seat_xf.origin
		rotation.y = seat_xf.basis.get_euler().y
	if nek:
		nek.rotation.y = 0.0
	if head:
		head.position.y = 0.0


func exit_car_seat(exit_world_pos: Vector3) -> void:
	seated_car = null
	seated_car_slot = -1
	velocity = Vector3.ZERO
	global_position = exit_world_pos
	if standing_collision_shape:
		standing_collision_shape.disabled = false
	if crouching_collision_shape:
		crouching_collision_shape.disabled = true
	if nek:
		nek.rotation.y = 0.0
	if fp_rig and is_instance_valid(fp_rig) and not is_in_cutscene:
		fp_rig.visible = is_multiplayer_authority()


func is_player_hiding() -> bool:
	return is_hiding


func is_under_bed_hiding() -> bool:
	return _hide_state != HideState.NONE


func is_fully_under_bed() -> bool:
	return _hide_state == HideState.HIDING and hiding_spot != null and is_instance_valid(hiding_spot)


func is_fully_hiding() -> bool:
	return is_fully_under_bed()


func enter_hiding_spot(spot: Node3D, hide_world_pos: Vector3, exit_world_pos: Vector3, face_yaw: float, peek_limit_deg: float = 40.0, spot_kind: int = 0) -> void:
	if spot == null or not is_instance_valid(spot):
		return
	_pre_hide_pos = exit_world_pos
	hiding_spot = spot
	is_hiding = false
	hide_mode = 3 if spot_kind == 1 else 1
	_hide_state = HideState.ENTERING
	_hide_transition_t = 0.0
	_hide_peek_limit_rad = deg_to_rad(peek_limit_deg)
	_hide_pitch_min_rad = deg_to_rad(-14.0)
	_hide_pitch_max_rad = deg_to_rad(22.0)

	var nek_y := nek.position.y if nek else 1.64
	_hide_target_head_y = -(nek_y - 0.20)

	_hide_start_pos = global_position
	_hide_target_pos = hide_world_pos
	_hide_exit_pos = exit_world_pos
	_hide_start_yaw = rotation.y
	_hide_target_yaw = face_yaw
	_hide_start_head_y = head.position.y if head else 0.0

	crouching = false
	_was_crouching = false
	walking = false
	is_cranking = false
	crank_reach_blend = 0.0
	velocity = Vector3.ZERO
	if standing_collision_shape:
		standing_collision_shape.disabled = true
	if crouching_collision_shape:
		crouching_collision_shape.disabled = true
	if fp_rig and is_instance_valid(fp_rig):
		fp_rig.visible = is_multiplayer_authority()
	if fp_item_container and is_instance_valid(fp_item_container):
		fp_item_container.visible = false
	if is_multiplayer_authority():
		_ensure_hide_vignette()
		_hide_heartbeat_timer = 0.25
		if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
			mobile_controls._check_platform_visibility()


func exit_hiding_spot(fallback_exit_pos: Vector3) -> void:
	if _hide_state == HideState.NONE:
		return
	is_hiding = false
	if hide_mode == 2:
		hide_mode = 3
	_hide_state = HideState.EXITING
	_hide_transition_t = 0.0
	_hide_start_pos = global_position
	_hide_start_head_y = head.position.y if head else _hide_target_head_y
	if _hide_exit_pos == Vector3.ZERO:
		_hide_exit_pos = _pre_hide_pos if _pre_hide_pos != Vector3.ZERO else fallback_exit_pos
	if nek:
		_hide_start_yaw = rotation.y + nek.rotation.y
		rotation.y = _hide_start_yaw
		nek.rotation.y = 0.0
	else:
		_hide_start_yaw = rotation.y
	_hide_target_yaw = _hide_start_yaw


func force_exit_hiding_immediate() -> void:
	var ward_spot := _inside_wardrobe_spot if (_inside_wardrobe_spot != null and is_instance_valid(_inside_wardrobe_spot)) else hiding_spot
	if hiding_spot != null and is_instance_valid(hiding_spot):
		if hiding_spot.has_method("request_clear_occupant"):
			hiding_spot.request_clear_occupant(get_multiplayer_authority())
		elif hiding_spot.has_method("clear_occupant"):
			hiding_spot.clear_occupant(get_multiplayer_authority())
	if _hide_state != HideState.NONE:
		if _hide_exit_pos != Vector3.ZERO:
			global_position = _hide_exit_pos
		elif _pre_hide_pos != Vector3.ZERO:
			global_position = _pre_hide_pos
	elif ward_spot != null and is_instance_valid(ward_spot) and ward_spot.has_method("get_front_stand_world_pos"):
		global_position = ward_spot.get_front_stand_world_pos()
	hiding_spot = null
	_inside_wardrobe_spot = null
	is_hiding = false
	_pocong_was_manifested = false
	_pocong_hide_immune = false
	hide_mode = 0
	_hide_state = HideState.NONE
	_hide_transition_t = 0.0
	_wardrobe_fov_blend = 0.0
	_hide_exit_pos = Vector3.ZERO
	_pre_hide_pos = Vector3.ZERO
	velocity = Vector3.ZERO
	if head:
		head.position.y = 0.0
		head.rotation.x = 0.0
	if eyes:
		eyes.rotation.z = 0.0
	if nek:
		nek.rotation.y = 0.0
	if camera_3d and is_instance_valid(camera_3d):
		camera_3d.fov = _base_camera_fov
	if life_state == LifeState.ALIVE:
		if standing_collision_shape:
			standing_collision_shape.disabled = false
		if crouching_collision_shape:
			crouching_collision_shape.disabled = true
	if fp_item_container and is_instance_valid(fp_item_container):
		fp_item_container.visible = true
	if fp_rig and is_instance_valid(fp_rig) and not is_in_cutscene and life_state == LifeState.ALIVE:
		fp_rig.visible = is_multiplayer_authority()
		_update_fp_item_model()
	_set_hide_vignette_amount(0.0)
	_restore_interact_prompt_layout()
	if is_multiplayer_authority() and mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()


func set_cutscene_mode(active: bool) -> void:
	is_in_cutscene = active
	if retro_skeleton and is_instance_valid(retro_skeleton):
		retro_skeleton.set_first_person(not active and is_multiplayer_authority())
	if active:
		wake_state = WakeState.LAYING
		wake_progress = 0.0
		if is_multiplayer_authority():
			flashlight_is_on = false
			_update_wake_first_person()
			if fp_rig and is_instance_valid(fp_rig):
				fp_rig.visible = false
			camera_3d.current = false
			var menu_open: bool = mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open()
			if not menu_open:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _is_mobile_profile() else Input.MOUSE_MODE_CAPTURED)
			if voice_hud: voice_hud.visible = false
			set_action_progress(false, 0.0)
			if crosshair_dot: crosshair_dot.visible = false
			if crosshair_layer: crosshair_layer.visible = false
			if flashlight_hud: flashlight_hud.visible = false
			if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
				mobile_controls._check_platform_visibility()
	else:
		if wake_state == WakeState.LAYING:
			start_wake_up()
		elif fp_rig and is_instance_valid(fp_rig):
			fp_rig.visible = is_multiplayer_authority()
		if is_multiplayer_authority():
			camera_3d.current = true
			var menu_open: bool = mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open()
			if not menu_open:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _is_mobile_profile() else Input.MOUSE_MODE_CAPTURED)
			if voice_hud: voice_hud.visible = true
			if crosshair_layer: crosshair_layer.visible = true
			if flashlight_hud: flashlight_hud.visible = has_flashlight and flashlight_enabled_by_host and _is_draining_flashlight_mode(flashlight_mode)
			if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
				mobile_controls._check_platform_visibility()


func start_wake_up() -> void:
	wake_state = WakeState.WAKING
	wake_progress = 0.0
	if is_multiplayer_authority():
		if nek:
			nek.rotation.y = 0.0
		if eyes:
			eyes.position = Vector3.ZERO
		if camera_3d and is_instance_valid(camera_3d):
			camera_3d.current = true
		_ensure_wake_overlay()
		_update_wake_first_person()
		_update_wake_fp_arms(0.0)


func _ensure_wake_overlay() -> void:
	if _wake_overlay_layer and is_instance_valid(_wake_overlay_layer):
		return
	_wake_overlay_layer = CanvasLayer.new()
	_wake_overlay_layer.name = "WakeOverlayLayer"
	_wake_overlay_layer.layer = 38
	add_child(_wake_overlay_layer)
	_wake_overlay_rect = ColorRect.new()
	_wake_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wake_overlay_rect.color = Color(0.0, 0.0, 0.0, 0.95)
	_wake_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wake_overlay_layer.add_child(_wake_overlay_rect)


func _clear_wake_overlay() -> void:
	if _wake_overlay_layer and is_instance_valid(_wake_overlay_layer):
		_wake_overlay_layer.queue_free()
	_wake_overlay_layer = null
	_wake_overlay_rect = null


static func _wake_smootherstep(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


func _update_wake_fp_arms(p: float) -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return
	if has_flashlight:
		if p < 0.58:
			fp_rig.visible = false
			return
		fp_rig.visible = true
		var raise_s := _wake_smootherstep((p - 0.58) / 0.42)
		fp_rig.position = Vector3(lerpf(0.04, 0.0, raise_s), lerpf(-0.34, 0.0, raise_s), lerpf(0.06, 0.0, raise_s))
		fp_rig.rotation_degrees = Vector3(lerpf(-24.0, 0.0, raise_s), 0.0, lerpf(-5.0, 0.0, raise_s))
		return
	fp_rig.visible = (p >= 0.14 and p < 0.94)
	fp_rig.position = Vector3.ZERO
	fp_rig.rotation_degrees = Vector3.ZERO
	if not fp_rig.visible:
		return
	# Arms push up from the cold floor, brace onto knee in crouch, then lower cleanly out of view before AWAKE
	var arm_y: float
	var arm_z: float
	var pitch_l: float
	var pitch_r: float
	if p < 0.48:
		var s := _wake_smootherstep((p - 0.14) / 0.34)
		arm_y = lerpf(-0.60, -0.24, s)
		arm_z = lerpf(-0.18, -0.44, s)
		pitch_l = lerpf(-30.0, 8.0, s)
		pitch_r = lerpf(-26.0, 10.0, s)
	elif p < 0.76:
		var s := _wake_smootherstep((p - 0.48) / 0.28)
		arm_y = lerpf(-0.24, -0.34, s)
		arm_z = lerpf(-0.44, -0.32, s)
		pitch_l = lerpf(8.0, 14.0, s)
		pitch_r = lerpf(10.0, 16.0, s)
	else:
		var s := _wake_smootherstep((p - 0.76) / 0.18)
		arm_y = lerpf(-0.34, -0.62, s)
		arm_z = lerpf(-0.32, -0.18, s)
		pitch_l = lerpf(14.0, 22.0, s)
		pitch_r = lerpf(16.0, 22.0, s)
	if fp_left_arm and is_instance_valid(fp_left_arm):
		fp_left_arm.visible = true
		fp_left_arm.position = Vector3(-0.22, arm_y, arm_z)
		fp_left_arm.rotation_degrees = Vector3(pitch_l, 12.0, -8.0)
	if fp_right_arm and is_instance_valid(fp_right_arm):
		fp_right_arm.visible = true
		fp_right_arm.position = Vector3(0.22, arm_y - 0.015, arm_z)
		fp_right_arm.rotation_degrees = Vector3(pitch_r, -12.0, 8.0)


func _update_wake_first_person() -> void:
	if not is_multiplayer_authority():
		return
	var p := 0.0 if wake_state == WakeState.LAYING else clampf(wake_progress, 0.0, 1.0)
	var floor_head_y := -(nek.position.y - 0.24) if nek else -1.40

	# Groggy eyelid blink & fade-in
	if _wake_overlay_rect and is_instance_valid(_wake_overlay_rect):
		var alpha := 0.0
		if p < 0.13:
			alpha = lerpf(0.95, 0.28, _wake_smootherstep(p / 0.13))
		elif p < 0.22:
			var b := (p - 0.13) / 0.09
			alpha = lerpf(0.28, 0.76, sin(b * PI))
		elif p < 0.42:
			alpha = lerpf(0.28, 0.0, _wake_smootherstep((p - 0.22) / 0.20))
		_wake_overlay_rect.color.a = alpha

	# Continuous 5-keyframe C2-smooth wake-up curve (zero velocity/position jumps across phases)
	const TIMES: Array[float] = [0.00, 0.24, 0.52, 0.76, 1.00]
	var kx: Array[float] = [0.0, -0.045, 0.025, -0.012, 0.0]
	var ky: Array[float] = [floor_head_y, floor_head_y + 0.18, -0.78, -0.42, 0.0]
	var kpitch: Array[float] = [22.0, 5.0, -24.0, -12.0, 0.0]
	var kyaw: Array[float] = [-12.0, 5.0, -3.0, 1.2, 0.0]
	var kroll: Array[float] = [16.0, 8.0, -4.0, 1.8, 0.0]

	var seg := 0
	for i in range(TIMES.size() - 1):
		if p >= TIMES[i]:
			seg = i
	var t0: float = TIMES[seg]
	var t1: float = TIMES[seg + 1]
	var s := _wake_smootherstep((p - t0) / maxf(t1 - t0, 0.0001))

	var hx := lerpf(kx[seg], kx[seg + 1], s)
	var hy := lerpf(ky[seg], ky[seg + 1], s)
	var hpitch := deg_to_rad(lerpf(kpitch[seg], kpitch[seg + 1], s))
	var hyaw := deg_to_rad(lerpf(kyaw[seg], kyaw[seg + 1], s))
	var hroll := deg_to_rad(lerpf(kroll[seg], kroll[seg + 1], s))

	if head:
		head.position.x = hx
		head.position.y = hy
		head.rotation.x = hpitch
		head.rotation.y = hyaw
	if eyes:
		eyes.rotation.z = hroll


func _update_light_visibility() -> void:
	if not is_inside_tree():
		return
	var active: bool = is_flashlight_slot_active() and flashlight_is_on
	var is_lantern: bool = (flashlight_mode == "lantern")
	var is_fp_view: bool = is_multiplayer_authority() or _spectated_fp

	# Spotlight is used by flashlights/torches, disabled for lanterns
	if flashlight:
		flashlight.visible = active and not is_lantern

	# OmniLight3D provides true 360-degree illumination for lanterns
	if lantern_light:
		lantern_light.visible = active and is_lantern

	# Physical item body meshes (handled cleanly by ItemModels and FP rig)
	if torch_body:
		torch_body.visible = false

	if lantern_body:
		lantern_body.visible = false

	# Flare / Glare & Volumetric Cone:
	# - Lanterns NEVER have lens flare glare or focused conical beams
	# - Directional torches hide flare/beam in first-person (including when spectated), visible to 3rd-person observers
	if lens_glow:
		lens_glow.visible = active and (not is_lantern) and (not is_fp_view)

	if beam_mesh:
		beam_mesh.visible = active and (not is_lantern) and (not is_fp_view)

	# Physical lens/mantle appearance (only update when Flashlight slot is held)
	var is_lit := active and (flashlight_energy > 0.05)
	if active_slot == HotbarSlot.FLASHLIGHT:
		if fp_item_model and is_instance_valid(fp_item_model):
			ITEM_MODELS_SCRIPT.set_item_light_state(fp_item_model, is_lit, flashlight_mode)
		if retro_skeleton and is_instance_valid(retro_skeleton) and retro_skeleton.held_item_model:
			ITEM_MODELS_SCRIPT.set_item_light_state(retro_skeleton.held_item_model, is_lit, flashlight_mode)

	if mobile_controls and mobile_controls.has_method("update_flashlight_ui"):
		mobile_controls.update_flashlight_ui(active)


func _apply_role_profile() -> void:
	if not flashlight:
		return
	match flashlight_mode:
		"uv":
			flashlight.light_color = Color(0.68, 0.28, 0.98)
			flashlight.spot_range = 10.0
			flashlight.spot_angle = 32.0
		"lantern":
			if lantern_light:
				lantern_light.light_color = Color(1.0, 0.82, 0.52)
				lantern_light.omni_range = 9.0
				lantern_light.omni_attenuation = 1.25
		"battery":
			flashlight.light_color = Color(0.95, 0.98, 1.0)
			flashlight.spot_range = 18.0
			flashlight.spot_angle = 38.0
		"crank":
			flashlight.light_color = Color(1.0, 0.95, 0.82)
			flashlight.spot_range = 12.0
			flashlight.spot_angle = 42.0
		_:
			flashlight.light_color = Color(1.0, 0.96, 0.88)
			flashlight.spot_range = 14.0
			flashlight.spot_angle = 45.0

	if beam_mesh and beam_mesh.material_override:
		var mat := beam_mesh.material_override as ShaderMaterial
		if mat:
			if flashlight_mode == "uv":
				mat.set_shader_parameter("beam_color", Color(0.68, 0.28, 0.98, 0.08))
			else:
				mat.set_shader_parameter("beam_color", Color(1.0, 0.96, 0.88, 0.05))

	if lens_glow and lens_glow.material_override:
		var mat := lens_glow.material_override as StandardMaterial3D
		if mat:
			if flashlight_mode == "uv":
				mat.albedo_color = Color(0.7, 0.3, 1.0, 0.85)
			else:
				mat.albedo_color = Color(1.0, 0.95, 0.85, 0.75)


func _apply_flashlight_energy(energy: float) -> void:
	var eff_energy := energy * _haunt_light_mult
	if flashlight:
		flashlight.light_energy = eff_energy
	if lantern_light:
		lantern_light.light_energy = eff_energy
	if beam_mesh and beam_mesh.material_override:
		var mat := beam_mesh.material_override as ShaderMaterial
		if mat:
			mat.set_shader_parameter("beam_energy", eff_energy / 2.0)
	if lens_glow and lens_glow.material_override:
		var mat := lens_glow.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color.a = clamp(0.75 * (eff_energy / 2.0), 0.0, 1.0)

	var is_lit := flashlight_is_on and flashlight_enabled_by_host and (eff_energy > 0.05)
	if fp_item_model and is_instance_valid(fp_item_model):
		ITEM_MODELS_SCRIPT.set_item_light_state(fp_item_model, is_lit, flashlight_mode)
	if retro_skeleton and is_instance_valid(retro_skeleton) and retro_skeleton.held_item_model:
		ITEM_MODELS_SCRIPT.set_item_light_state(retro_skeleton.held_item_model, is_lit, flashlight_mode)


func _update_pontianak_light_haunt(delta: float) -> void:
	var nearest_dist := INF
	var chased_me := false
	var my_pid := name.to_int()
	if my_pid <= 0:
		my_pid = get_multiplayer_authority()

	for node in get_tree().get_nodes_in_group("pontianak"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node.get("is_active") == false:
			continue
		var d := global_position.distance_to(node.global_position)
		if d < nearest_dist:
			nearest_dist = d
		if bool(node.get("is_chasing")) and int(node.get("chase_target_peer_id")) == my_pid:
			chased_me = true

	is_chased_by_pontianak = chased_me
	const HAUNT_RADIUS: float = 16.0

	if chased_me:
		var proximity := clampf(1.0 - (nearest_dist / 22.0), 0.25, 1.0)
		var tempo := lerpf(9.0, 15.0, proximity)
		_haunt_flicker_phase += delta * tempo * TAU
		var wave := 0.5 + 0.5 * sin(_haunt_flicker_phase)
		var stutter := 0.12 if fmod(_haunt_flicker_phase * 0.37, 1.0) > 0.72 else 1.0
		_haunt_light_mult = clampf(lerpf(0.18, 0.88, wave) * stutter, 0.08, 1.0)
	elif nearest_dist <= HAUNT_RADIUS:
		var proximity := clampf(1.0 - (nearest_dist / HAUNT_RADIUS), 0.0, 1.0)
		var tempo := lerpf(1.8, 3.6, proximity)
		_haunt_flicker_phase += delta * tempo * TAU
		var pulse := 0.5 + 0.5 * sin(_haunt_flicker_phase)
		var min_dim := lerpf(0.82, 0.35, proximity)
		var max_dim := lerpf(0.96, 0.78, proximity)
		var dip := 0.45 if (proximity > 0.45 and fmod(_haunt_flicker_phase * 0.23, 1.0) > 0.86) else 1.0
		_haunt_light_mult = clampf(lerpf(min_dim, max_dim, pulse) * dip, 0.20, 1.0)
	else:
		_haunt_light_mult = lerpf(_haunt_light_mult, 1.0, minf(1.0, delta * 5.0))


func _input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	# Toggle in-game options menu / mouse cursor capture (Escape key / Android Back)
	if event.is_action_pressed("ui_cancel"):
		if mobile_controls and mobile_controls.has_method("toggle_options_modal"):
			mobile_controls.toggle_options_modal()
			get_viewport().set_input_as_handled()
			return
		else:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	# Block gameplay controls while in-game options menu is open or during intro cutscene
	if mobile_controls and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open():
		return
	if is_in_cutscene:
		return
	if is_tooltip_open:
		if Time.get_ticks_msec() - _tooltip_opened_msec < TOOLTIP_DISMISS_GRACE_MSEC:
			if (event is InputEventMouseButton and event.pressed) \
				or (event is InputEventScreenTouch and event.pressed) \
				or (event is InputEventKey and event.pressed and not event.echo) \
				or (event is InputEventJoypadButton and event.pressed):
				get_viewport().set_input_as_handled()
			return
		var should_close := false
		if _is_mobile_profile():
			should_close = (event is InputEventScreenTouch and event.pressed) \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
		else:
			var is_mouse_click: bool = event is InputEventMouseButton and event.pressed and event.button_index not in [
				MOUSE_BUTTON_WHEEL_UP,
				MOUSE_BUTTON_WHEEL_DOWN,
				MOUSE_BUTTON_WHEEL_LEFT,
				MOUSE_BUTTON_WHEEL_RIGHT,
			]
			var is_any_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode not in [
				KEY_UNKNOWN,
				KEY_ESCAPE,
				KEY_ALT,
				KEY_META,
				KEY_CAPSLOCK,
				KEY_NUMLOCK,
				KEY_SCROLLLOCK,
				KEY_PRINT,
				KEY_SYSREQ,
				KEY_PAUSE,
			]
			var is_joy_btn: bool = event is InputEventJoypadButton and event.pressed
			should_close = is_mouse_click or is_any_key or is_joy_btn
		if should_close:
			close_flashlight_tooltip()
			get_viewport().set_input_as_handled()
		return
	if wake_state != WakeState.AWAKE or is_lockpicking:
		return

	# Interact (E)
	if event.is_action_pressed("interact") and not event.is_echo():
		if life_state == LifeState.ALIVE:
			_perform_interact()
			get_viewport().set_input_as_handled()
			return

	if life_state == LifeState.DEAD:
		var is_touch_ui := _is_mobile_profile()
		if not is_touch_ui and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_cycle_spectate_target()
			get_viewport().set_input_as_handled()
			return
		if is_touch_ui and event is InputEventScreenTouch and event.pressed:
			if not (mobile_controls and mobile_controls.has_method("_is_touch_on_interactive_ui") and mobile_controls._is_touch_on_interactive_ui(event.position)):
				_cycle_spectate_target()
				get_viewport().set_input_as_handled()
				return

	if life_state != LifeState.ALIVE:
		if life_state == LifeState.DOWNED and _mindscape and is_instance_valid(_mindscape) and event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			_mindscape.handle_look(event.relative)
		return

	# Mouse look logic (only active when cursor is captured)
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if _pocong_locked and event.relative.length_squared() > 2.0:
			_pocong_resist_timer = 0.18
		var drag_mult := POCONG_DRAG_DAMPING if _pocong_locked else 1.0
		if (free_looking or is_seated_in_car() or is_fully_under_bed()) and not _pocong_locked:
			nek.rotate_y(deg_to_rad(-event.relative.x * mouse_sens * drag_mult))
			var yaw_limit := _hide_peek_limit_rad if is_fully_under_bed() else (deg_to_rad(85.0) if is_seated_in_car() else deg_to_rad(120.0))
			nek.rotation.y = clamp(nek.rotation.y, -yaw_limit, yaw_limit)
		elif not is_under_bed_hiding():
			rotate_y(deg_to_rad(-event.relative.x * mouse_sens * drag_mult))
		
		if not is_under_bed_hiding() or is_fully_under_bed():
			head.rotate_x(deg_to_rad(-event.relative.y * mouse_sens * drag_mult))
			if is_fully_under_bed():
				head.rotation.x = clampf(head.rotation.x, _hide_pitch_min_rad, _hide_pitch_max_rad)
			else:
				head.rotation.x = clamp(head.rotation.x, -deg_to_rad(89.0), deg_to_rad(89.0))

	# Single Inventory Item Slot (TAB / Q: Switch Flashlight <-> Inventory on PC, 1: Equip Item, G: Drop Item)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.keycode == KEY_Q:
			if not _is_mobile_profile():
				if active_slot == HotbarSlot.FLASHLIGHT:
					select_slot(HotbarSlot.ITEM)
				elif has_flashlight and flashlight_enabled_by_host and flashlight_mode != "disabled":
					select_slot(HotbarSlot.FLASHLIGHT)
				get_viewport().set_input_as_handled()
				return
		elif event.keycode == KEY_1:
			if has_carried_item():
				select_slot(HotbarSlot.ITEM)
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_G:
			drop_carried_item(false)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _use_carried_self_item():
				get_viewport().set_input_as_handled()
				return
			elif not _is_mobile_profile() and active_slot == HotbarSlot.FLASHLIGHT and flashlight_enabled_by_host and has_flashlight:
				_toggle_flashlight(false)
				get_viewport().set_input_as_handled()
				return

	# Flashlight / Lantern Toggle (F)
	if event.is_action_pressed("flashlight") and flashlight_enabled_by_host:
		_toggle_flashlight(false)

	# Offline / Solo quick role switch testing (F5: Battery, F6: Crank, F7: Lantern, F8: UV)
	var net := get_node_or_null("/root/NetworkManager")
	var is_offline: bool = (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
		or (net == null) \
		or (net.get("peer") == null and net.get("webrtc_mp") == null)
	if is_offline and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5:
			setup_role("battery")
		elif event.keycode == KEY_F6:
			setup_role("crank")
		elif event.keycode == KEY_F7:
			setup_role("lantern")
		elif event.keycode == KEY_F8:
			setup_role("uv")

	# Hand-Crank / Shake Flashlight (Feedback for non-crank / stowed states)
	if event.is_action_pressed("crank_flashlight") and flashlight_enabled_by_host:
		if not is_flashlight_slot_active() and has_flashlight and flashlight_mode == "crank":
			show_hotbar_feedback("Equip Light to crank" if _is_mobile_profile() else "Press [TAB] or [Q] for Light to crank")
		elif flashlight_mode in ["normal", "uv", "lantern"]:
			print("Flashlight: %s has infinite power (no cranking needed)." % flashlight_mode.capitalize())
		elif flashlight_mode == "battery":
			print("Flashlight: Standard battery flashlight cannot be hand-cranked.")


func _on_mobile_flashlight_pressed() -> void:
	_toggle_flashlight(true)


func _toggle_flashlight(allow_auto_equip: bool = false) -> void:
	if not has_flashlight or not flashlight_enabled_by_host or _hide_state == HideState.ENTERING or _hide_state == HideState.EXITING:
		return
	if active_slot != HotbarSlot.FLASHLIGHT:
		if allow_auto_equip:
			flashlight_is_on = true
			_prev_flashlight_on = true
			select_slot(HotbarSlot.FLASHLIGHT)
			noise_impulse = clampf(noise_impulse + 0.38, 0.0, 1.0)
			noise_level = clampf(noise_level + 0.38, 0.0, 1.0)
		return
	flashlight_is_on = not flashlight_is_on
	_prev_flashlight_on = flashlight_is_on
	_update_light_visibility()
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	_play_click_sfx()
	# Mechanical switch click feeds transient impulse into the loud meter (audible even while walking)
	noise_impulse = clampf(noise_impulse + 0.38, 0.0, 1.0)
	noise_level = clampf(noise_level + 0.38, 0.0, 1.0)
	print("Flashlight: toggled %s (Noise impulse added: +0.38, total: %.2f)" % ["ON" if flashlight_is_on else "OFF", noise_level])


func is_interact_held() -> bool:
	if not is_multiplayer_authority():
		return false
	if is_in_cutscene or wake_state != WakeState.AWAKE or life_state != LifeState.ALIVE or is_lockpicking or is_seated_in_car() or is_under_bed_hiding():
		return false
	return Input.is_action_pressed("interact") or touch_interact_held


func set_pouring_animation(active: bool) -> void:
	is_pouring_petrol = active


func _trigger_interact() -> void:
	if wake_state != WakeState.AWAKE or is_in_cutscene or is_lockpicking:
		return
	_perform_interact()


func _perform_interact() -> void:
	if life_state != LifeState.ALIVE:
		return
	if is_seated_in_car():
		if not bool(seated_car.get("is_departing")) and seated_car.has_method("request_exit_seat"):
			seated_car.request_exit_seat(self)
		return
	if is_under_bed_hiding():
		if is_fully_under_bed() and hiding_spot.has_method("request_exit"):
			hiding_spot.request_exit(self)
		return
	if _inside_wardrobe_spot != null and is_instance_valid(_inside_wardrobe_spot) and _inside_wardrobe_spot.has_method("toggle_wardrobe_doors"):
		_inside_wardrobe_spot.toggle_wardrobe_doors(self)
		return
	var downed_mate := _find_nearby_downed_teammate()
	if downed_mate:
		if carried_item_id != "sanity_pills":
			show_hotbar_feedback("Need Sanity Pills")
			_play_click_sfx()
			return
		consume_carried_item()
		var mate_pid := downed_mate.name.to_int()
		if mate_pid <= 0:
			mate_pid = downed_mate.get_multiplayer_authority()
		if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and mate_pid > 0:
			downed_mate.request_revive.rpc_id(mate_pid)
		else:
			downed_mate.request_revive()
		return
	if interact_ray_cast and interact_ray_cast.is_colliding():
		var col = interact_ray_cast.get_collider()
		if col and col.has_method("interact"):
			col.interact(self)


func _trigger_drop() -> void:
	if wake_state != WakeState.AWAKE or is_in_cutscene or is_lockpicking or life_state != LifeState.ALIVE:
		return
	drop_carried_item(false)


func is_carried_item_self_usable() -> bool:
	return active_slot == HotbarSlot.ITEM and not carried_item_id.is_empty() and carried_item_id in SELF_USABLE_ITEMS


func _use_carried_self_item() -> bool:
	if not is_carried_item_self_usable():
		return false
	if carried_item_id == "sanity_pills":
		if sanity < MAX_SANITY - 0.5:
			sanity = MAX_SANITY
			_update_sanity_overlay(0.0)
			consume_carried_item()
			show_hotbar_feedback("Sanity Restored")
			_play_click_sfx()
		else:
			show_hotbar_feedback("Sanity is already full")
		return true
	return false


func _trigger_use_item() -> void:
	if wake_state != WakeState.AWAKE or is_in_cutscene or is_lockpicking or life_state != LifeState.ALIVE:
		return
	_use_carried_self_item()


func set_interact_available(available: bool, prompt_text: String = "USE") -> void:
	external_interact_available = available
	external_interact_text = prompt_text
	if mobile_controls and mobile_controls.has_method("set_interact_visible"):
		mobile_controls.set_interact_visible(available, prompt_text)


func set_action_progress(active: bool, progress: float = 0.0) -> void:
	if not is_multiplayer_authority():
		return
	_action_progress_active = active
	if _action_progress_ring and is_instance_valid(_action_progress_ring):
		_action_progress_ring.visible = active
		if active:
			_action_progress_ring.progress = clampf(progress, 0.0, 1.0)


func set_drop_available(available: bool) -> void:
	external_drop_available = available
	if mobile_controls and mobile_controls.has_method("set_drop_visible"):
		mobile_controls.set_drop_visible(available)


func apply_touch_look(relative: Vector2) -> void:
	if not is_multiplayer_authority() or is_in_cutscene or wake_state != WakeState.AWAKE or is_lockpicking or is_tooltip_open:
		return
	if life_state == LifeState.DOWNED:
		if _mindscape and is_instance_valid(_mindscape):
			_mindscape.handle_look(relative, 1.2)
		return
	if life_state != LifeState.ALIVE:
		return
	if _pocong_locked and relative.length_squared() > 1.5:
		_pocong_resist_timer = 0.28
	var drag_mult := POCONG_DRAG_DAMPING_MOBILE if _pocong_locked else 1.0
	if (is_seated_in_car() or is_fully_under_bed()) and not _pocong_locked:
		nek.rotate_y(deg_to_rad(-relative.x * mouse_sens * drag_mult))
		var touch_yaw_limit := _hide_peek_limit_rad if is_fully_under_bed() else deg_to_rad(85.0)
		nek.rotation.y = clampf(nek.rotation.y, -touch_yaw_limit, touch_yaw_limit)
	elif not is_under_bed_hiding():
		rotate_y(deg_to_rad(-relative.x * mouse_sens * drag_mult))
	if not is_under_bed_hiding() or is_fully_under_bed():
		head.rotate_x(deg_to_rad(-relative.y * mouse_sens * drag_mult))
		if is_fully_under_bed():
			head.rotation.x = clampf(head.rotation.x, _hide_pitch_min_rad, _hide_pitch_max_rad)
		else:
			head.rotation.x = clampf(head.rotation.x, -deg_to_rad(89.0), deg_to_rad(89.0))


func toggle_mic_mute() -> void:
	is_mic_muted = not is_mic_muted
	if voice_transmitter:
		voice_transmitter.is_muted = is_mic_muted
	if mobile_controls:
		mobile_controls.update_mic_ui(is_mic_muted)
	_update_voice_hud_status(false, 0.0)


func set_mic_settings(p_threshold_db: float, p_sensitivity: float, p_auto_sensitivity: bool = true) -> void:
	mic_threshold = p_threshold_db
	mic_sensitivity = clampf(p_sensitivity, 0.25, 4.0)
	mic_auto_sensitivity = p_auto_sensitivity
	if voice_transmitter:
		voice_transmitter.configure_mic_settings(mic_threshold, mic_sensitivity, mic_auto_sensitivity)


func _execute_crank_tick() -> void:
	if flashlight_battery < 100.0:
		flashlight_battery = min(100.0, flashlight_battery + CRANK_CHARGE_PER_TICK)
	# Cranking makes loud mechanical ratchet noise that alerts enemies!
	noise_impulse = maxf(noise_impulse, 0.90)
	noise_level = clampf(noise_level + 0.90, 0.0, 1.0)
	_play_crank_sfx()
	if flashlight_is_on:
		flashlight_energy = min(2.4, flashlight_energy + 0.15)  # momentary bright pulse on crank turn
		_apply_flashlight_energy(flashlight_energy)
	_update_flashlight_hud(0.0)
	print("Flashlight: Crank tick! Battery at %.0f%% (Noise emitted: %.1f)" % [flashlight_battery, noise_level])


func _is_draining_flashlight_mode(mode: String) -> bool:
	return mode == "battery" or mode == "crank"


func apply_hud_size_preset(preset: String) -> void:
	if preset not in ["Small", "Normal", "Large"]:
		preset = "Normal"
	_hud_size_preset = preset
	if is_inside_tree():
		_update_flashlight_hud(0.0)
		_update_inventory_hud()


func _ensure_flashlight_hud() -> void:
	if not is_multiplayer_authority() or not flashlight_hud or not is_instance_valid(flashlight_hud):
		return
	if _flash_hud_root and is_instance_valid(_flash_hud_root):
		return

	var net := get_node_or_null("/root/NetworkManager")
	if net and net.get("local_settings") != null:
		var saved_preset := str(net.local_settings.get("touch_size", "Normal"))
		if saved_preset in ["Small", "Normal", "Large"]:
			_hud_size_preset = saved_preset

	_flash_hud_root = Control.new()
	_flash_hud_root.name = "FlashlightBatteryRoot"
	_flash_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_hud_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	flashlight_hud.add_child(_flash_hud_root)

	_flash_battery_icon = SKETCHY_BATTERY_ICON_SCRIPT.new()
	_flash_battery_icon.name = "SketchyBatteryIcon"
	_flash_battery_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_hud_root.add_child(_flash_battery_icon)


func _update_flashlight_hud(_delta: float) -> void:
	if not is_multiplayer_authority() or not flashlight_hud:
		return

	var src: Node = self
	if life_state == LifeState.DEAD:
		if _spectate_target and is_instance_valid(_spectate_target) and int(_spectate_target.get("life_state")) == LifeState.ALIVE:
			src = _spectate_target
		else:
			flashlight_hud.visible = false
			return
	elif is_in_cutscene or wake_state != WakeState.AWAKE or is_lockpicking:
		flashlight_hud.visible = false
		return

	var hud_has_light: bool = bool(src.get("has_flashlight"))
	var hud_enabled: bool = (src.get("flashlight_enabled_by_host") != false)
	var hud_mode: String = str(src.get("flashlight_mode"))
	if not hud_has_light or not hud_enabled or not _is_draining_flashlight_mode(hud_mode):
		flashlight_hud.visible = false
		return

	_ensure_flashlight_hud()
	if not _flash_hud_root or not is_instance_valid(_flash_hud_root):
		flashlight_hud.visible = false
		return

	flashlight_hud.visible = true

	var is_spectating: bool = (src != self)
	var is_touch: bool = _is_mobile_profile()
	if is_touch and not is_spectating:
		var w: float = 114.0
		var h: float = 54.0
		var margin_r: float = 22.0
		var margin_t: float = 26.0
		match _hud_size_preset:
			"Small":
				w = 88.0
				h = 42.0
				margin_r = 18.0
				margin_t = 24.0
			"Large":
				w = 140.0
				h = 66.0
				margin_r = 24.0
				margin_t = 28.0
		_flash_hud_root.anchor_left = 1.0
		_flash_hud_root.anchor_right = 1.0
		_flash_hud_root.anchor_top = 0.0
		_flash_hud_root.anchor_bottom = 0.0
		_flash_hud_root.offset_left = -(margin_r + w)
		_flash_hud_root.offset_right = -margin_r
		_flash_hud_root.offset_top = margin_t
		_flash_hud_root.offset_bottom = margin_t + h
	else:
		var w: float = 96.0
		var h: float = 44.0
		var margin_r: float = 20.0
		var margin_b: float = 20.0
		_flash_hud_root.anchor_left = 1.0
		_flash_hud_root.anchor_right = 1.0
		_flash_hud_root.anchor_top = 1.0
		_flash_hud_root.anchor_bottom = 1.0
		_flash_hud_root.offset_left = -(margin_r + w)
		_flash_hud_root.offset_right = -margin_r
		_flash_hud_root.offset_top = -(margin_b + h)
		_flash_hud_root.offset_bottom = -margin_b

	var hud_is_on: bool = bool(src.get("flashlight_is_on"))
	var hud_slot_light: bool = (int(src.get("active_slot")) == HotbarSlot.FLASHLIGHT)
	var hud_batt: float = clampf(float(src.get("flashlight_battery")), 0.0, 100.0)
	var hud_cranking: bool = bool(src.get("is_cranking"))
	if _flash_battery_icon and is_instance_valid(_flash_battery_icon) and _flash_battery_icon.has_method("set_battery_state"):
		_flash_battery_icon.set_battery_state(hud_batt, hud_is_on and hud_slot_light, hud_cranking)


func _physics_process(delta: float) -> void:
	if is_in_cutscene or wake_state == WakeState.LAYING:
		return

	if life_state != LifeState.ALIVE:
		_process_non_alive_state(delta)
		_publish_sync_transforms()
		return

	if _revive_grace_timer > 0.0:
		_revive_grace_timer = maxf(0.0, _revive_grace_timer - delta)

	if wake_state == WakeState.WAKING:
		_update_noise_hud(delta)
		if is_multiplayer_authority():
			velocity = Vector3.ZERO
			move_and_slide()
			_publish_sync_transforms()
		return

	# Pontianak proximity / chase light flicker & Slendrina Pocong gaze lock
	_update_pontianak_light_haunt(delta)
	_update_pocong_gaze_lock(delta)

	if is_seated_in_car():
		if seated_car.has_method("get_seat_world_transform"):
			var seat_xf: Transform3D = seated_car.get_seat_world_transform(seated_car_slot)
			global_position = seat_xf.origin
			rotation.y = seat_xf.basis.get_euler().y
		rotation.x = 0.0
		rotation.z = 0.0
		velocity = Vector3.ZERO
		noise_level = clampf(noise_impulse, 0.0, 1.0)
		if noise_impulse > 0.0:
			noise_impulse = move_toward(noise_impulse, 0.0, delta * 1.6)
		_process_voice_chat(delta)
		_maybe_sync_vitals(delta)
		_update_noise_hud(delta)
		_publish_sync_transforms()
		if is_multiplayer_authority():
			var departing: bool = bool(seated_car.get("is_departing"))
			var can_exit := not departing
			var exit_prompt := "Exit Car" if can_exit else ""
			if _is_mobile_profile() and mobile_controls:
				mobile_controls.set_drop_visible(false)
				mobile_controls.set_interact_visible(can_exit, "Exit Car")
			set_action_progress(false, 0.0)
			if crosshair_dot:
				crosshair_dot.visible = crosshair_enabled and not is_in_cutscene
			if crosshair_ring:
				crosshair_ring.visible = can_exit and crosshair_enabled
			if interact_prompt_label:
				if can_exit:
					interact_prompt_label.add_theme_font_size_override("font_size", 25 if _is_mobile_profile() else 14)
					interact_prompt_label.add_theme_constant_override("outline_size", 5 if _is_mobile_profile() else 4)
					interact_prompt_label.text = exit_prompt if _is_mobile_profile() else ("[E] " + exit_prompt)
					interact_prompt_label.visible = true
				else:
					interact_prompt_label.visible = false
		return

	if is_under_bed_hiding():
		_process_hiding_state(delta)
		return

	_process_flashlight_power(delta)
	_update_manual_wardrobe_state(delta)
	
	var is_paused: bool = is_lockpicking or is_tooltip_open or (mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open())

	# Hand-crank flashlight 3-stage progression logic (only when Flashlight slot is active)
	var wants_to_crank: bool = false
	if is_multiplayer_authority() and not is_paused and is_flashlight_slot_active():
		wants_to_crank = (Input.is_action_pressed("crank_flashlight") or touch_crank_held) \
			and flashlight_enabled_by_host \
			and flashlight_mode == "crank"

		if wants_to_crank:
			crank_hold_timer += delta
			if crank_hold_timer < CRANK_PHASE_1_DURATION:
				# Phase 1: Movement slows down immediately, hands preparing
				is_cranking = false
				crank_reach_blend = 0.0
			elif crank_hold_timer < CRANK_START_DELAY:
				# Phase 2: Second hand slowly reaches for the flashlight crank
				is_cranking = false
				var reach_ratio := (crank_hold_timer - CRANK_PHASE_1_DURATION) / CRANK_PHASE_2_DURATION
				crank_reach_blend = clampf(reach_ratio, 0.0, 1.0)
			else:
				# Phase 3: Actual cranking & charging begins
				is_cranking = true
				crank_reach_blend = 1.0
				crank_tick_timer += delta
				if crank_tick_timer >= CRANK_TICK_INTERVAL:
					crank_tick_timer = 0.0
					_execute_crank_tick()
		else:
			crank_hold_timer = 0.0
			crank_tick_timer = 0.0
			is_cranking = false
			crank_reach_blend = move_toward(crank_reach_blend, 0.0, delta * 4.0)

	_process_voice_chat(delta)
	_maybe_sync_vitals(delta)
	_update_flashlight_hud(delta)
	_update_noise_hud(delta)

	# Only the controlling peer computes input and character physics
	if not is_multiplayer_authority():
		return

	var input_dir: Vector2 = Vector2.ZERO
	if not is_paused:
		input_dir = Input.get_vector("left", "right", "forward", "backward")
		if touch_move_vector != Vector2.ZERO:
			input_dir = touch_move_vector

	# Movement slowdown calculation across all 3 cranking phases
	var is_crank_active := wants_to_crank or is_cranking or (crank_reach_blend > 0.05)
	var current_crank_slowdown := 1.0
	if is_crank_active:
		var decel_progress := clampf(crank_hold_timer / CRANK_PHASE_1_DURATION, 0.0, 1.0)
		current_crank_slowdown = lerpf(1.0, CRANK_SLOWDOWN_FACTOR, decel_progress)

	# --- Crouch & Movement Logic ---
	var is_crouching_input := is_lockpicking or ((Input.is_action_pressed("crouch") or touch_crouch_active) and not is_paused)
	if is_lockpicking and _has_lockpick_target:
		var to_lock := _lockpick_target_pos - global_position
		var horiz := Vector2(to_lock.x, to_lock.z)
		if horiz.length_squared() > 0.002:
			var target_yaw := atan2(-to_lock.x, -to_lock.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 12.0))
			if nek:
				nek.rotation.y = lerp_angle(nek.rotation.y, 0.0, minf(1.0, delta * 12.0))
		if head:
			var eye_world_y: float = global_position.y + 1.50 + crouching_depth
			var dy: float = _lockpick_target_pos.y - eye_world_y
			var dist_xz: float = maxf(0.18, horiz.length())
			var target_pitch := clampf(atan2(dy, dist_xz), deg_to_rad(-45.0), deg_to_rad(25.0))
			head.rotation.x = lerp_angle(head.rotation.x, target_pitch, minf(1.0, delta * 10.0))
	if is_crouching_input:
		if not _was_crouching:
			_play_crouch_sfx()
		crouching = true
		_was_crouching = true
		walking = false
		var target_crouch_speed := crouching_speed * current_crank_slowdown
		current_speed = lerp(current_speed, target_crouch_speed, delta * lerp_speed)
		head.position.y = lerp(head.position.y, crouching_depth, delta * lerp_speed)
		standing_collision_shape.disabled = true
		crouching_collision_shape.disabled = false
	elif !ray_cast_3d.is_colliding():
		crouching = false
		_was_crouching = false
		standing_collision_shape.disabled = false
		crouching_collision_shape.disabled = true
		head.position.y = lerp(head.position.y, 0.0, delta * lerp_speed)
		walking = (input_dir != Vector2.ZERO)
		var target_walk_speed := walking_speed * current_crank_slowdown
		current_speed = lerp(current_speed, target_walk_speed, delta * lerp_speed)

	# --- Free-Look Handling ---
	if Input.is_action_pressed("free_look"):
		free_looking = true
		eyes.rotation.z = -deg_to_rad(nek.rotation.y * free_look_tilt_amount)
	else:
		free_looking = false
		nek.rotation.y = lerp(nek.rotation.y, 0.0, delta * lerp_speed)
		eyes.rotation.z = lerp(eyes.rotation.z, 0.0, delta * lerp_speed)

	# --- Head Bobbing ---
	if is_on_floor() and input_dir != Vector2.ZERO:
		if crouching:
			head_bobbing_current_intensity = head_bobbing_crouching_intensity
			head_bobbing_index += head_bobbing_crouching_speed * delta
		else:
			head_bobbing_current_intensity = head_bobbing_walking_intensity
			head_bobbing_index += head_bobbing_walking_speed * delta
		
		head_bobbing_vector.y = sin(head_bobbing_index)
		head_bobbing_vector.x = sin(head_bobbing_index * 0.5) + 0.5
		eyes.position.y = lerp(eyes.position.y, head_bobbing_vector.y * (head_bobbing_current_intensity * 0.5), delta * lerp_speed)
		eyes.position.x = lerp(eyes.position.x, head_bobbing_vector.x * head_bobbing_current_intensity, delta * lerp_speed)
	else:
		eyes.position.y = lerp(eyes.position.y, 0.0, delta * lerp_speed)
		eyes.position.x = lerp(eyes.position.x, 0.0, delta * lerp_speed)

	# --- Footstep Audio & Locomotion Cadence ---
	if is_on_floor() and not crouching and velocity.length() > 0.15:
		step_distance += velocity.length() * delta
		if step_distance >= 1.40:
			step_distance -= 1.40
			_play_footstep_sfx()
	else:
		step_distance = 0.0

	# --- Noise Level Calculation ---
	# Crouching makes movement completely silent (stealth)
	var movement_noise: float = 0.0
	if not crouching and is_on_floor() and input_dir != Vector2.ZERO:
		movement_noise = clampf((velocity.length() / walking_speed) * 0.48, 0.0, 0.55)

	# Transient noise impulses (speech, clicks, cranking) decay smoothly toward 0.0
	if noise_impulse > 0.0:
		noise_impulse = move_toward(noise_impulse, 0.0, delta * 1.6)

	noise_level = clampf(movement_noise + noise_impulse, 0.0, 1.0)

	# --- Gravity & Movement ---
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_on_floor():
		direction = lerp(direction, (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized(), delta * lerp_speed)
	else:
		if input_dir != Vector2.ZERO:
			direction = lerp(direction, (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized(), delta * 3.0)

	if is_lockpicking and _lockpick_approaching:
		var to_stand := Vector2(_lockpick_stand_pos.x - global_position.x, _lockpick_stand_pos.z - global_position.z)
		var dist := to_stand.length()
		_lockpick_approach_timer += delta
		if dist <= 0.05 or _lockpick_approach_timer >= LOCKPICK_APPROACH_MAX_TIME:
			_lockpick_approaching = false
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			var dir_xz := to_stand / dist
			var spd := minf(LOCKPICK_APPROACH_SPEED, maxf(0.45, dist * 6.5))
			velocity.x = dir_xz.x * spd
			velocity.z = dir_xz.y * spd
	elif direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed)
		velocity.z = move_toward(velocity.z, 0.0, current_speed)

	# Safeguard player body to stay strictly upright on the horizontal plane
	rotation.x = 0.0
	rotation.z = 0.0
	var pre_pos_xz := Vector2(global_position.x, global_position.z)
	move_and_slide()
	if is_lockpicking and _lockpick_approaching:
		if Vector2(global_position.x, global_position.z).distance_to(pre_pos_xz) < 0.002:
			_lockpick_stall_timer += delta
			if _lockpick_stall_timer >= 0.16:
				_lockpick_approaching = false
				velocity.x = 0.0
				velocity.z = 0.0
		else:
			_lockpick_stall_timer = 0.0
	_publish_sync_transforms()

	# --- Mobile Touch HUD & Crosshair Prompt Synchronizations ---
	var can_interact_now := external_interact_available
	var prompt_msg := external_interact_text if external_interact_available else ""
	if not can_interact_now and life_state == LifeState.ALIVE and wake_state == WakeState.AWAKE \
		and _inside_wardrobe_spot != null and is_instance_valid(_inside_wardrobe_spot):
		can_interact_now = true
		prompt_msg = "Close Wardrobe" if bool(_inside_wardrobe_spot.get("wardrobe_doors_open")) else "Open Wardrobe"
	if not can_interact_now and life_state == LifeState.ALIVE and wake_state == WakeState.AWAKE:
		var near_downed := _find_nearby_downed_teammate()
		if near_downed:
			var m_name: String = str(near_downed.get("player_name")) if near_downed.get("player_name") != null else "Teammate"
			can_interact_now = true
			if carried_item_id == "sanity_pills":
				prompt_msg = "Give Sanity Pills to %s" % m_name
			else:
				prompt_msg = "%s is Paranoid (Need Sanity Pills)" % m_name
	if not can_interact_now and interact_ray_cast and interact_ray_cast.is_colliding():
		var col = interact_ray_cast.get_collider()
		if col:
			var c_name: String = str(col.name).to_lower()
			var p_name: String = str(col.get_parent().name).to_lower() if col.get_parent() else ""
			if col.is_in_group("interactable") or col.has_method("interact") or col.has_meta("interactable") \
				or "door" in c_name or "door" in p_name \
				or "bag" in c_name or "bag" in p_name \
				or "item" in c_name or "item" in p_name \
				or "vase" in c_name or "vase" in p_name \
				or "trunk" in c_name or "trunk" in p_name \
				or "switch" in c_name or "puzzle" in c_name \
				or "drawer" in c_name or "cabinet" in c_name or "key" in c_name:
				if col.has_method("can_interact_with") and not bool(col.can_interact_with(self)):
					can_interact_now = false
					prompt_msg = ""
				else:
					can_interact_now = true
					if col.has_method("get_interact_prompt_for"):
						prompt_msg = str(col.get_interact_prompt_for(self))
					elif col.has_method("get_interact_prompt"):
						prompt_msg = str(col.get_interact_prompt())

	var is_touch_ui: bool = _is_mobile_profile()
	if _hotbar_feedback_timer > 0.0:
		_hotbar_feedback_timer = maxf(0.0, _hotbar_feedback_timer - delta)
		if _hotbar_feedback_timer <= 0.0 and _hotbar_feedback_label and is_instance_valid(_hotbar_feedback_label):
			_hotbar_feedback_label.visible = false
	_update_inventory_hud()
	if is_touch_ui and mobile_controls:
		mobile_controls.update_crouch_ui(crouching)
		var can_item_action := active_slot == HotbarSlot.ITEM and has_carried_item() and life_state == LifeState.ALIVE and wake_state == WakeState.AWAKE and not is_in_cutscene and not is_lockpicking
		var show_drop := external_drop_available or can_item_action
		var show_use_item := can_item_action and is_carried_item_self_usable()
		mobile_controls.set_drop_visible(show_drop)
		if mobile_controls.has_method("set_use_item_visible"):
			mobile_controls.set_use_item_visible(show_use_item, "USE")
		mobile_controls.set_interact_visible(can_interact_now, prompt_msg if not prompt_msg.is_empty() else "USE")

	if crosshair_dot and is_multiplayer_authority():
		crosshair_dot.visible = crosshair_enabled and not is_in_cutscene and not is_lockpicking

	if crosshair_ring and is_multiplayer_authority():
		var show_ring := false
		if not is_in_cutscene and not is_lockpicking and not _action_progress_active and crosshair_enabled:
			show_ring = can_interact_now
		crosshair_ring.visible = show_ring

	if interact_prompt_label and is_multiplayer_authority():
		if not is_in_cutscene and not is_lockpicking and not _action_progress_active and can_interact_now and not prompt_msg.is_empty():
			interact_prompt_label.add_theme_font_size_override("font_size", 25 if is_touch_ui else 14)
			interact_prompt_label.add_theme_constant_override("outline_size", 5 if is_touch_ui else 4)
			interact_prompt_label.text = prompt_msg if is_touch_ui else ("[E] " + prompt_msg)
			interact_prompt_label.visible = true
		else:
			interact_prompt_label.visible = false


# --- Proximity Voice Chat System (Native TwoVoIP: Opus + RNNoise + SpeexDSP) ---
func _setup_voice_capture() -> void:
	if not is_multiplayer_authority():
		return
	if not is_instance_valid(voice_transmitter):
		voice_transmitter = VOIP_TRANSMITTER_SCRIPT.new()
		voice_transmitter.name = "VoipTransmitter"
		add_child(voice_transmitter)
		voice_transmitter.control_packet_ready.connect(_on_voice_control_packet_ready)
		voice_transmitter.audio_packet_ready.connect(_on_voice_audio_packet_ready)
		voice_transmitter.level_updated.connect(_on_voice_level_updated)

	voice_transmitter.preview_only = false
	voice_transmitter.is_muted = is_mic_muted
	voice_transmitter.configure_mic_settings(mic_threshold, mic_sensitivity, mic_auto_sensitivity)
	match voice_mode:
		VoiceMode.PUSH_TO_TALK:
			voice_transmitter.voice_mode = VoipTransmitter.VoiceMode.PUSH_TO_TALK
		VoiceMode.ALWAYS_ON:
			voice_transmitter.voice_mode = VoipTransmitter.VoiceMode.ALWAYS_ON
		_:
			voice_transmitter.voice_mode = VoipTransmitter.VoiceMode.OPEN_MIC

	if multiplayer and not multiplayer.peer_connected.is_connected(_on_voip_peer_connected):
		multiplayer.peer_connected.connect(_on_voip_peer_connected)

	voice_transmitter.start_capture()
	_update_voice_hud_status(false, 0.0)


func _setup_voice_playback() -> void:
	if is_multiplayer_authority():
		return
	if voice_player_3d and not is_instance_valid(voice_speaker):
		voice_speaker = TWOVOIP_SPEAKER_SCENE.instantiate()
		voice_speaker.name = "TwoVoipSpeaker"
		voice_speaker.audio_buffer_lag_time_target = 0.35
		voice_speaker.audio_buffer_length = 3.0
		voice_speaker.maximum_playout_recovery_speed = 1.05
		voice_speaker.stale_episode_timeout = 4.0
		voice_speaker.missing_footer_timeout = 4.0
		voice_player_3d.add_child(voice_speaker)


func _exit_tree() -> void:
	if multiplayer and multiplayer.peer_connected.is_connected(_on_voip_peer_connected):
		multiplayer.peer_connected.disconnect(_on_voip_peer_connected)
	if voice_transmitter and is_instance_valid(voice_transmitter):
		voice_transmitter.stop_capture()
	if _mindscape and is_instance_valid(_mindscape):
		_mindscape.queue_free()
	_mindscape = null
	if _spectate_mindscape and is_instance_valid(_spectate_mindscape):
		_spectate_mindscape.queue_free()
	_spectate_mindscape = null
	if _spectate_cam and is_instance_valid(_spectate_cam):
		_spectate_cam.queue_free()
	_spectate_cam = null
	if _hide_vignette_layer and is_instance_valid(_hide_vignette_layer):
		_hide_vignette_layer.queue_free()
	_hide_vignette_layer = null
	if _hide_heartbeat_player and is_instance_valid(_hide_heartbeat_player):
		_hide_heartbeat_player.stop()


func _on_voip_peer_connected(peer_id: int) -> void:
	if not is_inside_tree() or not is_multiplayer_authority() or not voice_transmitter:
		return
	if not multiplayer or not multiplayer.multiplayer_peer or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		return
	var midstream := voice_transmitter.get_midstream_control_packets()
	for pkt in midstream:
		receive_voice_control_packet.rpc_id(peer_id, pkt)


func _on_voice_control_packet_ready(packet: PackedByteArray) -> void:
	if life_state == LifeState.DEAD:
		return
	if not is_inside_tree() or not multiplayer or not multiplayer.multiplayer_peer:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if multiplayer.get_peers().is_empty():
		return
	receive_voice_control_packet.rpc(packet)


func _on_voice_audio_packet_ready(packet: PackedByteArray) -> void:
	if life_state == LifeState.DEAD:
		return
	if not is_inside_tree() or not multiplayer or not multiplayer.multiplayer_peer:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if multiplayer.get_peers().is_empty():
		return
	receive_voice_audio_packet.rpc(packet)


func _on_voice_level_updated(current_db: float, rms: float, _speech_prob: float, is_transmitting: bool) -> void:
	_update_voice_hud_status(is_transmitting, rms)
	_cosmetic_voip_level = clampf(rms * 6.5, 0.0, 1.0) if is_transmitting else 0.0
	if is_transmitting:
		var net := get_node_or_null("/root/NetworkManager")
		var enemy_hears_voice: bool = bool(net.host_settings.get("enemy_hears_voice", true)) if net else true
		if enemy_hears_voice:
			var speech_loudness: float = clampf((current_db + 45.0) / 35.0, 0.15, 1.0)
			noise_impulse = maxf(noise_impulse, speech_loudness)


func _process_voice_chat(delta: float) -> void:
	if not is_multiplayer_authority():
		if life_state == LifeState.DEAD or _spectated_fp:
			remote_talking_timer = 0.0
			if voice_indicator:
				voice_indicator.visible = false
			return
		var actively_playing: bool = false
		if voice_speaker and voice_speaker.get("inopusstream") == true:
			actively_playing = true
		if actively_playing:
			remote_talking_timer = maxf(remote_talking_timer, 0.25)
		elif remote_talking_timer > 0.0:
			remote_talking_timer -= delta
			if remote_talking_timer <= 0.0 and voice_indicator:
				voice_indicator.visible = false
		return

	if Input.is_action_just_pressed("toggle_voice_mode"):
		toggle_mic_mute()

	if voice_transmitter:
		voice_transmitter.ptt_held = Input.is_action_pressed("push_to_talk")
		voice_transmitter.is_muted = is_mic_muted or (life_state == LifeState.DEAD)


@rpc("any_peer", "call_remote", "reliable", 1)
func receive_voice_control_packet(packet: PackedByteArray) -> void:
	if is_multiplayer_authority():
		return
	if not is_instance_valid(voice_speaker):
		_setup_voice_playback()
	if not is_instance_valid(voice_speaker):
		return
	voice_speaker.receive_audio_packet(packet)
	if voice_indicator:
		if life_state == LifeState.DEAD or _spectated_fp:
			voice_indicator.visible = false
			remote_talking_timer = 0.0
			return
		var ctrl := TwoVoipPacket.decode_control_packet(packet)
		if not ctrl.is_empty():
			if ctrl[0] == TwoVoipPacket.TYPE_START:
				voice_indicator.visible = true
				remote_talking_timer = 0.5
			elif ctrl[0] == TwoVoipPacket.TYPE_END:
				remote_talking_timer = minf(remote_talking_timer, 0.15)


@rpc("any_peer", "call_remote", "unreliable", 2)
func receive_voice_audio_packet(packet: PackedByteArray) -> void:
	if is_multiplayer_authority():
		return
	if not is_instance_valid(voice_speaker):
		_setup_voice_playback()
	if not is_instance_valid(voice_speaker):
		return
	if voice_indicator:
		if life_state == LifeState.DEAD or _spectated_fp:
			voice_indicator.visible = false
			remote_talking_timer = 0.0
		else:
			voice_indicator.visible = true
			remote_talking_timer = 0.45
			_cosmetic_voip_level = maxf(_cosmetic_voip_level, 0.78)
	voice_speaker.receive_audio_packet(packet)


func _update_voice_hud_status(is_transmitting: bool, _volume: float) -> void:
	if not voice_hud or not voice_hud.visible or not voice_label or not voice_mic_icon:
		return
	
	if is_mic_muted:
		voice_mic_icon.modulate = Color(0.8, 0.45, 0.45, 0.7)
		voice_label.text = "VOICE: MUTED"
		voice_label.add_theme_color_override("font_color", Color(0.8, 0.45, 0.45, 0.75))
		return

	var mode_text := "PTT"
	if voice_mode == VoiceMode.OPEN_MIC:
		mode_text = "AUTO"
	elif voice_mode == VoiceMode.ALWAYS_ON:
		mode_text = "OPEN"
	
	if is_transmitting:
		voice_mic_icon.modulate = Color(0.9, 0.88, 0.8, 0.85)
		voice_label.text = "VOICE: ACTIVE"
		voice_label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82, 0.9))
	else:
		voice_mic_icon.modulate = Color(0.6, 0.62, 0.66, 0.45)
		voice_label.text = "VOICE: %s" % mode_text
		voice_label.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72, 0.55))


func _play_footstep_sfx() -> void:
	if footstep_player_3d:
		footstep_player_3d.stream = SFX_STEP_1 if (step_counter % 2 == 0) else SFX_STEP_2
		step_counter += 1
		footstep_player_3d.pitch_scale = randf_range(0.95, 1.05)
		footstep_player_3d.play()


func _play_click_sfx() -> void:
	if click_player_3d:
		click_player_3d.pitch_scale = randf_range(0.96, 1.04)
		click_player_3d.play()


func _play_crouch_sfx() -> void:
	if crouch_player_3d:
		crouch_player_3d.pitch_scale = randf_range(0.94, 1.06)
		crouch_player_3d.play()


func _play_crank_sfx() -> void:
	if crank_player_3d:
		crank_player_3d.pitch_scale = randf_range(0.95, 1.05)
		crank_player_3d.play()


func _ensure_noise_waveform_bars() -> void:
	if not noise_waveform or not is_instance_valid(noise_waveform):
		return
	if _noise_wave_bars.size() == 5 and is_instance_valid(_noise_wave_bars[0]):
		return
	_noise_wave_bars.clear()
	for child in noise_waveform.get_children():
		child.queue_free()
	for i in range(5):
		var bar := ColorRect.new()
		bar.name = "WaveBar_%d" % i
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = Color(0.45, 0.85, 0.68, 0.92)
		bar.position = Vector2(float(i) * 6.0, 9.0)
		bar.size = Vector2(3.0, 2.0)
		noise_waveform.add_child(bar)
		_noise_wave_bars.append(bar)


func _update_noise_hud(delta: float) -> void:
	if not is_multiplayer_authority() or not is_inside_tree() or life_state != LifeState.ALIVE:
		if noise_waveform and is_instance_valid(noise_waveform):
			noise_waveform.visible = false
		return

	if not noise_waveform or not is_instance_valid(noise_waveform):
		return

	_ensure_noise_waveform_bars()
	if _noise_wave_bars.size() < 5:
		return

	var target_level: float = clampf(noise_level, 0.0, 1.0)
	var rise_rate: float = delta * (20.0 if target_level >= _noise_visual_level else 10.0)
	_noise_visual_level = lerpf(_noise_visual_level, target_level, clampf(rise_rate, 0.0, 1.0))

	var target_alpha: float = 0.0 if _noise_visual_level < 0.05 else clampf((_noise_visual_level - 0.05) / 0.09, 0.0, 1.0)
	var alpha_rate: float = delta * (16.0 if target_alpha >= _noise_wave_alpha else 4.5)
	_noise_wave_alpha = lerpf(_noise_wave_alpha, target_alpha, clampf(alpha_rate, 0.0, 1.0))
	noise_waveform.modulate = Color(1.0, 1.0, 1.0, _noise_wave_alpha)
	noise_waveform.visible = _noise_wave_alpha > 0.01

	if not noise_waveform.visible:
		return

	_noise_wave_t += delta * lerpf(7.0, 22.0, _noise_visual_level)

	var is_danger: bool = _noise_visual_level >= 0.65
	var bar_color: Color = Color(0.45, 0.85, 0.68, 0.92)
	if is_danger:
		var danger_pulse: float = 0.88 + 0.12 * sin(_noise_wave_t * 1.4)
		bar_color = Color(1.0, 0.24 * danger_pulse, 0.20 * danger_pulse, 1.0)
	elif _noise_visual_level >= 0.30:
		bar_color = Color(0.98, 0.78, 0.28, 0.96)

	var weights: Array[float] = [0.48, 0.82, 1.0, 0.78, 0.45]
	var freqs: Array[float] = [1.15, 1.45, 1.0, 1.65, 1.25]
	var phases: Array[float] = [0.0, 1.35, 2.6, 3.85, 5.1]

	for i in range(5):
		var bar := _noise_wave_bars[i]
		if not is_instance_valid(bar):
			continue
		var wave: float = 0.65 + 0.35 * sin(_noise_wave_t * freqs[i] + phases[i])
		var bar_h: float = clampf(2.0 + _noise_visual_level * 16.0 * weights[i] * wave, 2.0, 18.0)
		var jitter_y: float = sin(_noise_wave_t * 3.1 + float(i) * 2.1) * 0.8 if is_danger else 0.0
		var bar_y: float = clampf((20.0 - bar_h) * 0.5 + jitter_y, 0.0, 20.0 - bar_h)
		bar.color = bar_color
		bar.position = Vector2(float(i) * 6.0, bar_y)
		bar.size = Vector2(3.0, bar_h)


@rpc("any_peer", "call_local", "reliable")
func receive_caught_by_pontianak() -> void:
	_handle_caught_by_enemy("pontianak")


func receive_caught_by_pocong() -> void:
	_handle_caught_by_enemy("pocong")


func _handle_caught_by_enemy(enemy_type: String) -> void:
	if not is_multiplayer_authority() or life_state != LifeState.ALIVE or _revive_grace_timer > 0.0:
		return
	if is_player_hiding():
		force_exit_hiding_immediate()
	if has_method("apply_jumpscare_shake"):
		call("apply_jumpscare_shake", 0.65)
	flashlight_is_on = false

	var net := get_node_or_null("/root/NetworkManager")
	var rev_limit: int = int(net.host_settings.get("revives_per_day", 1)) if net else 1
	var can_revive := (rev_limit < 0) or (rev_limit > 0 and _revives_used_today < rev_limit)

	if can_revive:
		_enter_downed_state(enemy_type)
	else:
		_enter_dead_state()


func _set_body_collision_enabled(enabled: bool) -> void:
	collision_layer = 1 if enabled else 0
	if standing_collision_shape:
		standing_collision_shape.disabled = not enabled
	if crouching_collision_shape:
		crouching_collision_shape.disabled = true


@rpc("any_peer", "call_local", "reliable")
func request_revive() -> void:
	if not is_multiplayer_authority() or life_state != LifeState.DOWNED:
		return
	_revives_used_today += 1
	life_state = LifeState.ALIVE
	sanity = MAX_SANITY
	_clear_pocong_lock()
	_update_sanity_overlay(0.0)
	if camera_3d and is_instance_valid(camera_3d):
		camera_3d.fov = _base_camera_fov
	_maybe_sync_vitals(0.0, true)
	_downed_bleedout = DOWNED_BLEEDOUT_DURATION
	_revive_grace_timer = 5.0
	_set_body_collision_enabled(true)
	for enemy in get_tree().get_nodes_in_group("pontianak"):
		if is_instance_valid(enemy) and enemy is Node3D and global_position.distance_to((enemy as Node3D).global_position) < 5.5:
			if enemy.has_method("reset_to_roam"):
				enemy.reset_to_roam()
	_set_screaming_active(false)
	_cleanup_mindscape(true)
	if head:
		head.position = Vector3.ZERO
		head.rotation.x = 0.0
	if eyes:
		eyes.rotation.z = 0.0
	if fp_item_container:
		fp_item_container.visible = true
	_update_fp_item_model()
	if fp_rig and is_instance_valid(fp_rig):
		fp_rig.visible = true
	_clear_life_overlay()
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_life_state.rpc(LifeState.ALIVE)
	_notify_main_life_changed()


@rpc("authority", "call_remote", "reliable")
func _sync_life_state(new_state: int) -> void:
	life_state = new_state
	_apply_remote_life_visuals()


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_mindscape_state(state: Array, remaining_sec: float) -> void:
	_remote_mindscape_state = state
	_remote_mindscape_time = remaining_sec


func _enter_downed_state(enemy_type: String = "pontianak") -> void:
	_clear_pocong_lock()
	_pocong_stare_intensity = 0.0
	if camera_3d and is_instance_valid(camera_3d):
		camera_3d.fov = _base_camera_fov
	_update_sanity_overlay(0.0)
	life_state = LifeState.DOWNED
	_downed_bleedout = DOWNED_BLEEDOUT_DURATION
	if head:
		head.position.y = -0.35
	if fp_rig and is_instance_valid(fp_rig):
		fp_rig.visible = true
	if fp_item_container:
		fp_item_container.visible = false
	_set_screaming_active(true)
	_start_mindscape(enemy_type)
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_life_state.rpc(LifeState.DOWNED)
	_update_life_overlay()
	_notify_main_life_changed()


func _enter_dead_state() -> void:
	_clear_pocong_lock()
	_pocong_stare_intensity = 0.0
	if camera_3d and is_instance_valid(camera_3d):
		camera_3d.fov = _base_camera_fov
	_update_sanity_overlay(0.0)
	if is_multiplayer_authority() and has_carried_item():
		drop_carried_item(true)
	life_state = LifeState.DEAD
	_set_body_collision_enabled(false)
	flashlight_is_on = false
	_update_light_visibility()
	if torch_body:
		torch_body.visible = false
	if lantern_body:
		lantern_body.visible = false
	if interact_ray_cast:
		interact_ray_cast.enabled = false
	close_flashlight_tooltip(true)
	crouching = false
	walking = false
	is_cranking = false
	crank_reach_blend = 0.0
	noise_level = 0.0
	velocity = Vector3.ZERO
	touch_move_vector = Vector2.ZERO
	touch_crouch_active = false
	touch_crank_held = false
	touch_interact_held = false
	is_pouring_petrol = false
	_pour_blend = 0.0
	_set_screaming_active(false)
	if _scream_player_3d and is_instance_valid(_scream_player_3d):
		_scream_player_3d.queue_free()
	_scream_player_3d = null
	_cleanup_mindscape(false)
	if head:
		head.position = Vector3.ZERO
	if eyes:
		eyes.rotation.z = 0.0
	if fp_rig and is_instance_valid(fp_rig):
		fp_rig.visible = false
	if fp_item_container and is_instance_valid(fp_item_container):
		fp_item_container.visible = false
	if voice_transmitter and is_instance_valid(voice_transmitter):
		voice_transmitter.is_muted = true
	if is_multiplayer_authority():
		if mobile_controls:
			mobile_controls.visible = false
		set_action_progress(false, 0.0)
		if crosshair_dot:
			crosshair_dot.visible = false
		if crosshair_layer:
			crosshair_layer.visible = false
		if flashlight_hud:
			flashlight_hud.visible = false
		if voice_hud:
			voice_hud.visible = false
	if retro_skeleton and is_instance_valid(retro_skeleton):
		retro_skeleton.set_paranoid_outline(false)
		retro_skeleton.set_first_person(false)
		retro_skeleton.visible = true
	if name_tag:
		name_tag.visible = false
	if voice_indicator:
		voice_indicator.visible = false
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_life_state.rpc(LifeState.DEAD)
	_setup_spectate_camera()
	_update_spectate_camera(0.0)
	_update_sanity_overlay(0.0)
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	_update_life_overlay()
	_notify_main_life_changed()


func _apply_remote_life_visuals() -> void:
	_set_body_collision_enabled(life_state != LifeState.DEAD)
	if retro_skeleton and is_instance_valid(retro_skeleton):
		retro_skeleton.visible = true
		retro_skeleton.position.y = 0.0
		retro_skeleton.rotation_degrees.x = 0.0
		retro_skeleton.set_paranoid_outline(life_state == LifeState.DOWNED, _paranoid_pulse_t)
	_set_screaming_active(life_state == LifeState.DOWNED)
	if life_state != LifeState.ALIVE:
		flashlight_is_on = false
		_update_light_visibility()
		if torch_body:
			torch_body.visible = false
		if lantern_body:
			lantern_body.visible = false
	if name_tag and not is_multiplayer_authority():
		var net := get_node_or_null("/root/NetworkManager")
		var show_tags: bool = bool(net.host_settings.get("show_name_tags", true)) if net else true
		name_tag.visible = show_tags and (life_state != LifeState.DEAD)


func _notify_main_life_changed() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("on_player_life_changed"):
		if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and not multiplayer.is_server():
			scene.on_player_life_changed.rpc_id(1)
		else:
			scene.on_player_life_changed()


func _process_non_alive_state(delta: float) -> void:
	_clear_pocong_lock()
	_pocong_stare_intensity = move_toward(_pocong_stare_intensity, 0.0, delta * 3.5)
	velocity = Vector3.ZERO
	if life_state != LifeState.DEAD:
		move_and_slide()
	if not is_multiplayer_authority():
		return
	if life_state == LifeState.DOWNED:
		_update_sanity_overlay(delta)
		_downed_bleedout -= delta
		_paranoid_pulse_t += delta
		_mindscape_sync_timer += delta
		if _mindscape_sync_timer >= 0.055:
			_mindscape_sync_timer = 0.0
			if _mindscape and is_instance_valid(_mindscape) and _mindscape.is_in_mindscape_phase():
				if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
					_sync_mindscape_state.rpc(_mindscape.get_sync_state(), _downed_bleedout)
		if head:
			head.position.x = sin(_paranoid_pulse_t * 36.0) * 0.016
			head.position.y = -0.35 + cos(_paranoid_pulse_t * 29.0) * 0.014
		if eyes:
			eyes.rotation.z = sin(_paranoid_pulse_t * 24.0) * 0.045
		_update_life_overlay()
		if _downed_bleedout <= 0.0:
			_enter_dead_state()
	elif life_state == LifeState.DEAD:
		_update_spectate_camera(delta)
		_update_sanity_overlay(delta)
		_update_flashlight_hud(delta)
		_update_inventory_hud()


func _get_alive_teammates() -> Array[Node3D]:
	var res: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group("players"):
		if n == self or not (n is Node3D) or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		if int(n.get("life_state")) == LifeState.ALIVE:
			res.append(n)
	return res


func _get_downed_teammates() -> Array[Node3D]:
	var res: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group("players"):
		if n == self or not (n is Node3D) or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		if int(n.get("life_state")) == LifeState.DOWNED:
			res.append(n)
	return res


func _get_spectate_targets() -> Array[Node3D]:
	var res := _get_alive_teammates()
	res.append_array(_get_downed_teammates())
	return res


func _find_nearby_downed_teammate() -> Node:
	var best: Node = null
	var best_d := 2.6
	for n in get_tree().get_nodes_in_group("players"):
		if n == self or not (n is Node3D) or not is_instance_valid(n):
			continue
		if int(n.get("life_state")) == LifeState.DOWNED:
			var d := global_position.distance_to(n.global_position)
			if d <= best_d:
				best_d = d
				best = n
	return best


func _setup_spectate_camera() -> void:
	if _spectate_cam and is_instance_valid(_spectate_cam):
		_spectate_cam.current = true
		return
	_spectate_cam = Camera3D.new()
	_spectate_cam.name = "SpectateCamera"
	_spectate_cam.fov = 68.0
	get_tree().current_scene.add_child(_spectate_cam)
	_spectate_cam.current = true


func _cycle_spectate_target() -> void:
	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_spectate_cycle_msec < 120:
		return
	_last_spectate_cycle_msec = now_msec
	_spectate_idx += 1
	_update_life_overlay()


func set_spectated_first_person(enabled: bool, _delta: float = 0.0) -> void:
	var state_changed := (_spectated_fp != enabled)
	_spectated_fp = enabled
	if not enabled:
		if fp_rig and is_instance_valid(fp_rig):
			fp_rig.visible = false
		if state_changed:
			_update_light_visibility()
			_sync_light_positions()
		return
	var need_refresh := state_changed
	if fp_rig == null or not is_instance_valid(fp_rig):
		_setup_fp_rig()
		_last_fp_has_flashlight = has_flashlight
		_last_fp_mode = flashlight_mode
		_last_fp_light_on = flashlight_is_on
		_last_fp_slot = active_slot
		_last_fp_carried = carried_item_id
		need_refresh = true
	elif has_flashlight != _last_fp_has_flashlight or flashlight_mode != _last_fp_mode or flashlight_is_on != _last_fp_light_on or active_slot != _last_fp_slot or carried_item_id != _last_fp_carried:
		_last_fp_has_flashlight = has_flashlight
		_last_fp_mode = flashlight_mode
		_last_fp_light_on = flashlight_is_on
		_last_fp_slot = active_slot
		_last_fp_carried = carried_item_id
		_update_fp_item_model()
		need_refresh = true
	if need_refresh:
		_update_fp_rig(0.0)
		_sync_light_positions()
		_update_light_visibility()


func _restore_spectate_target_body() -> void:
	if _spectate_target and is_instance_valid(_spectate_target):
		if not _spectate_target.is_multiplayer_authority():
			var old_cam: Camera3D = _spectate_target.get("camera_3d") as Camera3D
			if old_cam and is_instance_valid(old_cam):
				old_cam.current = false
				var old_base_fov: float = float(_spectate_target.get("_base_camera_fov")) if _spectate_target.get("_base_camera_fov") != null else 75.0
				old_cam.fov = old_base_fov
		if _spectate_target.has_method("set_spectated_first_person"):
			_spectate_target.set_spectated_first_person(false)
		var skel: Variant = _spectate_target.get("retro_skeleton")
		if skel and is_instance_valid(skel):
			skel.set_first_person(false)
		if _spectate_target.has_method("_apply_remote_life_visuals"):
			_spectate_target._apply_remote_life_visuals()
	_spectate_target = null
	if life_state == LifeState.DEAD and _spectate_cam and is_instance_valid(_spectate_cam):
		_spectate_cam.current = true


func _cleanup_spectate_mindscape() -> void:
	if _spectate_mindscape and is_instance_valid(_spectate_mindscape):
		_spectate_mindscape.queue_free()
	_spectate_mindscape = null
	_spectate_mindscape_target = null


func _update_spectate_camera(delta: float) -> void:
	if _spectate_target != null and (not is_instance_valid(_spectate_target) or _spectate_target.is_queued_for_deletion()):
		_spectate_target = null
	var mates := _get_spectate_targets()
	if mates.is_empty():
		_restore_spectate_target_body()
		_cleanup_spectate_mindscape()
		if _spectate_cam and is_instance_valid(_spectate_cam):
			_spectate_cam.current = true
		if not _life_label or _life_label.text.begins_with("SPECTATING:") or _life_label.text.is_empty():
			_update_life_overlay()
		_empty_spectate_recheck_timer += delta
		if _empty_spectate_recheck_timer >= 1.5:
			_empty_spectate_recheck_timer = 0.0
			var scene := get_tree().current_scene
			var trans_active: bool = bool(scene.get("_day_transition_active")) if scene else false
			if not trans_active:
				_notify_main_life_changed()
		return
	_empty_spectate_recheck_timer = 0.0
	_spectate_idx = _spectate_idx % mates.size()
	var target := mates[_spectate_idx]
	if _spectate_target != target:
		_restore_spectate_target_body()
		_spectate_target = target
		_update_life_overlay()

	var has_alive := not _get_alive_teammates().is_empty()
	var target_is_downed := int(target.get("life_state")) == LifeState.DOWNED
	var show_mindscape := target_is_downed and (not has_alive)

	if show_mindscape:
		if _spectate_mindscape_target != target or not (_spectate_mindscape and is_instance_valid(_spectate_mindscape)):
			_cleanup_spectate_mindscape()
			var parent_scene := get_tree().current_scene
			if parent_scene:
				_spectate_mindscape = MINDSCAPE_REALM_SCRIPT.new()
				_spectate_mindscape.name = "SpectatorMindscape_%d" % target.get_multiplayer_authority()
				parent_scene.add_child(_spectate_mindscape)
				_spectate_mindscape.setup_spectator(target)
				_spectate_mindscape_target = target
				_update_life_overlay()
		if _spectate_mindscape and is_instance_valid(_spectate_mindscape):
			var st: Variant = target.get("_remote_mindscape_state")
			if st is Array:
				_spectate_mindscape.apply_spectator_state(st, delta)
		_update_life_overlay()
		return

	_cleanup_spectate_mindscape()
	if _spectate_target and is_instance_valid(_spectate_target):
		if _spectate_target.has_method("set_spectated_first_person"):
			_spectate_target.set_spectated_first_person(not target_is_downed, delta)
		var t_skel: Variant = _spectate_target.get("retro_skeleton")
		if t_skel and is_instance_valid(t_skel):
			t_skel.set_first_person(not target_is_downed)
		var t_nt: Variant = _spectate_target.get("name_tag")
		if t_nt and is_instance_valid(t_nt):
			t_nt.visible = false
		var t_vi: Variant = _spectate_target.get("voice_indicator")
		if t_vi and is_instance_valid(t_vi):
			t_vi.visible = false

	var t_cam: Camera3D = target.get("camera_3d") as Camera3D
	if target_is_downed:
		if t_cam and is_instance_valid(t_cam) and not target.is_multiplayer_authority():
			t_cam.current = false
		if _spectate_cam and is_instance_valid(_spectate_cam):
			_spectate_cam.current = true
			var back_dir := target.global_transform.basis.z.normalized()
			var desired_pos := target.global_position + Vector3(0.0, 1.55, 0.0) + back_dir * 2.0
			_spectate_cam.global_position = _spectate_cam.global_position.lerp(desired_pos, minf(1.0, delta * 8.0))
			_spectate_cam.look_at(target.global_position + Vector3(0.0, 0.90, 0.0), Vector3.UP)
			_spectate_cam.fov = 68.0
	else:
		if t_cam and is_instance_valid(t_cam):
			if _spectate_cam and is_instance_valid(_spectate_cam):
				_spectate_cam.current = false
			var t_base_fov: float = float(target.get("_base_camera_fov")) if target.get("_base_camera_fov") != null else 75.0
			var t_stare: float = clampf(float(target.get("_pocong_stare_intensity")), 0.0, 1.0)
			var t_target_fov: float = lerpf(t_base_fov, 32.0, t_stare)
			t_cam.fov = lerpf(t_cam.fov, t_target_fov, clampf(delta * (POCONG_ZOOM_IN_SPEED if t_stare > 0.05 else POCONG_ZOOM_OUT_SPEED), 0.0, 1.0))
			if absf(t_cam.fov - t_base_fov) < 0.05 and t_stare <= 0.01:
				t_cam.fov = t_base_fov
			t_cam.current = true
		elif _spectate_cam and is_instance_valid(_spectate_cam):
			_spectate_cam.current = true
			_spectate_cam.global_position = target.global_position + Vector3(0.0, 1.55, 0.0)
			_spectate_cam.global_rotation = target.global_rotation


func _update_life_overlay() -> void:
	if not _life_overlay or not is_instance_valid(_life_overlay):
		_life_overlay = CanvasLayer.new()
		_life_overlay.name = "LifeStateOverlay"
		_life_overlay.layer = 35
		add_child(_life_overlay)

		var vbox := VBoxContainer.new()
		vbox.anchor_left = 0.15
		vbox.anchor_right = 0.85
		vbox.anchor_top = 0.08
		vbox.anchor_bottom = 0.24
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_life_overlay.add_child(vbox)

		var is_touch := _is_mobile_profile()
		_life_label = Label.new()
		_life_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_life_label.add_theme_font_size_override("font_size", 32 if is_touch else 24)
		_life_label.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
		_life_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_life_label.add_theme_constant_override("outline_size", 5)
		vbox.add_child(_life_label)

		_life_sub_label = Label.new()
		_life_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_life_sub_label.add_theme_font_size_override("font_size", 23 if is_touch else 16)
		_life_sub_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
		_life_sub_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_life_sub_label.add_theme_constant_override("outline_size", 4)
		vbox.add_child(_life_sub_label)

	if life_state == LifeState.DOWNED:
		if _life_label:
			_life_label.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
		var rem_total := maxi(0, int(ceilf(_downed_bleedout)))
		_life_label.text = "PARANOID MINDSCAPE (%d:%02d)" % [rem_total / 60, rem_total % 60]
		_life_sub_label.text = "Reach the glowing Reality Anchor to wake up, or wait for Sanity Pills."
	elif life_state == LifeState.DEAD:
		var mates := _get_spectate_targets()
		if mates.is_empty():
			_life_label.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
			_life_label.text = "UNCONSCIOUS"
			_life_sub_label.text = "Waiting for the next day..."
		else:
			var t := mates[_spectate_idx % mates.size()]
			var t_name: String = str(t.get("player_name")) if t.get("player_name") != null else "Player"
			_life_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
			_life_label.text = "SPECTATING: %s" % t_name
			_life_sub_label.text = ""


func _clear_life_overlay() -> void:
	_restore_spectate_target_body()
	_cleanup_spectate_mindscape()
	if _life_overlay and is_instance_valid(_life_overlay):
		_life_overlay.queue_free()
	_life_overlay = null
	_life_label = null
	_life_sub_label = null
	if _spectate_cam and is_instance_valid(_spectate_cam):
		_spectate_cam.current = false
		_spectate_cam.queue_free()
	_spectate_cam = null
	if camera_3d and is_instance_valid(camera_3d) and is_multiplayer_authority():
		camera_3d.current = true
		if crosshair_layer:
			crosshair_layer.visible = true
		if voice_hud:
			voice_hud.visible = true
		if flashlight_hud:
			flashlight_hud.visible = has_flashlight and flashlight_enabled_by_host and _is_draining_flashlight_mode(flashlight_mode)
		if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
			mobile_controls._check_platform_visibility()


func reset_for_new_day(spawn_pos: Vector3) -> void:
	if seated_car != null and is_instance_valid(seated_car) and seated_car.has_method("remove_peer_from_seat"):
		seated_car.remove_peer_from_seat(get_multiplayer_authority())
	seated_car = null
	seated_car_slot = -1
	force_exit_hiding_immediate()
	life_state = LifeState.ALIVE
	sanity = MAX_SANITY
	active_slot = HotbarSlot.FLASHLIGHT
	carried_item_id = ""
	sanity_pills_count = 0
	_clear_pocong_lock()
	_pocong_stare_intensity = 0.0
	if camera_3d and is_instance_valid(camera_3d):
		camera_3d.fov = _base_camera_fov
	_update_sanity_overlay(0.0)
	_set_body_collision_enabled(true)
	_downed_bleedout = DOWNED_BLEEDOUT_DURATION
	_revives_used_today = 0
	_empty_spectate_recheck_timer = 0.0
	_set_screaming_active(false)
	_cleanup_mindscape(true)
	_cleanup_spectate_mindscape()
	_restore_spectate_target_body()
	wake_state = WakeState.LAYING
	wake_progress = 0.0
	crouching = false
	walking = false
	is_cranking = false
	crank_reach_blend = 0.0
	noise_level = 0.0
	touch_move_vector = Vector2.ZERO
	touch_crouch_active = false
	touch_crank_held = false
	touch_interact_held = false
	is_pouring_petrol = false
	_pour_blend = 0.0
	flashlight_is_on = false
	flashlight_energy = 100.0
	flashlight_battery = 100.0
	_update_light_visibility()
	global_position = spawn_pos
	_sync_pos = position
	_sync_rot_y = rotation.y
	_sync_nek_y = 0.0
	_sync_head_x = 0.0
	velocity = Vector3.ZERO
	if interact_ray_cast and is_multiplayer_authority():
		interact_ray_cast.enabled = true
	if head:
		head.position = Vector3.ZERO
		head.rotation.x = 0.0
		head.rotation.y = 0.0
	if eyes:
		eyes.rotation.z = 0.0
	if fp_item_container:
		fp_item_container.visible = true
	if retro_skeleton and is_instance_valid(retro_skeleton):
		retro_skeleton.set_paranoid_outline(false)
		retro_skeleton.visible = true
		retro_skeleton.position.y = 0.0
		retro_skeleton.rotation_degrees.x = 0.0
		retro_skeleton.set_first_person(is_multiplayer_authority())
	_clear_life_overlay()
	if is_multiplayer_authority():
		if voice_transmitter and is_instance_valid(voice_transmitter):
			voice_transmitter.is_muted = is_mic_muted
		_setup_fp_rig()
		_update_flashlight_hud(0.0)
		_update_inventory_hud()
		_update_sanity_pills_hud()
		_maybe_sync_vitals(0.0, true)
		if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_sync_life_state.rpc(LifeState.ALIVE)
		start_wake_up()


func pickup_sanity_pills(_amount: int = 1) -> bool:
	return pickup_item("sanity_pills")


func _update_sanity_pills_hud() -> void:
	_update_inventory_hud()


func get_item_display_name(item_id: String) -> String:
	return str(ITEM_DISPLAY_NAMES.get(item_id, item_id.replace("_", " ").capitalize()))


func is_flashlight_slot_active() -> bool:
	return active_slot == HotbarSlot.FLASHLIGHT and has_flashlight and flashlight_enabled_by_host and (flashlight_mode != "disabled")


func has_carried_item() -> bool:
	return not carried_item_id.is_empty()


func can_pickup_item() -> bool:
	return carried_item_id.is_empty()


func select_slot(slot: int) -> void:
	if not is_multiplayer_authority():
		return
	if is_in_cutscene or wake_state != WakeState.AWAKE or life_state != LifeState.ALIVE or is_lockpicking:
		return
	var target_slot := clampi(slot, HotbarSlot.FLASHLIGHT, HotbarSlot.ITEM)
	if active_slot == target_slot:
		return
	active_slot = target_slot
	if active_slot != HotbarSlot.FLASHLIGHT:
		is_cranking = false
		crank_hold_timer = 0.0
		crank_reach_blend = 0.0
	_update_light_visibility()
	_update_fp_item_model()
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()
	_sync_inventory_rpc()
	_play_click_sfx()


func pickup_item(item_id: String) -> bool:
	if not is_multiplayer_authority() or item_id.is_empty():
		return false
	if not can_pickup_item():
		show_hotbar_feedback("Hands full (drop item first)")
		_play_click_sfx()
		return false
	carried_item_id = item_id
	sanity_pills_count = 1 if item_id == "sanity_pills" else 0
	active_slot = HotbarSlot.ITEM
	is_cranking = false
	crank_hold_timer = 0.0
	crank_reach_blend = 0.0
	_update_light_visibility()
	_update_fp_item_model()
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()
	_sync_inventory_rpc()
	_play_click_sfx()
	return true


func consume_carried_item() -> String:
	var prev := carried_item_id
	carried_item_id = ""
	sanity_pills_count = 0
	active_slot = HotbarSlot.FLASHLIGHT
	_update_light_visibility()
	_update_fp_item_model()
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()
	_sync_inventory_rpc()
	_maybe_sync_vitals(0.0, true)
	return prev


func drop_carried_item(force_drop: bool = false) -> bool:
	if not is_multiplayer_authority():
		return false
	if not force_drop and (is_seated_in_car() or is_under_bed_hiding()):
		return false
	if not force_drop and (active_slot != HotbarSlot.ITEM or not has_carried_item()):
		return false
	if not has_carried_item():
		return false
	var dropped_id := carried_item_id
	var is_silent_drop := crouching and not force_drop
	var cur_scene := get_tree().current_scene
	if cur_scene == null and get_parent() and get_parent().get_parent():
		cur_scene = get_parent().get_parent()
	if cur_scene and cur_scene.has_method("_handle_drop_item"):
		cur_scene._handle_drop_item(self, dropped_id, is_silent_drop)
	carried_item_id = ""
	sanity_pills_count = 0
	_update_light_visibility()
	_update_fp_item_model()
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	if mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()
	_sync_inventory_rpc()
	_play_click_sfx()
	return true


func show_hotbar_feedback(msg: String, duration: float = 2.0) -> void:
	if not is_multiplayer_authority():
		return
	_ensure_inventory_hud()
	if _hotbar_feedback_label and is_instance_valid(_hotbar_feedback_label):
		_hotbar_feedback_label.text = msg
		_hotbar_feedback_label.visible = true
		_hotbar_feedback_timer = duration


func _sync_inventory_rpc() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_inventory_state.rpc(active_slot, carried_item_id)


@rpc("authority", "call_remote", "reliable")
func _sync_inventory_state(slot: int, item_id: String) -> void:
	active_slot = clampi(slot, HotbarSlot.FLASHLIGHT, HotbarSlot.ITEM)
	carried_item_id = item_id
	sanity_pills_count = 1 if item_id == "sanity_pills" else 0
	_update_light_visibility()
	_update_fp_item_model()


func _ensure_inventory_hud() -> void:
	if not is_multiplayer_authority() or not crosshair_layer or not is_instance_valid(crosshair_layer):
		return
	if _hotbar_root and is_instance_valid(_hotbar_root):
		return

	var net := _get_net_mgr()
	if net and net.get("local_settings") != null:
		var saved_preset := str(net.local_settings.get("touch_size", "Normal"))
		if saved_preset in ["Small", "Normal", "Large"]:
			_hud_size_preset = saved_preset
	_last_hotbar_slot_sz = -1.0

	const SLOT_SZ: float = 76.0
	const ARM_LEN: float = 14.0
	const ARM_THICK: float = 2.0

	_hotbar_root = Control.new()
	_hotbar_root.name = "HotbarRoot"
	_hotbar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar_root.offset_left = -SLOT_SZ * 0.5
	_hotbar_root.offset_right = SLOT_SZ * 0.5
	_hotbar_root.offset_top = -94.0
	_hotbar_root.offset_bottom = -18.0
	crosshair_layer.add_child(_hotbar_root)

	_hotbar_feedback_label = Label.new()
	_hotbar_feedback_label.name = "HotbarFeedback"
	_hotbar_feedback_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hotbar_feedback_label.offset_left = -150.0
	_hotbar_feedback_label.offset_right = 150.0
	_hotbar_feedback_label.offset_top = -28.0
	_hotbar_feedback_label.offset_bottom = -4.0
	_hotbar_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotbar_feedback_label.add_theme_font_size_override("font_size", 13)
	_hotbar_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.35))
	_hotbar_feedback_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_hotbar_feedback_label.add_theme_constant_override("outline_size", 4)
	_hotbar_feedback_label.visible = false
	_hotbar_root.add_child(_hotbar_feedback_label)

	var empty_sb := StyleBoxEmpty.new()
	_item_slot_btn = Button.new()
	_item_slot_btn.name = "ItemSlotBtn"
	_item_slot_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_item_slot_btn.focus_mode = Control.FOCUS_NONE
	_item_slot_btn.add_theme_stylebox_override("normal", empty_sb)
	_item_slot_btn.add_theme_stylebox_override("hover", empty_sb)
	_item_slot_btn.add_theme_stylebox_override("pressed", empty_sb)
	_item_slot_btn.add_theme_stylebox_override("focus", empty_sb)
	_item_slot_btn.pressed.connect(func() -> void:
		if has_carried_item():
			select_slot(HotbarSlot.ITEM)
	)
	_hotbar_root.add_child(_item_slot_btn)

	# Four upside-down / upright L corners forming a clean square bracket frame
	_slot_corner_rects.clear()
	var corner_specs: Array[Rect2] = [
		Rect2(0.0, 0.0, ARM_LEN, ARM_THICK),
		Rect2(0.0, 0.0, ARM_THICK, ARM_LEN),
		Rect2(SLOT_SZ - ARM_LEN, 0.0, ARM_LEN, ARM_THICK),
		Rect2(SLOT_SZ - ARM_THICK, 0.0, ARM_THICK, ARM_LEN),
		Rect2(0.0, SLOT_SZ - ARM_THICK, ARM_LEN, ARM_THICK),
		Rect2(0.0, SLOT_SZ - ARM_LEN, ARM_THICK, ARM_LEN),
		Rect2(SLOT_SZ - ARM_LEN, SLOT_SZ - ARM_THICK, ARM_LEN, ARM_THICK),
		Rect2(SLOT_SZ - ARM_THICK, SLOT_SZ - ARM_LEN, ARM_THICK, ARM_LEN),
	]
	for spec in corner_specs:
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.position = spec.position
		cr.size = spec.size
		cr.color = Color(0.68, 0.70, 0.75, 0.34)
		_item_slot_btn.add_child(cr)
		_slot_corner_rects.append(cr)

	_item_slot_label = Label.new()
	_item_slot_label.name = "ItemSlotLabel"
	_item_slot_label.position = Vector2(6.0, 6.0)
	_item_slot_label.size = Vector2(SLOT_SZ - 12.0, SLOT_SZ - 12.0)
	_item_slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_slot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_slot_label.add_theme_font_size_override("font_size", 12)
	_item_slot_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
	_item_slot_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_item_slot_label.add_theme_constant_override("outline_size", 3)
	_item_slot_btn.add_child(_item_slot_label)


func _style_item_slot_frame(corner_col: Color) -> void:
	for cr in _slot_corner_rects:
		if is_instance_valid(cr):
			cr.color = corner_col


func _update_inventory_hud() -> void:
	if not is_multiplayer_authority():
		return
	if not _hotbar_root or not is_instance_valid(_hotbar_root):
		_ensure_inventory_hud()
	if not _hotbar_root or not is_instance_valid(_hotbar_root):
		return

	var src: Node = self
	var is_spectating := false
	if life_state == LifeState.DEAD:
		if _spectate_target and is_instance_valid(_spectate_target) and int(_spectate_target.get("life_state")) == LifeState.ALIVE:
			src = _spectate_target
			is_spectating = true
			if crosshair_layer:
				crosshair_layer.visible = true
			if crosshair_dot:
				crosshair_dot.visible = false
			if crosshair_ring:
				crosshair_ring.visible = false
			set_action_progress(false, 0.0)
			if interact_prompt_label:
				interact_prompt_label.visible = false
		else:
			_hotbar_root.visible = false
			return
	else:
		var should_show := not is_in_cutscene and wake_state == WakeState.AWAKE and life_state == LifeState.ALIVE and not is_lockpicking
		_hotbar_root.visible = should_show
		if not should_show:
			return

	_hotbar_root.visible = true

	var src_slot := int(src.get("active_slot"))
	var src_carried := str(src.get("carried_item_id"))
	var src_has_carried := not src_carried.is_empty()

	var is_touch := _is_mobile_profile()
	var slot_sz: float = 76.0
	var margin_b: float = 18.0
	var arm_len: float = 14.0
	var arm_thick: float = 2.0
	var slot_font_sz: int = 12
	if is_touch and not is_spectating:
		match _hud_size_preset:
			"Small":
				slot_sz = 88.0
				margin_b = 42.0
				arm_len = 16.0
				arm_thick = 2.5
				slot_font_sz = 17
			"Large":
				slot_sz = 126.0
				margin_b = 46.0
				arm_len = 22.0
				arm_thick = 3.5
				slot_font_sz = 23
			_:
				slot_sz = 108.0
				margin_b = 44.0
				arm_len = 19.0
				arm_thick = 3.0
				slot_font_sz = 20

	_hotbar_root.offset_left = -slot_sz * 0.5
	_hotbar_root.offset_right = slot_sz * 0.5
	_hotbar_root.offset_top = -(margin_b + slot_sz)
	_hotbar_root.offset_bottom = -margin_b
	if not is_equal_approx(_last_hotbar_slot_sz, slot_sz):
		_layout_inventory_slot(slot_sz, arm_len, arm_thick, slot_font_sz)
		_last_hotbar_slot_sz = slot_sz

	if _hotbar_feedback_label and is_instance_valid(_hotbar_feedback_label):
		if is_touch and not is_spectating:
			_hotbar_feedback_label.offset_left = -260.0
			_hotbar_feedback_label.offset_right = 260.0
			_hotbar_feedback_label.offset_top = -140.0
			_hotbar_feedback_label.offset_bottom = -108.0
			_hotbar_feedback_label.add_theme_font_size_override("font_size", 22)
		else:
			_hotbar_feedback_label.offset_left = -150.0
			_hotbar_feedback_label.offset_right = 150.0
			_hotbar_feedback_label.offset_top = -28.0
			_hotbar_feedback_label.offset_bottom = -4.0
			_hotbar_feedback_label.add_theme_font_size_override("font_size", 13)

	if src_has_carried:
		if src_slot == HotbarSlot.ITEM:
			_style_item_slot_frame(Color(0.95, 0.80, 0.46, 0.96))
			if _item_slot_label:
				_item_slot_label.text = get_item_display_name(src_carried)
				_item_slot_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
		else:
			_style_item_slot_frame(Color(0.76, 0.78, 0.82, 0.65))
			if _item_slot_label:
				_item_slot_label.text = get_item_display_name(src_carried)
				_item_slot_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90, 0.82))
	else:
		_style_item_slot_frame(Color(0.95, 0.95, 0.95, 0.88) if src_slot == HotbarSlot.ITEM else Color(0.68, 0.70, 0.75, 0.34))
		if _item_slot_label:
			_item_slot_label.text = ""


func _layout_inventory_slot(slot_sz: float, arm_len: float, arm_thick: float, font_sz: int) -> void:
	var corner_specs: Array[Rect2] = [
		Rect2(0.0, 0.0, arm_len, arm_thick),
		Rect2(0.0, 0.0, arm_thick, arm_len),
		Rect2(slot_sz - arm_len, 0.0, arm_len, arm_thick),
		Rect2(slot_sz - arm_thick, 0.0, arm_thick, arm_len),
		Rect2(0.0, slot_sz - arm_thick, arm_len, arm_thick),
		Rect2(0.0, slot_sz - arm_len, arm_thick, arm_len),
		Rect2(slot_sz - arm_len, slot_sz - arm_thick, arm_len, arm_thick),
		Rect2(slot_sz - arm_thick, slot_sz - arm_len, arm_thick, arm_len),
	]
	for idx in range(mini(_slot_corner_rects.size(), corner_specs.size())):
		var cr := _slot_corner_rects[idx]
		if is_instance_valid(cr):
			cr.position = corner_specs[idx].position
			cr.size = corner_specs[idx].size
	if _item_slot_label and is_instance_valid(_item_slot_label):
		_item_slot_label.position = Vector2(6.0, 6.0)
		_item_slot_label.size = Vector2(slot_sz - 12.0, slot_sz - 12.0)
		_item_slot_label.add_theme_font_size_override("font_size", font_sz)


func _ensure_fp_lockpick_tools() -> void:
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.80, 0.82, 0.86)
	steel_mat.metallic = 0.75
	steel_mat.roughness = 0.28
	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.14, 0.14, 0.16)
	handle_mat.roughness = 0.72

	if _lockpick_fp_tool_r == null and fp_right_arm and is_instance_valid(fp_right_arm):
		_lockpick_fp_tool_r = Node3D.new()
		_lockpick_fp_tool_r.name = "FPLockpickToolRight"
		_lockpick_fp_tool_r.position = Vector3(0.0, 0.0, -0.065)
		var grip_m := MeshInstance3D.new()
		var grip_box := BoxMesh.new()
		grip_box.size = Vector3(0.010, 0.010, 0.042)
		grip_box.material = handle_mat
		grip_m.mesh = grip_box
		grip_m.position = Vector3(0.0, 0.0, -0.015)
		var rod_m := MeshInstance3D.new()
		var rod_box := BoxMesh.new()
		rod_box.size = Vector3(0.004, 0.004, 0.075)
		rod_box.material = steel_mat
		rod_m.mesh = rod_box
		rod_m.position = Vector3(0.0, 0.0, -0.072)
		_lockpick_fp_tool_r.add_child(grip_m)
		_lockpick_fp_tool_r.add_child(rod_m)
		_lockpick_fp_tool_r.visible = false
		fp_right_arm.add_child(_lockpick_fp_tool_r)

	if _lockpick_fp_tool_l == null and fp_left_arm and is_instance_valid(fp_left_arm):
		_lockpick_fp_tool_l = Node3D.new()
		_lockpick_fp_tool_l.name = "FPLockpickToolLeft"
		_lockpick_fp_tool_l.position = Vector3(0.0, 0.0, -0.065)
		var bar_m := MeshInstance3D.new()
		var bar_box := BoxMesh.new()
		bar_box.size = Vector3(0.008, 0.006, 0.068)
		bar_box.material = steel_mat
		bar_m.mesh = bar_box
		bar_m.position = Vector3(0.0, 0.0, -0.032)
		var tip_m := MeshInstance3D.new()
		var tip_box := BoxMesh.new()
		tip_box.size = Vector3(0.005, 0.005, 0.032)
		tip_box.material = steel_mat
		tip_m.mesh = tip_box
		tip_m.position = Vector3(0.008, 0.0, -0.076)
		tip_m.rotation_degrees.y = -22.0
		_lockpick_fp_tool_l.add_child(bar_m)
		_lockpick_fp_tool_l.add_child(tip_m)
		_lockpick_fp_tool_l.visible = false
		fp_left_arm.add_child(_lockpick_fp_tool_l)


func _update_lockpick_fp_hands(delta: float) -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return
	fp_rig.visible = true
	fp_rig.position = fp_rig.position.lerp(Vector3(0.0, -0.03, 0.0), minf(1.0, delta * 10.0))
	if fp_item_container:
		fp_item_container.visible = false
	_ensure_fp_lockpick_tools()
	if _lockpick_fp_tool_r and is_instance_valid(_lockpick_fp_tool_r):
		_lockpick_fp_tool_r.visible = true
	if _lockpick_fp_tool_l and is_instance_valid(_lockpick_fp_tool_l):
		_lockpick_fp_tool_l.visible = true

	var t := Time.get_ticks_msec() * 0.001
	var jab_z := sin(t * 11.0) * 0.018 + sin(t * 4.5) * 0.010
	var jab_y := cos(t * 7.2) * 0.009
	var twist_z := sin(t * 8.6) * 8.5

	if fp_left_arm and is_instance_valid(fp_left_arm):
		fp_left_arm.visible = true
		var l_pos := Vector3(-0.085, -0.070 + sin(t * 2.8) * 0.004, -0.31)
		fp_left_arm.position = fp_left_arm.position.lerp(l_pos, minf(1.0, delta * 14.0))
		fp_left_arm.rotation_degrees = Vector3(18.0 + sin(t * 3.1) * 2.0, -24.0, -14.0 + sin(t * 3.6) * 5.0)
	if fp_right_arm and is_instance_valid(fp_right_arm):
		fp_right_arm.visible = true
		var r_pos := Vector3(0.085, -0.062 + jab_y, -0.31 - jab_z)
		fp_right_arm.position = fp_right_arm.position.lerp(r_pos, minf(1.0, delta * 16.0))
		fp_right_arm.rotation_degrees = Vector3(18.0 + sin(t * 9.5) * 5.0, 24.0 + cos(t * 6.0) * 4.0, 12.0 + twist_z)


func _update_paranoid_fp_hands(delta: float) -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return
	fp_rig.visible = true
	if fp_item_container:
		fp_item_container.visible = false
	var t := Time.get_ticks_msec() * 0.001
	var jx := sin(t * 38.0) * 0.012
	var jy := cos(t * 31.0) * 0.012
	if fp_left_arm and is_instance_valid(fp_left_arm):
		fp_left_arm.visible = true
		fp_left_arm.position = fp_left_arm.position.lerp(Vector3(-0.13 + jx, -0.02 + jy, -0.23), minf(1.0, delta * 16.0))
		fp_left_arm.rotation_degrees = Vector3(68.0 + sin(t * 29.0) * 4.5, 26.0, -28.0 + cos(t * 24.0) * 3.5)
	if fp_right_arm and is_instance_valid(fp_right_arm):
		fp_right_arm.visible = true
		fp_right_arm.position = fp_right_arm.position.lerp(Vector3(0.13 - jx, -0.02 - jy, -0.23), minf(1.0, delta * 16.0))
		fp_right_arm.rotation_degrees = Vector3(68.0 - sin(t * 27.0) * 4.5, -26.0, 28.0 - cos(t * 25.0) * 3.5)


func _ensure_scream_player() -> void:
	if _scream_player_3d and is_instance_valid(_scream_player_3d):
		return
	_scream_player_3d = AudioStreamPlayer3D.new()
	_scream_player_3d.name = "ParanoidScreamPlayer3D"
	_scream_player_3d.position = Vector3(0.0, 1.4, 0.0)
	_scream_player_3d.max_distance = 18.0
	_scream_player_3d.unit_size = 3.5
	_scream_player_3d.volume_db = -7.0
	_scream_player_3d.stream = _get_or_build_scream_wav()
	add_child(_scream_player_3d)


func _set_screaming_active(active: bool) -> void:
	if active:
		_ensure_scream_player()
		if _scream_player_3d and is_instance_valid(_scream_player_3d) and not _scream_player_3d.playing:
			_scream_player_3d.play()
	else:
		if _scream_player_3d and is_instance_valid(_scream_player_3d) and _scream_player_3d.playing:
			_scream_player_3d.stop()


static func _get_or_build_scream_wav() -> AudioStreamWAV:
	if _cached_scream_wav != null:
		return _cached_scream_wav
	var sample_rate := 16000
	var duration := 2.4
	var total_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var phase1 := 0.0
	var phase2 := 0.0
	var phase3 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 44091

	for i in range(total_samples):
		var t := float(i) / float(sample_rate)
		# Two panicked scream/gasp swells per 2.4s loop
		var cycle := fmod(t, 1.2) / 1.2
		var env := sin(cycle * PI)
		env = pow(maxf(env, 0.0), 1.35)
		var tremor := 1.0 + 0.12 * sin(t * 26.0 * TAU)
		var freq := (390.0 - 95.0 * cycle + 28.0 * sin(t * 17.0 * TAU)) * tremor

		phase1 += freq / float(sample_rate)
		phase2 += (freq * 2.02) / float(sample_rate)
		phase3 += (freq * 3.05) / float(sample_rate)

		var vocal := sin(phase1 * TAU) * 0.55 + sin(phase2 * TAU) * 0.28 + sin(phase3 * TAU) * 0.14
		var breath_noise := rng.randf_range(-0.35, 0.35)
		var sample_f := clampf((vocal * 0.68 + breath_noise * 0.32) * env * 0.52, -0.95, 0.95)
		var s16 := int(sample_f * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_samples
	wav.data = data
	_cached_scream_wav = wav
	return wav


func _start_mindscape(enemy_type: String = "pontianak") -> void:
	_cleanup_mindscape(false)
	var parent_scene := get_tree().current_scene
	if not parent_scene:
		return
	_mindscape = MINDSCAPE_REALM_SCRIPT.new()
	_mindscape.name = "LocalMindscape_%d" % get_multiplayer_authority()
	parent_scene.add_child(_mindscape)
	_mindscape.escaped_mindscape.connect(_on_mindscape_escaped)
	_mindscape.hallucination_hit.connect(_on_mindscape_hit)
	_mindscape.setup(self, enemy_type)


func _cleanup_mindscape(restore_player_cam: bool) -> void:
	if _mindscape and is_instance_valid(_mindscape):
		_mindscape.queue_free()
	_mindscape = null
	if restore_player_cam and camera_3d and is_instance_valid(camera_3d) and is_multiplayer_authority():
		camera_3d.current = true


func _on_mindscape_escaped() -> void:
	if life_state == LifeState.DOWNED and is_multiplayer_authority():
		request_revive()


func _on_mindscape_hit(penalty_seconds: float) -> void:
	if life_state != LifeState.DOWNED or not is_multiplayer_authority():
		return
	_downed_bleedout = maxf(0.0, _downed_bleedout - penalty_seconds)
	_update_life_overlay()
	if _downed_bleedout <= 0.0:
		_enter_dead_state()


func _update_pocong_gaze_lock(delta: float) -> void:
	if not is_multiplayer_authority():
		return

	var any_manifested := false
	for p_node in get_tree().get_nodes_in_group("pocong"):
		if not (p_node is Node3D) or not is_instance_valid(p_node):
			continue
		var p_m := bool(p_node.call("is_currently_manifested")) if p_node.has_method("is_currently_manifested") else (bool(p_node.get("is_active")) and bool(p_node.get("is_manifested")) and not bool(p_node.get("cutscene_controlled")))
		if p_m:
			any_manifested = true
			break
	if not is_hiding:
		_pocong_hide_immune = false
		_pocong_was_manifested = any_manifested
	else:
		if not _pocong_was_manifested:
			_pocong_hide_immune = true
		elif not any_manifested:
			_pocong_was_manifested = false
			_pocong_hide_immune = true

	if is_in_cutscene or wake_state != WakeState.AWAKE or life_state != LifeState.ALIVE or _revive_grace_timer > 0.0 or _pocong_hide_immune:
		_clear_pocong_lock()
		_pocong_stare_intensity = move_toward(_pocong_stare_intensity, 0.0, delta * 4.0)
		if camera_3d and is_instance_valid(camera_3d) and not is_under_bed_hiding() and _wardrobe_fov_blend <= 0.01:
			if is_in_cutscene or life_state != LifeState.ALIVE:
				camera_3d.fov = _base_camera_fov
			elif absf(camera_3d.fov - _base_camera_fov) >= 0.05:
				camera_3d.fov = lerpf(camera_3d.fov, _base_camera_fov, clampf(delta * POCONG_ZOOM_OUT_SPEED, 0.0, 1.0))
			else:
				camera_3d.fov = _base_camera_fov
		_update_sanity_overlay(delta)
		return

	if not camera_3d or not is_instance_valid(camera_3d):
		_clear_pocong_lock()
		_update_sanity_overlay(delta)
		return

	var cam_pos := camera_3d.global_position
	var cam_fwd := -camera_3d.global_transform.basis.z.normalized()
	var my_pid := name.to_int()
	if my_pid <= 0:
		my_pid = get_multiplayer_authority()
	if my_pid <= 0:
		my_pid = 1

	var locked_poc: Node3D = null
	var locked_face_pos := Vector3.ZERO
	var locked_dist: float = 0.0
	var best_dot := -2.0

	var is_mob: bool = _is_mobile_profile()
	_pocong_resist_timer = maxf(0.0, _pocong_resist_timer - delta)
	var exit_dot: float = POCONG_EXIT_DOT_MOBILE if is_mob else POCONG_EXIT_DOT

	for node in get_tree().get_nodes_in_group("pocong"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var poc := node as Node3D
		var manifested := bool(poc.call("is_currently_manifested")) if poc.has_method("is_currently_manifested") else (bool(poc.get("is_active")) and bool(poc.get("is_manifested")) and not bool(poc.get("cutscene_controlled")))
		if not manifested:
			continue

		var face_pos: Vector3 = poc.call("get_face_world_position") if poc.has_method("get_face_world_position") else (poc.global_position + Vector3(0.0, 1.48, 0.0))
		var to_face := face_pos - cam_pos
		var dist := to_face.length()
		if dist > POCONG_LOCK_MAX_DIST or dist < 0.05:
			continue

		var dot_val := cam_fwd.dot(to_face / dist)
		var threshold := exit_dot if (_pocong_locked and _pocong_locked_node == poc) else POCONG_ENTER_DOT
		if dot_val >= threshold and _has_pocong_los(cam_pos, face_pos, poc):
			if dot_val > best_dot:
				best_dot = dot_val
				locked_poc = poc
				locked_face_pos = face_pos
				locked_dist = dist

	if locked_poc:
		var switched := _pocong_locked and _pocong_locked_node != locked_poc
		if switched and is_instance_valid(_pocong_locked_node) and _pocong_locked_node.has_method("report_player_staring"):
			_send_pocong_stare_report(_pocong_locked_node, my_pid, false)

		if not _pocong_locked or switched:
			_pocong_locked = true
			_pocong_locked_node = locked_poc
			_pocong_report_accum = 0.0
			_send_pocong_stare_report(locked_poc, my_pid, true)
		else:
			_pocong_report_accum += delta
			if _pocong_report_accum >= 0.40:
				_pocong_report_accum = 0.0
				_send_pocong_stare_report(locked_poc, my_pid, true)

		# Camera magnet pull toward the Pocong's face (noticeable lock, lightened on mobile & while turning away)
		if free_looking and nek:
			free_looking = false
			nek.rotation.y = lerp_angle(nek.rotation.y, 0.0, clampf(delta * 16.0, 0.0, 1.0))

		var resist_scale: float = (0.14 if is_mob else 0.18) if _pocong_resist_timer > 0.0 else 1.0
		var yaw_gain: float = 4.6 if is_mob else 7.5
		var pitch_gain: float = 4.0 if is_mob else 6.8
		var max_yaw_deg: float = 115.0 if is_mob else 180.0
		var max_pitch_deg: float = 95.0 if is_mob else 150.0

		var horiz := Vector3(locked_face_pos.x - global_position.x, 0.0, locked_face_pos.z - global_position.z)
		if horiz.length_squared() > 0.002:
			var target_yaw := atan2(-horiz.x, -horiz.z)
			var yaw_diff := wrapf(target_yaw - rotation.y, -PI, PI)
			var max_yaw_step := deg_to_rad(max_yaw_deg) * resist_scale * delta
			rotation.y += clampf(yaw_diff * clampf(delta * yaw_gain * resist_scale, 0.0, 1.0), -max_yaw_step, max_yaw_step)

		if head:
			var head_to_face := locked_face_pos - head.global_position
			var horiz_len := maxf(Vector2(head_to_face.x, head_to_face.z).length(), 0.001)
			var target_pitch := clampf(atan2(head_to_face.y, horiz_len), deg_to_rad(-80.0), deg_to_rad(80.0))
			var pitch_diff := target_pitch - head.rotation.x
			var max_pitch_step := deg_to_rad(max_pitch_deg) * resist_scale * delta
			head.rotation.x = clampf(head.rotation.x + clampf(pitch_diff * clampf(delta * pitch_gain * resist_scale, 0.0, 1.0), -max_pitch_step, max_pitch_step), deg_to_rad(-89.0), deg_to_rad(89.0))

		_pocong_stare_intensity = move_toward(_pocong_stare_intensity, 1.0, delta * 6.0)
		var dist_t: float = clampf((locked_dist - 7.0) / 11.0, 0.0, 1.0)
		var target_fov: float = minf(_base_camera_fov, lerpf(POCONG_ZOOM_FOV_NEAR, POCONG_ZOOM_FOV_FAR, dist_t))
		camera_3d.fov = lerpf(camera_3d.fov, target_fov, clampf(delta * POCONG_ZOOM_IN_SPEED, 0.0, 1.0))
		if eyes:
			eyes.rotation.z = sin(_sanity_anim_t * 34.0) * 0.032 * _pocong_stare_intensity

		_set_dread_audio_active(true)
		sanity = maxf(0.0, sanity - POCONG_SANITY_DRAIN_RATE * delta)
		_update_sanity_overlay(delta)

		if sanity <= 0.0:
			_clear_pocong_lock()
			_pocong_stare_intensity = 0.0
			receive_caught_by_pocong()
	else:
		if _pocong_locked:
			_clear_pocong_lock()
		if absf(camera_3d.fov - _base_camera_fov) >= 0.05:
			camera_3d.fov = lerpf(camera_3d.fov, _base_camera_fov, clampf(delta * POCONG_ZOOM_OUT_SPEED, 0.0, 1.0))
		else:
			camera_3d.fov = _base_camera_fov
		if eyes and absf(eyes.rotation.z) > 0.0005:
			eyes.rotation.z = lerpf(eyes.rotation.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_pocong_stare_intensity = move_toward(_pocong_stare_intensity, 0.0, delta * 3.5)
		_set_dread_audio_active(false)
		_update_sanity_overlay(delta)


func _clear_pocong_lock() -> void:
	if _pocong_locked and _pocong_locked_node and is_instance_valid(_pocong_locked_node):
		var my_pid := name.to_int()
		if my_pid <= 0:
			my_pid = get_multiplayer_authority()
		if my_pid <= 0:
			my_pid = 1
		_send_pocong_stare_report(_pocong_locked_node, my_pid, false)
	_pocong_locked = false
	_pocong_locked_node = null
	_pocong_report_accum = 0.0
	_pocong_resist_timer = 0.0
	_set_dread_audio_active(false)


func _send_pocong_stare_report(poc: Node3D, my_pid: int, staring: bool) -> void:
	if not poc or not is_instance_valid(poc) or not poc.has_method("report_player_staring"):
		return
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and not is_multiplayer_authority():
		return
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and not multiplayer.is_server():
		poc.report_player_staring.rpc_id(1, my_pid, staring)
	else:
		poc.report_player_staring(my_pid, staring)


func _has_pocong_los(from_pos: Vector3, to_pos: Vector3, poc: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	query.exclude = [self, poc]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var hit_pos: Vector3 = hit.get("position", from_pos)
	return hit_pos.distance_to(to_pos) < 0.45


func _ensure_sanity_overlay() -> void:
	if _sanity_overlay_layer and is_instance_valid(_sanity_overlay_layer):
		return
	var shader_code := """shader_type canvas_item;
uniform float sanity_loss : hint_range(0.0, 1.0) = 0.0;
uniform float stare_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_time = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	vec2 ellip = vec2(centered.x * 1.15, centered.y * 1.05);
	float dist = length(ellip);
	vec2 rdir = normalize(centered + vec2(0.0001));

	float n1 = vnoise(UV * 7.5 + vec2(0.0, pulse_time * 0.07));
	float n2 = vnoise(UV * 19.0 - vec2(pulse_time * 0.05, 0.0));
	float vein_n = vnoise(rdir * 4.2 + vec2(dist * 7.5 - pulse_time * 0.14, n1 * 1.6));
	float splatter = n1 * 0.48 + n2 * 0.28 + vein_n * 0.34;

	float hb = 0.5 + 0.5 * sin(pulse_time * mix(4.2, 11.5, max(sanity_loss, stare_intensity)));
	float creep = clamp(sanity_loss * 0.88 + stare_intensity * 0.32, 0.0, 1.0);
	float inner_clear = mix(0.66, 0.24, pow(creep, 0.85));
	float edge_mask = smoothstep(inner_clear - 0.22, inner_clear + 0.26, dist + (splatter - 0.48) * 0.22);

	float drop_mask = smoothstep(0.62 - sanity_loss * 0.24, 0.90, splatter + (dist - 0.36) * 0.85);
	float alpha = clamp((edge_mask * 0.72 + drop_mask * 0.40 * creep) * (0.72 + 0.28 * hb) * smoothstep(0.01, 0.14, creep), 0.0, 0.88);

	vec3 fresh_blood = vec3(0.56, 0.02, 0.02);
	vec3 dark_clot = vec3(0.16, 0.01, 0.015);
	vec3 col = mix(dark_clot, fresh_blood, clamp(hb * 0.45 + stare_intensity * 0.55, 0.0, 1.0));
	COLOR = vec4(col, alpha);
}
"""
	var sh := Shader.new()
	sh.code = shader_code
	_sanity_overlay_mat = ShaderMaterial.new()
	_sanity_overlay_mat.shader = sh

	_sanity_overlay_layer = CanvasLayer.new()
	_sanity_overlay_layer.name = "SanityBloodOverlay"
	_sanity_overlay_layer.layer = 18

	_sanity_overlay_rect = ColorRect.new()
	_sanity_overlay_rect.name = "BloodVignette"
	_sanity_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sanity_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sanity_overlay_rect.material = _sanity_overlay_mat
	_sanity_overlay_rect.visible = false
	_sanity_overlay_layer.add_child(_sanity_overlay_rect)
	add_child(_sanity_overlay_layer)


func _publish_sync_transforms() -> void:
	if not is_multiplayer_authority():
		return
	_sync_pos = position
	_sync_rot_y = rotation.y
	_sync_nek_y = nek.rotation.y if nek else 0.0
	_sync_head_x = head.rotation.x if head else 0.0


func _maybe_sync_vitals(_delta: float, force: bool = false) -> void:
	if not force or not is_multiplayer_authority():
		return
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	_sync_vitals.rpc(sanity, _pocong_stare_intensity, flashlight_battery)


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_vitals(s: float, stare: float, batt: float) -> void:
	sanity = clampf(s, 0.0, MAX_SANITY)
	_pocong_stare_intensity = clampf(stare, 0.0, 1.0)
	flashlight_battery = clampf(batt, 0.0, 100.0)


func _update_sanity_overlay(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_sanity_anim_t += delta
	var view_sanity := MAX_SANITY
	var view_stare := 0.0
	if life_state == LifeState.ALIVE:
		view_sanity = sanity
		view_stare = _pocong_stare_intensity
	elif life_state == LifeState.DEAD:
		if _spectate_target and is_instance_valid(_spectate_target) and int(_spectate_target.get("life_state")) == LifeState.ALIVE:
			view_sanity = float(_spectate_target.get("sanity"))
			view_stare = float(_spectate_target.get("_pocong_stare_intensity"))

	var sanity_loss := clampf(1.0 - (view_sanity / MAX_SANITY), 0.0, 1.0)
	if sanity_loss <= 0.005 and view_stare <= 0.01:
		if _sanity_overlay_rect and is_instance_valid(_sanity_overlay_rect):
			_sanity_overlay_rect.visible = false
		return

	_ensure_sanity_overlay()
	if _sanity_overlay_rect and is_instance_valid(_sanity_overlay_rect):
		_sanity_overlay_rect.visible = true
	if _sanity_overlay_mat:
		_sanity_overlay_mat.set_shader_parameter("sanity_loss", sanity_loss)
		_sanity_overlay_mat.set_shader_parameter("stare_intensity", view_stare)
		_sanity_overlay_mat.set_shader_parameter("pulse_time", _sanity_anim_t)


func _set_dread_audio_active(active: bool) -> void:
	if active:
		if not _sanity_dread_player or not is_instance_valid(_sanity_dread_player):
			_sanity_dread_player = AudioStreamPlayer.new()
			_sanity_dread_player.name = "PocongDreadAudio"
			_sanity_dread_player.stream = _get_or_build_pocong_dread_wav()
			_sanity_dread_player.volume_db = -8.0
			add_child(_sanity_dread_player)
		if not _sanity_dread_player.playing:
			_sanity_dread_player.play()
		var loss := clampf(1.0 - (sanity / MAX_SANITY), 0.0, 1.0)
		_sanity_dread_player.volume_db = lerpf(-11.0, -2.5, maxf(loss, _pocong_stare_intensity * 0.5))
		_sanity_dread_player.pitch_scale = lerpf(0.95, 1.24, loss)
	else:
		if _sanity_dread_player and is_instance_valid(_sanity_dread_player) and _sanity_dread_player.playing:
			_sanity_dread_player.stop()


static func _get_or_build_pocong_dread_wav() -> AudioStreamWAV:
	if _cached_pocong_dread_wav != null:
		return _cached_pocong_dread_wav
	var sample_rate := 16000
	var duration := 1.6
	var total := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77319
	for i in range(total):
		var t := float(i) / float(sample_rate)
		var sub := sin(t * TAU * 44.0) * 0.42 + sin(t * TAU * 66.5) * 0.25
		var ring := sin(t * TAU * (215.0 + 18.0 * sin(t * TAU * 3.5))) * 0.22
		var hiss := rng.randf_range(-0.18, 0.18)
		var s := clampf((sub + ring + hiss) * 0.55, -0.92, 0.92)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	wav.data = data
	_cached_pocong_dread_wav = wav
	return wav


func _process_flashlight_power(delta: float) -> void:
	# Flashlight remote sync & battery processing (stowed flashlight in Slot 2 does not drain)
	if not (is_flashlight_slot_active() and flashlight_is_on):
		return
	if is_multiplayer_authority():
		if flashlight_mode in ["normal", "uv", "lantern"]:
			flashlight_battery = 100.0
			flashlight_energy = 1.3 if flashlight_mode == "uv" else 2.0
			_apply_flashlight_energy(flashlight_energy)
		elif flashlight_mode in ["crank", "battery"]:
			var drain_speed := crank_battery_drain_speed if flashlight_mode == "crank" else battery_drain_speed
			flashlight_battery = max(0.0, flashlight_battery - drain_speed * delta)
			if flashlight_battery > 20.0:
				flashlight_energy = 2.0
			elif flashlight_battery > 0.0:
				var ratio := flashlight_battery / 20.0
				flashlight_energy = lerp(0.4, 1.8, ratio) * randf_range(0.85, 1.0)
			else:
				flashlight_energy = 0.15
			_apply_flashlight_energy(flashlight_energy)
	else:
		_apply_flashlight_energy(flashlight_energy)

	# Raycast to stop volumetric beam at walls, doors, obstacles, and other players
	if beam_mesh and beam_mesh.visible:
		var target_dist: float = 8.0
		if beam_ray_cast:
			beam_ray_cast.force_raycast_update()
			if beam_ray_cast.is_colliding():
				var hit_pt: Vector3 = beam_ray_cast.get_collision_point()
				target_dist = clampf(flashlight.global_position.distance_to(hit_pt), 0.05, 8.0)

		if beam_mesh.material_override:
			var mat := beam_mesh.material_override as ShaderMaterial
			if mat:
				var cur_max: float = mat.get_shader_parameter("max_beam_dist") if mat.get_shader_parameter("max_beam_dist") != null else 8.0
				var next_max: float = target_dist if target_dist < cur_max else lerpf(cur_max, target_dist, delta * 18.0)
				mat.set_shader_parameter("max_beam_dist", next_max)


func _update_manual_wardrobe_state(delta: float) -> void:
	var found_spot: Node3D = null
	if is_inside_tree():
		for hs in get_tree().get_nodes_in_group("hiding_spots"):
			if is_instance_valid(hs) and hs.has_method("is_world_point_inside_wardrobe"):
				if bool(hs.is_world_point_inside_wardrobe(global_position)):
					found_spot = hs as Node3D
					break
	_inside_wardrobe_spot = found_spot
	var closed_inside := (found_spot != null) and found_spot.has_method("is_wardrobe_closed") and bool(found_spot.is_wardrobe_closed())
	if is_multiplayer_authority():
		if closed_inside:
			is_hiding = true
			hide_mode = 1
			hiding_spot = found_spot
			_wardrobe_fov_blend = move_toward(_wardrobe_fov_blend, 1.0, delta * 3.5)
			if camera_3d and is_instance_valid(camera_3d):
				camera_3d.fov = lerpf(_base_camera_fov, _base_camera_fov - 4.0, _wardrobe_fov_blend)
			_update_hiding_immersion(delta)
		else:
			is_hiding = false
			hide_mode = 0
			hiding_spot = null
			if _wardrobe_fov_blend > 0.0:
				_wardrobe_fov_blend = move_toward(_wardrobe_fov_blend, 0.0, delta * 4.5)
				if camera_3d and is_instance_valid(camera_3d) and not _pocong_locked:
					camera_3d.fov = lerpf(_base_camera_fov, _base_camera_fov - 4.0, _wardrobe_fov_blend)
				_set_hide_vignette_amount(_wardrobe_fov_blend)
	else:
		if found_spot == null and hide_mode == 1 and is_inside_tree():
			var best_d := 1.6
			for hs in get_tree().get_nodes_in_group("hiding_spots"):
				if is_instance_valid(hs) and hs is Node3D and hs.get("spot_kind") == 0:
					var d := global_position.distance_to((hs as Node3D).global_position)
					if d < best_d:
						best_d = d
						found_spot = hs as Node3D
		var spot_closed := (found_spot != null) and found_spot.has_method("is_wardrobe_closed") and bool(found_spot.is_wardrobe_closed())
		if hide_mode == 2:
			is_hiding = true
		elif hide_mode == 3:
			is_hiding = false
		elif found_spot != null:
			is_hiding = spot_closed
			hiding_spot = found_spot if spot_closed else null
		else:
			is_hiding = false
			hiding_spot = null


func _update_bed_crawl_fp_hands(u: float, is_crawling: bool, is_entering: bool) -> void:
	if not is_multiplayer_authority() or not fp_rig or not is_instance_valid(fp_rig):
		return
	fp_rig.visible = true
	if fp_item_container and is_instance_valid(fp_item_container):
		fp_item_container.visible = false
	if not is_crawling:
		var brace_y := lerpf(-0.46, -0.30, u) if is_entering else lerpf(-0.30, -0.46, u)
		var brace_z := lerpf(-0.22, -0.40, u) if is_entering else lerpf(-0.40, -0.22, u)
		if fp_left_arm and is_instance_valid(fp_left_arm):
			fp_left_arm.visible = true
			fp_left_arm.position = Vector3(-0.24, brace_y, brace_z)
			fp_left_arm.rotation_degrees = Vector3(24.0, 12.0, -8.0)
		if fp_right_arm and is_instance_valid(fp_right_arm):
			fp_right_arm.visible = true
			fp_right_arm.position = Vector3(0.24, brace_y, brace_z)
			fp_right_arm.rotation_degrees = Vector3(24.0, -12.0, 8.0)
	else:
		var stroke := sin(u * TAU)
		var l_z := -0.34 - stroke * 0.12
		var r_z := -0.34 + stroke * 0.12
		var l_y := -0.28 + maxf(0.0, stroke) * 0.04
		var r_y := -0.28 + maxf(0.0, -stroke) * 0.04
		if fp_left_arm and is_instance_valid(fp_left_arm):
			fp_left_arm.visible = true
			fp_left_arm.position = Vector3(-0.23, l_y, l_z)
			fp_left_arm.rotation_degrees = Vector3(14.0 - stroke * 8.0, 10.0, -6.0)
		if fp_right_arm and is_instance_valid(fp_right_arm):
			fp_right_arm.visible = true
			fp_right_arm.position = Vector3(0.23, r_y, r_z)
			fp_right_arm.rotation_degrees = Vector3(14.0 + stroke * 8.0, -10.0, 6.0)


func _process_hiding_state(delta: float) -> void:
	rotation.x = 0.0
	rotation.z = 0.0
	velocity = Vector3.ZERO
	noise_level = clampf(noise_impulse, 0.0, 1.0)
	if noise_impulse > 0.0:
		noise_impulse = move_toward(noise_impulse, 0.0, delta * 1.6)
	_process_flashlight_power(delta)
	_process_voice_chat(delta)
	_maybe_sync_vitals(delta)
	_update_flashlight_hud(delta)
	_update_noise_hud(delta)

	var is_auth := is_multiplayer_authority()
	var is_touch_ui := _is_mobile_profile()

	if _hide_state == HideState.ENTERING:
		_hide_transition_t = minf(1.0, _hide_transition_t + delta / HIDE_ENTER_DURATION)
		var lean_pos := _hide_start_pos.lerp(_hide_target_pos, 0.15)
		if is_auth:
			if _hide_transition_t < 0.40:
				var u := clampf(_hide_transition_t / 0.40, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				global_position = _hide_start_pos.lerp(lean_pos, s)
				rotation.y = lerp_angle(_hide_start_yaw, _hide_target_yaw, s * 0.45)
				if head:
					head.position.y = lerpf(_hide_start_head_y, _hide_target_head_y + 0.04, s)
					head.rotation.x = lerpf(0.0, deg_to_rad(-12.0), s)
				if eyes:
					eyes.rotation.z = sin(u * PI) * deg_to_rad(-3.5)
				_set_hide_vignette_amount(s * 0.35)
				_update_bed_crawl_fp_hands(u, false, true)
			else:
				var u := clampf((_hide_transition_t - 0.40) / 0.60, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				global_position = lean_pos.lerp(_hide_target_pos, s)
				rotation.y = lerp_angle(lerp_angle(_hide_start_yaw, _hide_target_yaw, 0.45), _hide_target_yaw, s)
				if nek:
					nek.rotation.y = lerp_angle(nek.rotation.y, 0.0, s)
				if head:
					head.position.y = lerpf(_hide_target_head_y + 0.04, _hide_target_head_y, s) + sin(u * TAU) * 0.022
					head.rotation.x = lerpf(deg_to_rad(-12.0), 0.0, s)
				if eyes:
					eyes.rotation.z = sin(u * TAU) * deg_to_rad(5.0)
				if camera_3d and is_instance_valid(camera_3d):
					camera_3d.fov = lerpf(_base_camera_fov, _base_camera_fov - 6.0, s)
				_set_hide_vignette_amount(lerpf(0.35, 1.0, s))
				_update_bed_crawl_fp_hands(u, true, true)
		if _hide_transition_t >= 1.0:
			_hide_state = HideState.HIDING
			is_hiding = true
			hide_mode = 2
			if is_auth:
				global_position = _hide_target_pos
				rotation.y = _hide_target_yaw
				if head:
					head.position.y = _hide_target_head_y
					head.rotation.x = 0.0
				if eyes:
					eyes.rotation.z = 0.0
				if camera_3d and is_instance_valid(camera_3d):
					camera_3d.fov = _base_camera_fov - 6.0
				if fp_rig and is_instance_valid(fp_rig):
					fp_rig.visible = false
				_set_hide_vignette_amount(1.0)

	elif _hide_state == HideState.HIDING:
		if is_auth:
			global_position = _hide_target_pos
			if head:
				head.position.y = _hide_target_head_y
			_update_hiding_immersion(delta)

	elif _hide_state == HideState.EXITING:
		_hide_transition_t = minf(1.0, _hide_transition_t + delta / HIDE_EXIT_DURATION)
		var out_edge := _hide_start_pos.lerp(_hide_exit_pos, 0.86)
		if is_auth:
			if _hide_transition_t < 0.58:
				var u := clampf(_hide_transition_t / 0.58, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				global_position = _hide_start_pos.lerp(out_edge, s)
				if head:
					head.position.y = _hide_start_head_y + sin(u * TAU) * 0.020
				if eyes:
					eyes.rotation.z = -sin(u * TAU) * deg_to_rad(4.5)
				_set_hide_vignette_amount(lerpf(1.0, 0.35, s))
				_update_bed_crawl_fp_hands(u, true, false)
			else:
				var u := clampf((_hide_transition_t - 0.58) / 0.42, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				global_position = out_edge.lerp(_hide_exit_pos, s)
				if head:
					head.position.y = lerpf(_hide_start_head_y, 0.0, s)
				if eyes:
					eyes.rotation.z = lerpf(eyes.rotation.z, 0.0, s)
				if camera_3d and is_instance_valid(camera_3d):
					camera_3d.fov = lerpf(_base_camera_fov - 6.0, _base_camera_fov, s)
				_set_hide_vignette_amount(lerpf(0.35, 0.0, s))
				_update_bed_crawl_fp_hands(u, false, false)
		if _hide_transition_t >= 1.0:
			if is_auth:
				global_position = _hide_exit_pos
				if head:
					head.position.y = 0.0
				if eyes:
					eyes.rotation.z = 0.0
				if camera_3d and is_instance_valid(camera_3d):
					camera_3d.fov = _base_camera_fov
				_set_hide_vignette_amount(0.0)
				_restore_interact_prompt_layout()
			hiding_spot = null
			is_hiding = false
			hide_mode = 0
			_hide_state = HideState.NONE
			_hide_transition_t = 0.0
			_hide_exit_pos = Vector3.ZERO
			_pre_hide_pos = Vector3.ZERO
			if standing_collision_shape:
				standing_collision_shape.disabled = false
			if crouching_collision_shape:
				crouching_collision_shape.disabled = true
			if fp_item_container and is_instance_valid(fp_item_container):
				fp_item_container.visible = true
			if fp_rig and is_instance_valid(fp_rig) and not is_in_cutscene and life_state == LifeState.ALIVE:
				fp_rig.visible = is_auth
				_update_fp_item_model()
			if is_auth and mobile_controls and mobile_controls.has_method("_check_platform_visibility"):
				mobile_controls._check_platform_visibility()

	_publish_sync_transforms()

	if is_auth:
		var show_exit := (_hide_state == HideState.HIDING)
		var exit_txt := "Crawl Out"
		if is_touch_ui and mobile_controls:
			mobile_controls.set_drop_visible(false)
			if mobile_controls.has_method("set_use_item_visible"):
				mobile_controls.set_use_item_visible(false, "USE")
			mobile_controls.set_interact_visible(show_exit, exit_txt)
		if crosshair_ring:
			crosshair_ring.visible = false
		if crosshair_dot:
			crosshair_dot.visible = false
		set_action_progress(false, 0.0)
		if interact_prompt_label:
			if show_exit:
				interact_prompt_label.anchor_left = 0.14 if is_touch_ui else 0.20
				interact_prompt_label.anchor_right = 0.86 if is_touch_ui else 0.80
				interact_prompt_label.anchor_top = 0.78 if is_touch_ui else 0.80
				interact_prompt_label.anchor_bottom = 0.88 if is_touch_ui else 0.88
				interact_prompt_label.add_theme_font_size_override("font_size", 25 if is_touch_ui else 14)
				interact_prompt_label.add_theme_constant_override("outline_size", 5 if is_touch_ui else 4)
				interact_prompt_label.text = exit_txt if is_touch_ui else ("[E] " + exit_txt)
				interact_prompt_label.visible = true
			else:
				interact_prompt_label.visible = false


func _update_hiding_immersion(delta: float) -> void:
	var nearest_dist := INF
	for node in get_tree().get_nodes_in_group("pontianak"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node.get("is_active") == false:
			continue
		nearest_dist = minf(nearest_dist, global_position.distance_to((node as Node3D).global_position))

	var danger := clampf(1.0 - (nearest_dist / 14.0), 0.0, 1.0)
	var pulse := 0.0
	if danger > 0.05:
		_hide_heartbeat_timer -= delta
		var interval := lerpf(1.05, 0.42, danger)
		if _hide_heartbeat_timer <= 0.0:
			_hide_heartbeat_timer = interval
			_play_hide_heartbeat(danger)
		pulse = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * lerpf(4.0, 11.0, danger))
	else:
		_hide_heartbeat_timer = minf(_hide_heartbeat_timer, 0.25)

	_set_hide_vignette_amount(1.0 + danger * 0.35 * pulse)


func _restore_interact_prompt_layout() -> void:
	if not interact_prompt_label or not is_instance_valid(interact_prompt_label):
		return
	var is_mob := _is_mobile_profile()
	interact_prompt_label.anchor_left = 0.14 if is_mob else 0.20
	interact_prompt_label.anchor_right = 0.86 if is_mob else 0.80
	interact_prompt_label.anchor_top = 0.54 if is_mob else 0.55
	interact_prompt_label.anchor_bottom = 0.65 if is_mob else 0.63
	interact_prompt_label.visible = false


func _ensure_hide_vignette() -> void:
	if _hide_vignette_layer and is_instance_valid(_hide_vignette_layer):
		return
	var shader_code := """shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float ellip = length(vec2(p.x * 1.18, p.y * 1.08));
	float mask = smoothstep(0.24, 0.72, ellip);
	float alpha = clamp(mask * 0.86 * strength, 0.0, 0.92);
	COLOR = vec4(0.01, 0.01, 0.015, alpha);
}
"""
	var sh := Shader.new()
	sh.code = shader_code
	_hide_vignette_mat = ShaderMaterial.new()
	_hide_vignette_mat.shader = sh

	_hide_vignette_layer = CanvasLayer.new()
	_hide_vignette_layer.name = "HideVignetteOverlay"
	_hide_vignette_layer.layer = 16

	_hide_vignette_rect = ColorRect.new()
	_hide_vignette_rect.name = "HideVignette"
	_hide_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hide_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_vignette_rect.material = _hide_vignette_mat
	_hide_vignette_rect.visible = false
	_hide_vignette_layer.add_child(_hide_vignette_rect)
	add_child(_hide_vignette_layer)


func _set_hide_vignette_amount(amount: float) -> void:
	if amount <= 0.01:
		if _hide_vignette_rect and is_instance_valid(_hide_vignette_rect):
			_hide_vignette_rect.visible = false
		return
	_ensure_hide_vignette()
	if _hide_vignette_rect and is_instance_valid(_hide_vignette_rect):
		_hide_vignette_rect.visible = true
	if _hide_vignette_mat:
		_hide_vignette_mat.set_shader_parameter("strength", clampf(amount, 0.0, 1.4))


func _play_hide_heartbeat(danger: float) -> void:
	if not _hide_heartbeat_player or not is_instance_valid(_hide_heartbeat_player):
		_hide_heartbeat_player = AudioStreamPlayer.new()
		_hide_heartbeat_player.name = "HideHeartbeatAudio"
		_hide_heartbeat_player.stream = _get_or_build_heartbeat_wav()
		add_child(_hide_heartbeat_player)
	_hide_heartbeat_player.volume_db = lerpf(-16.0, -3.5, danger)
	_hide_heartbeat_player.pitch_scale = lerpf(0.92, 1.16, danger)
	_hide_heartbeat_player.play()


static func _get_or_build_heartbeat_wav() -> AudioStreamWAV:
	if _cached_heartbeat_wav != null:
		return _cached_heartbeat_wav
	var rate := 16000
	var dur := 0.34
	var total := int(float(rate) * dur)
	var data := PackedByteArray()
	data.resize(total * 2)
	for i: int in range(total):
		var t := float(i) / float(rate)
		var lub := sin(TAU * 48.0 * t) * exp(-t * 28.0) * 0.72
		var dt2 := maxf(0.0, t - 0.14)
		var dub := (sin(TAU * 42.0 * dt2) * exp(-dt2 * 30.0) * 0.52) if t >= 0.14 else 0.0
		var s := clampf(lub + dub, -0.92, 0.92)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	_cached_heartbeat_wav = wav
	return wav


func _update_cosmetic_reactivity(delta: float, move_speed: float) -> void:
	if not retro_skeleton or not is_instance_valid(retro_skeleton) or not retro_skeleton.has_method("update_cosmetic_reactivity"):
		return
	var beam_hit := 0.0
	var uv_hit := 0.0
	var target_pos: Vector3 = global_position + Vector3(0.0, 0.85 if crouching else 1.22, 0.0)
	var world_3d: World3D = get_world_3d()
	var space := world_3d.direct_space_state if world_3d else null

	for other in get_tree().get_nodes_in_group("players"):
		if other == self or not (other is Node3D) or not is_instance_valid(other):
			continue
		if not bool(other.get("flashlight_is_on")) or not bool(other.get("flashlight_enabled_by_host")) or float(other.get("flashlight_energy")) <= 0.05:
			continue
		var other_mode: String = str(other.get("flashlight_mode"))
		var hit_strength := 0.0
		var src_pos := (other as Node3D).global_position + Vector3(0.0, 1.35, 0.0)
		if other_mode == "lantern":
			var l_node = other.get("lantern_light")
			if l_node is OmniLight3D and is_instance_valid(l_node):
				src_pos = (l_node as OmniLight3D).global_position
				var l_range := (l_node as OmniLight3D).omni_range
				var d := src_pos.distance_to(target_pos)
				if d <= l_range:
					hit_strength = clampf(1.0 - (d / maxf(l_range, 0.1)), 0.0, 1.0) * 0.65
		else:
			var spot = other.get("flashlight")
			if spot is SpotLight3D and is_instance_valid(spot):
				var sp := spot as SpotLight3D
				src_pos = sp.global_position
				var d := src_pos.distance_to(target_pos)
				if d <= sp.spot_range and d > 0.05:
					var fwd := -sp.global_basis.z
					var to_target := (target_pos - src_pos).normalized()
					var angle_deg := rad_to_deg(acos(clampf(fwd.dot(to_target), -1.0, 1.0)))
					var cone := maxf(sp.spot_angle * 1.08, 1.0)
					if angle_deg <= cone:
						var dist_f := clampf(1.0 - (d / maxf(sp.spot_range, 0.1)), 0.0, 1.0)
						var cone_f := clampf(1.0 - (angle_deg / cone) * 0.55, 0.15, 1.0)
						hit_strength = dist_f * cone_f
		if hit_strength > 0.01 and space:
			var q := PhysicsRayQueryParameters3D.create(src_pos, target_pos)
			q.collision_mask = 1
			var excl: Array[RID] = [get_rid()]
			if other is CollisionObject3D:
				excl.append((other as CollisionObject3D).get_rid())
			q.exclude = excl
			if not space.intersect_ray(q).is_empty():
				hit_strength = 0.0
		if hit_strength > 0.01:
			if other_mode == "uv":
				uv_hit = maxf(uv_hit, hit_strength)
			else:
				beam_hit = maxf(beam_hit, hit_strength)

	var ambient_charge := 0.0
	if flashlight_mode == "lantern" and flashlight_is_on and flashlight_enabled_by_host and flashlight_energy > 0.05:
		ambient_charge = maxf(ambient_charge, 0.28)
	if global_position.y >= -0.5 and (global_position.z < -26.0 or absf(global_position.x) > 46.0):
		ambient_charge = maxf(ambient_charge, 0.35)

	var nearest_ghost_dist := INF
	var chased_any := is_chased_by_pontianak
	for grp in ["pontianak", "pocong"]:
		for gn in get_tree().get_nodes_in_group(grp):
			if not (gn is Node3D) or not is_instance_valid(gn):
				continue
			if gn.get("is_active") == false or not (gn as Node3D).visible:
				continue
			nearest_ghost_dist = minf(nearest_ghost_dist, global_position.distance_to((gn as Node3D).global_position))
	var ghost_proximity := clampf(1.0 - (nearest_ghost_dist / 16.0), 0.0, 1.0)

	if not is_multiplayer_authority():
		if remote_talking_timer <= 0.05:
			_cosmetic_voip_level = maxf(0.0, _cosmetic_voip_level - delta * 4.5)
	var is_hiding_now := hide_mode != 0
	var sanity_ratio := clampf(sanity / 100.0, 0.0, 1.0)

	retro_skeleton.update_cosmetic_reactivity(
		delta,
		beam_hit,
		uv_hit,
		ambient_charge,
		sanity_ratio,
		ghost_proximity,
		chased_any,
		is_hiding_now,
		life_state == LifeState.DOWNED,
		move_speed,
		crouching,
		_cosmetic_voip_level
	)
