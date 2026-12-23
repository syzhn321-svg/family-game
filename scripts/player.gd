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
var _shadow_layer_slot: int = -1
var _shadow_layer_bit: int = 1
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

const PLAYER_HUD_SCRIPT := preload("res://scripts/player/player_hud.gd")
const PLAYER_FLASHLIGHT_SCRIPT := preload("res://scripts/player/player_flashlight.gd")
const PLAYER_HIDING_SCRIPT := preload("res://scripts/player/player_hiding.gd")
const PLAYER_PARANOIA_SCRIPT := preload("res://scripts/player/player_paranoia.gd")
const PLAYER_SPECTATE_SCRIPT := preload("res://scripts/player/player_spectate.gd")
const PLAYER_AUDIO_SCRIPT := preload("res://scripts/player/player_audio.gd")

var _hud_ctrl = null
var _flash_ctrl = null
var _hide_ctrl = null
var _paranoia_ctrl = null
var _spectate_ctrl = null
var _audio_ctrl = null

# --- Flashlight HUD Nodes ---
@onready var flashlight_hud: CanvasLayer = $FlashlightHUD
var _hud_size_preset: String = "Normal"

const VOIP_TRANSMITTER_SCRIPT := preload("res://scripts/voip_transmitter.gd")
const TWOVOIP_SPEAKER_SCENE: PackedScene = preload("res://addons/twovoip/voiphelper/two_voip_speaker.tscn")

enum VoiceMode { PUSH_TO_TALK, OPEN_MIC, ALWAYS_ON }
var voice_mode: VoiceMode = VoiceMode.OPEN_MIC
var is_mic_muted: bool = false
var voice_transmitter: VoipTransmitter = null
var voice_speaker: Node = null

# --- Mobile Touch Input State ---
var touch_move_vector: Vector2 = Vector2.ZERO
var touch_crouch_active: bool = false
var touch_crank_held: bool = false
var _rmb_secondary_held: bool = false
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
var _inside_wardrobe_spot: Node3D = null
var _wardrobe_fov_blend: float = 0.0
var _hide_peek_limit_rad: float = deg_to_rad(45.0)
var _hide_pitch_min_rad: float = deg_to_rad(-26.0)
var _hide_pitch_max_rad: float = deg_to_rad(24.0)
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
const SAFE_KEYPAD_UI_SCRIPT := preload("res://scripts/safe_keypad_ui.gd")
var is_tooltip_open: bool = false
var is_ui_overlay_open: bool = false
var _safe_keypad_ui: Node = null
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
var _paranoid_pulse_t: float = 0.0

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
var _pocong_resist_timer: float = 0.0
@export var _pocong_stare_intensity: float = 0.0
@export var _sync_pos: Vector3 = Vector3.ZERO
@export var _sync_rot_y: float = 0.0
@export var _sync_nek_y: float = 0.0
@export var _sync_head_x: float = 0.0
var _has_remote_sync_init: bool = false
var _sanity_anim_t: float = 0.0
var _spectate_cam: Camera3D = null
var _spectate_target: Node3D = null
var _spectate_mindscape: Node3D = null
var _spectate_mindscape_target: Node3D = null
var _spectated_fp: bool = false
var _remote_is_moving: bool = false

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
	"easter_egg_keyring": "Estate Keyring (3 Keys)",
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
var _hotbar_feedback_label: Label = null
var _hotbar_feedback_timer: float = 0.0
var _mindscape: Node3D = null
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
@export var is_high_beam: bool = false
@export var is_uv_sweeping: bool = false
var _haunt_light_mult: float = 1.0
var _crank_stabilize_timer: float = 0.0
var _lantern_ignite_timer: float = 0.0
var _uv_sweep_timer: float = 0.0
var _uv_sweep_cooldown: float = 0.0
var _high_beam_flinch_accum: float = 0.0
var _placed_lantern_id: String = ""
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


func _hud():
	if _hud_ctrl == null:
		_hud_ctrl = PLAYER_HUD_SCRIPT.new(self)
	return _hud_ctrl


func _flash():
	if _flash_ctrl == null:
		_flash_ctrl = PLAYER_FLASHLIGHT_SCRIPT.new(self)
	return _flash_ctrl


func _hide():
	if _hide_ctrl == null:
		_hide_ctrl = PLAYER_HIDING_SCRIPT.new(self)
	return _hide_ctrl


func _paranoia():
	if _paranoia_ctrl == null:
		_paranoia_ctrl = PLAYER_PARANOIA_SCRIPT.new(self)
	return _paranoia_ctrl


func _spectate():
	if _spectate_ctrl == null:
		_spectate_ctrl = PLAYER_SPECTATE_SCRIPT.new(self)
	return _spectate_ctrl


func _audio():
	if _audio_ctrl == null:
		_audio_ctrl = PLAYER_AUDIO_SCRIPT.new(self)
	return _audio_ctrl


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

	# Positional Audio Players for Flashlight Click, Crouch Rustle, Cranking Ratchet, and 5-Surface Footsteps
	_audio().setup_players()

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
			mobile_controls.crank_pressed.connect(_on_secondary_light_pressed)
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
	_apply_player_shadow_layers()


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
	_apply_player_shadow_layers()


func _resolve_shadow_layer_bit() -> int:
	if _shadow_layer_slot < 0:
		var pid := name.to_int()
		if pid <= 0:
			pid = get_multiplayer_authority()
		var used_slots: Array[int] = []
		if is_inside_tree():
			for other in get_tree().get_nodes_in_group("players"):
				if other == self or not is_instance_valid(other):
					continue
				var s_val = other.get("_shadow_layer_slot")
				if s_val is int and int(s_val) >= 0:
					used_slots.append(int(s_val))
		var preferred: int = 0 if pid == 1 else (1 + (absi(pid) % 7))
		var chosen: int = preferred
		for off in range(8):
			var cand: int = (preferred + off) % 8
			if not used_slots.has(cand):
				chosen = cand
				break
		_shadow_layer_slot = chosen
		_shadow_layer_bit = 1 << (10 + chosen)
	return _shadow_layer_bit


func _apply_player_shadow_layers() -> void:
	var own_bit: int = _resolve_shadow_layer_bit()
	if camera_3d:
		camera_3d.cull_mask = 0xFFFFF
	if body_mesh:
		body_mesh.layers = own_bit
	if head_mesh:
		head_mesh.layers = own_bit
	if retro_skeleton and is_instance_valid(retro_skeleton) and retro_skeleton.has_method("set_visual_layer_mask"):
		retro_skeleton.set_visual_layer_mask(own_bit)
	if lantern_light:
		lantern_light.light_cull_mask = 0xFFFFF & (~own_bit)
		lantern_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		lantern_light.shadow_enabled = true
	if flashlight:
		flashlight.light_cull_mask = 0xFFFFF & (~own_bit)
		flashlight.shadow_enabled = true


func _disable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_recursive(ch)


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


func _rebuild_fp_right_arm(grip_style: String) -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return
	if fp_right_arm and is_instance_valid(fp_right_arm):
		fp_right_arm.queue_free()
		fp_right_arm = null
	_lockpick_fp_tool_r = null
	var fp_profile: Dictionary = {}
	if retro_skeleton and is_instance_valid(retro_skeleton) and retro_skeleton.has_method("get_fp_arm_profile"):
		fp_profile = (retro_skeleton.get_fp_arm_profile() as Dictionary).duplicate()
	var palette: Dictionary = RETRO_SKELETON_SCRIPT.get_character_palette(character_name)
	var skin_col: Color = fp_profile.get("skin", palette.get("skin", Color(0.80, 0.62, 0.48)))
	var sleeve_col: Color = fp_profile.get("sleeve", palette.get("shirt", Color(0.25, 0.25, 0.30)))
	fp_profile["grip_style"] = grip_style
	fp_right_arm = ITEM_MODELS_SCRIPT.build_fp_arm(skin_col, sleeve_col, false, fp_profile)
	fp_rig.add_child(fp_right_arm)
	_disable_shadows_recursive(fp_right_arm)


func _update_fp_arm_models() -> void:
	if not fp_rig or not is_instance_valid(fp_rig):
		return

	if fp_left_arm and is_instance_valid(fp_left_arm):
		fp_left_arm.queue_free()
		fp_left_arm = null

	var desired_grip: String = "fist" if (active_slot == HotbarSlot.FLASHLIGHT and flashlight_mode == "lantern") else "tube"
	_rebuild_fp_right_arm(desired_grip)

	var fp_profile: Dictionary = {}
	if retro_skeleton and is_instance_valid(retro_skeleton) and retro_skeleton.has_method("get_fp_arm_profile"):
		fp_profile = retro_skeleton.get_fp_arm_profile()
	var palette: Dictionary = RETRO_SKELETON_SCRIPT.get_character_palette(character_name)
	var skin_col: Color = fp_profile.get("skin", palette.get("skin", Color(0.80, 0.62, 0.48)))
	var sleeve_col: Color = fp_profile.get("sleeve", palette.get("shirt", Color(0.25, 0.25, 0.30)))

	fp_left_arm = ITEM_MODELS_SCRIPT.build_fp_arm(skin_col, sleeve_col, true, fp_profile)
	fp_left_arm.visible = false
	fp_rig.add_child(fp_left_arm)
	_disable_shadows_recursive(fp_rig)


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
		if fp_right_arm and str(fp_right_arm.get_meta("grip_style", "tube")) != "tube":
			_rebuild_fp_right_arm("tube")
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
				var item_piv := fp_right_arm.get_node_or_null("ForearmPivot") as Node3D
				if item_piv:
					item_piv.rotation_degrees = item_piv.get_meta("default_rot", Vector3(26.0, 12.0, 10.0))
		return

	if not has_flashlight or not flashlight_enabled_by_host or flashlight_mode == "disabled":
		if fp_right_arm:
			fp_right_arm.visible = false
		if fp_left_arm:
			fp_left_arm.visible = false
		return

	var need_grip: String = "fist" if flashlight_mode == "lantern" else "tube"
	if fp_right_arm and str(fp_right_arm.get_meta("grip_style", "tube")) != need_grip:
		_rebuild_fp_right_arm(need_grip)

	if fp_right_arm:
		fp_right_arm.visible = true

	fp_item_model = ITEM_MODELS_SCRIPT.create_item(flashlight_mode, true, flashlight_is_on and flashlight_enabled_by_host and (flashlight_energy > 0.05))
	if fp_item_model:
		fp_item_container.add_child(fp_item_model)
		fp_crank_arm = fp_item_model.get_meta("crank_arm") if fp_item_model.has_meta("crank_arm") else null
		_fp_crank_knob = fp_crank_arm.get_node_or_null("Knob") as Node3D if (fp_crank_arm and is_instance_valid(fp_crank_arm)) else null
		ITEM_MODELS_SCRIPT.set_item_light_state(fp_item_model, flashlight_is_on and flashlight_enabled_by_host and (flashlight_energy > 0.05), flashlight_mode)

		# Position item container and arms in camera screen view
		var fp_piv := fp_right_arm.get_node_or_null("ForearmPivot") as Node3D if fp_right_arm else null
		if flashlight_mode == "lantern":
			fp_item_container.position = Vector3(0.240, 0.005, -0.305)
			fp_item_container.rotation_degrees = Vector3(4.0, -14.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.227, 0.002, -0.251)
				fp_right_arm.rotation_degrees = Vector3(10.0, -14.0, 4.0)
				if fp_piv:
					fp_piv.rotation_degrees = Vector3(16.0, 20.0, 4.0)
		elif flashlight_mode == "crank":
			fp_item_container.position = Vector3(0.21, -0.18, -0.40)
			fp_item_container.rotation_degrees = Vector3(3.0, -7.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.218, -0.198, -0.376)
				fp_right_arm.rotation_degrees = Vector3(10.0, -7.0, 2.0)
				if fp_piv:
					fp_piv.rotation_degrees = fp_piv.get_meta("default_rot", Vector3(26.0, 12.0, 10.0))
		else:
			# Normal flashlight, UV flashlight, Battery
			fp_item_container.position = Vector3(0.21, -0.18, -0.40)
			fp_item_container.rotation_degrees = Vector3(3.0, -7.0, 0.0)
			if fp_right_arm:
				fp_right_arm.position = Vector3(0.218, -0.198, -0.376)
				fp_right_arm.rotation_degrees = Vector3(10.0, -7.0, 2.0)
				if fp_piv:
					fp_piv.rotation_degrees = fp_piv.get_meta("default_rot", Vector3(26.0, 12.0, 10.0))

		# Align dynamic light sources to match lens or lantern mantle
		var offset: Vector3 = fp_item_model.get_meta("light_offset") if fp_item_model.has_meta("light_offset") else Vector3(0, 0, -0.1)
		var world_light_pos: Vector3 = fp_item_container.position + fp_item_container.transform.basis * offset
		if flashlight:
			flashlight.position = world_light_pos
		if lantern_light:
			lantern_light.position = world_light_pos
	_disable_shadows_recursive(fp_rig)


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
	_hud().show_hint_notice(msg)


func _ensure_safe_keypad_ui() -> Node:
	if _safe_keypad_ui == null or not is_instance_valid(_safe_keypad_ui):
		_safe_keypad_ui = SAFE_KEYPAD_UI_SCRIPT.new()
		_safe_keypad_ui.name = "SafeKeypadUI"
		add_child(_safe_keypad_ui)
		_safe_keypad_ui.setup(self)
	return _safe_keypad_ui


func open_safe_keypad(safe_node: Node) -> void:
	if not is_multiplayer_authority():
		return
	var ui := _ensure_safe_keypad_ui()
	ui.open_keypad(safe_node)


func open_lore_note(title: String, body: String) -> void:
	if not is_multiplayer_authority():
		return
	var ui := _ensure_safe_keypad_ui()
	ui.open_lore_note(title, body)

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
	_hud().close_flashlight_tooltip(force_close)


func _show_flashlight_tooltip(mode: String) -> void:
	_hud().show_flashlight_tooltip(mode)


func _display_tooltip_page(page: Dictionary) -> void:
	_hud().display_tooltip_page(page)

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
	_hide().enter_hiding_spot(spot, hide_world_pos, exit_world_pos, face_yaw, peek_limit_deg, spot_kind)


func exit_hiding_spot(fallback_exit_pos: Vector3) -> void:
	_hide().exit_hiding_spot(fallback_exit_pos)


func force_exit_hiding_immediate() -> void:
	_hide().force_exit_hiding_immediate()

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
	_flash().update_light_visibility()


func _apply_role_profile() -> void:
	_flash().apply_role_profile()


func _apply_flashlight_energy(energy: float) -> void:
	_flash().apply_flashlight_energy(energy)


func _update_pontianak_light_haunt(delta: float) -> void:
	_flash().update_pontianak_light_haunt(delta)

func _input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return

	# Toggle in-game options menu / mouse cursor capture (Escape key / Android Back)
	if event.is_action_pressed("ui_cancel"):
		if is_ui_overlay_open and _safe_keypad_ui and is_instance_valid(_safe_keypad_ui):
			_safe_keypad_ui.close_overlay()
			get_viewport().set_input_as_handled()
			return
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

	# Block gameplay controls while in-game options menu, keypad/lore overlay, or intro cutscene is open
	if is_ui_overlay_open:
		return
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
				cancel_lantern_placement_preview()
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

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if not event.pressed:
			_rmb_secondary_held = false
		elif Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED and not _is_mobile_profile() and flashlight_enabled_by_host and not is_tooltip_open and not is_lockpicking:
			_rmb_secondary_held = true
			_on_secondary_light_pressed()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if is_lantern_placement_preview_active():
				confirm_lantern_placement()
				get_viewport().set_input_as_handled()
				return
			elif _use_carried_self_item():
				get_viewport().set_input_as_handled()
				return
			elif not _is_mobile_profile() and active_slot == HotbarSlot.FLASHLIGHT and flashlight_enabled_by_host and has_flashlight:
				_toggle_flashlight(false)
				get_viewport().set_input_as_handled()
				return

	# Flashlight / Lantern Toggle (F)
	if event.is_action_pressed("flashlight") and flashlight_enabled_by_host:
		if is_lantern_placement_preview_active():
			cancel_lantern_placement_preview()
		else:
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

	# Secondary Flashlight Action ([C] / [R])
	if event.is_action_pressed("crank_flashlight") and not event.is_echo() and flashlight_enabled_by_host:
		_on_secondary_light_pressed()


func _on_secondary_light_pressed() -> void:
	_flash().handle_secondary_pressed()


func is_lantern_placement_preview_active() -> bool:
	return _flash().is_lantern_placement_preview_active()


func cancel_lantern_placement_preview() -> void:
	_flash().cancel_lantern_placement_preview()


func confirm_lantern_placement() -> bool:
	return _flash().confirm_lantern_placement()


func on_lantern_placed_state_changed(placed_lid: String) -> void:
	if not placed_lid.is_empty():
		cancel_lantern_placement_preview()
		_placed_lantern_id = placed_lid
		flashlight_is_on = false
		has_flashlight = false
		active_slot = HotbarSlot.ITEM
	else:
		_placed_lantern_id = ""
		has_flashlight = true
		active_slot = HotbarSlot.FLASHLIGHT
		flashlight_is_on = true
		_lantern_ignite_timer = 0.0
	_update_light_visibility()
	_update_fp_item_model()
	_update_flashlight_hud(0.0)
	_update_inventory_hud()
	if mobile_controls and is_instance_valid(mobile_controls) and mobile_controls.has_method("_check_platform_visibility"):
		mobile_controls._check_platform_visibility()
	if is_multiplayer_authority():
		_sync_inventory_rpc()


func refill_flashlight_battery(amount: float) -> bool:
	return _flash().refill_battery(amount)


func get_lantern_ward_tier() -> int:
	return _flash().get_lantern_ward_tier()


func is_in_lantern_sanity_ward() -> bool:
	return _flash().is_in_lantern_sanity_ward()


func get_uv_reveal_strength_at(world_pos: Vector3) -> float:
	return _flash().get_uv_reveal_strength_at(world_pos)


func _on_mobile_flashlight_pressed() -> void:
	if is_lantern_placement_preview_active():
		confirm_lantern_placement()
		return
	_toggle_flashlight(true)


func _toggle_flashlight(allow_auto_equip: bool = false) -> void:
	_flash().toggle_flashlight(allow_auto_equip)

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
	if not is_multiplayer_authority() or is_in_cutscene or wake_state != WakeState.AWAKE or is_lockpicking or is_tooltip_open or is_ui_overlay_open:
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
	_flash().execute_crank_tick()


func _is_draining_flashlight_mode(mode: String) -> bool:
	return _flash().is_draining_mode(mode)


func apply_hud_size_preset(preset: String) -> void:
	_hud().apply_hud_size_preset(preset)


func _ensure_flashlight_hud() -> void:
	_hud().ensure_flashlight_hud()


func _update_flashlight_hud(delta: float) -> void:
	_hud().update_flashlight_hud(delta)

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
	
	var is_paused: bool = is_lockpicking or is_tooltip_open or is_ui_overlay_open or (mobile_controls != null and mobile_controls.has_method("is_menu_open") and mobile_controls.is_menu_open())

	# Hand-crank flashlight 3-stage progression + Battery High-Beam Overdrive hold + Lantern preview
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or is_paused or _is_mobile_profile():
		_rmb_secondary_held = false
	var wants_to_crank: bool = false
	var sec_held_any: bool = false
	if is_multiplayer_authority() and not is_paused and is_flashlight_slot_active():
		var sec_held: bool = Input.is_action_pressed("crank_flashlight") or _rmb_secondary_held or touch_crank_held
		sec_held_any = sec_held
		is_high_beam = sec_held and flashlight_enabled_by_host and flashlight_mode == "battery" and flashlight_is_on and flashlight_battery > 1.0
		wants_to_crank = sec_held \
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
	elif is_multiplayer_authority():
		is_high_beam = false

	if is_multiplayer_authority():
		_flash().update_lantern_placement_preview(delta, sec_held_any and not is_paused)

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
	if _paranoia_ctrl != null:
		_paranoia_ctrl.cleanup()
		_paranoia_ctrl = null
	if _spectate_ctrl != null:
		_spectate_ctrl.cleanup()
		_spectate_ctrl = null
	if _hide_ctrl != null:
		_hide_ctrl.cleanup()
		_hide_ctrl = null
	if _flash_ctrl != null:
		_flash_ctrl.cleanup()
		_flash_ctrl = null
	if _hud_ctrl != null:
		_hud_ctrl.cleanup()
		_hud_ctrl = null
	if _audio_ctrl != null:
		_audio_ctrl.cleanup()
		_audio_ctrl = null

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
	_audio().play_footstep_sfx()


func _play_click_sfx() -> void:
	_audio().play_click_sfx()


func _play_crouch_sfx() -> void:
	_audio().play_crouch_sfx()


func _play_crank_sfx() -> void:
	_audio().play_crank_sfx()


func _ensure_noise_waveform_bars() -> void:
	_hud().ensure_noise_waveform_bars()


func _update_noise_hud(delta: float) -> void:
	_hud().update_noise_hud(delta)

@rpc("any_peer", "call_local", "reliable")
func receive_caught_by_pontianak() -> void:
	_handle_caught_by_enemy("pontianak")


func receive_caught_by_pocong() -> void:
	_handle_caught_by_enemy("pocong")


func _handle_caught_by_enemy(enemy_type: String) -> void:
	_spectate().handle_caught_by_enemy(enemy_type)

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
	var full_ward_revive := (get_lantern_ward_tier() == 2)
	_revive_grace_timer = float(_flash().PROFILES.get_profile("lantern").get("ward_revive_grace", 8.0)) if full_ward_revive else 5.0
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
	_spectate().enter_downed_state(enemy_type)


func _enter_dead_state() -> void:
	_spectate().enter_dead_state()


func _apply_remote_life_visuals() -> void:
	_spectate().apply_remote_life_visuals()


func _notify_main_life_changed() -> void:
	_spectate().notify_main_life_changed()


func _process_non_alive_state(delta: float) -> void:
	_spectate().process_non_alive_state(delta)


func _get_alive_teammates() -> Array[Node3D]:
	return _spectate().get_alive_teammates()


func _get_downed_teammates() -> Array[Node3D]:
	return _spectate().get_downed_teammates()


func _get_spectate_targets() -> Array[Node3D]:
	return _spectate().get_spectate_targets()


func _find_nearby_downed_teammate() -> Node:
	return _spectate().find_nearby_downed_teammate()


func _setup_spectate_camera() -> void:
	_spectate().setup_spectate_camera()


func _cycle_spectate_target() -> void:
	_spectate().cycle_spectate_target()


func set_spectated_first_person(enabled: bool, delta: float = 0.0) -> void:
	_spectate().set_spectated_first_person(enabled, delta)


func _restore_spectate_target_body() -> void:
	_spectate().restore_spectate_target_body()


func _cleanup_spectate_mindscape() -> void:
	_spectate().cleanup_spectate_mindscape()


func _update_spectate_camera(delta: float) -> void:
	_spectate().update_spectate_camera(delta)


func _update_life_overlay() -> void:
	_spectate().update_life_overlay()


func _clear_life_overlay() -> void:
	_spectate().clear_life_overlay()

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
	_spectate().reset_empty_recheck_timer()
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
	is_high_beam = false
	is_uv_sweeping = false
	_crank_stabilize_timer = 0.0
	_lantern_ignite_timer = 0.0
	_uv_sweep_timer = 0.0
	_uv_sweep_cooldown = 0.0
	_high_beam_flinch_accum = 0.0
	if not _placed_lantern_id.is_empty():
		cancel_lantern_placement_preview()
		has_flashlight = true
		_placed_lantern_id = ""
		_update_fp_item_model()
		if mobile_controls and is_instance_valid(mobile_controls) and mobile_controls.has_method("_check_platform_visibility"):
			mobile_controls._check_platform_visibility()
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
		cancel_lantern_placement_preview()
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
	_hud().ensure_inventory_hud()


func _style_item_slot_frame(corner_col: Color) -> void:
	_hud().style_item_slot_frame(corner_col)


func _update_inventory_hud() -> void:
	_hud().update_inventory_hud()


func _layout_inventory_slot(slot_sz: float, arm_len: float, arm_thick: float, font_sz: int) -> void:
	_hud().layout_inventory_slot(slot_sz, arm_len, arm_thick, font_sz)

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
	_paranoia().ensure_scream_player()


func _set_screaming_active(active: bool) -> void:
	_paranoia().set_screaming_active(active)


func _start_mindscape(enemy_type: String = "pontianak") -> void:
	_paranoia().start_mindscape(enemy_type)


func _cleanup_mindscape(restore_player_cam: bool) -> void:
	_paranoia().cleanup_mindscape(restore_player_cam)


func _on_mindscape_escaped() -> void:
	_paranoia().on_mindscape_escaped()


func _on_mindscape_hit(penalty_seconds: float) -> void:
	_paranoia().on_mindscape_hit(penalty_seconds)


func _update_pocong_gaze_lock(delta: float) -> void:
	_paranoia().update_pocong_gaze_lock(delta)


func _clear_pocong_lock() -> void:
	_paranoia().clear_pocong_lock()


func _send_pocong_stare_report(poc: Node3D, my_pid: int, staring: bool) -> void:
	_paranoia().send_pocong_stare_report(poc, my_pid, staring)


func _has_pocong_los(from_pos: Vector3, to_pos: Vector3, poc: Node3D) -> bool:
	return _paranoia().has_pocong_los(from_pos, to_pos, poc)


func _ensure_sanity_overlay() -> void:
	_paranoia().ensure_sanity_overlay()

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
	_paranoia().update_sanity_overlay(delta)


func _set_dread_audio_active(active: bool) -> void:
	_paranoia().set_dread_audio_active(active)


func _process_flashlight_power(delta: float) -> void:
	_flash().process_flashlight_power(delta)


func _update_manual_wardrobe_state(delta: float) -> void:
	_hide().update_manual_wardrobe_state(delta)


func _update_bed_crawl_fp_hands(u: float, is_crawling: bool, is_entering: bool) -> void:
	_hide().update_bed_crawl_fp_hands(u, is_crawling, is_entering)


func _process_hiding_state(delta: float) -> void:
	_hide().process_hiding_state(delta)


func _update_hiding_immersion(delta: float) -> void:
	_hide().update_hiding_immersion(delta)


func _restore_interact_prompt_layout() -> void:
	_hud().restore_interact_prompt_layout()


func _ensure_hide_vignette() -> void:
	_hide().ensure_hide_vignette()


func _set_hide_vignette_amount(amount: float) -> void:
	_hide().set_hide_vignette_amount(amount)


func _play_hide_heartbeat(danger: float) -> void:
	_hide().play_hide_heartbeat(danger)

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
