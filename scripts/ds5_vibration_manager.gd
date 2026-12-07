extends Node



const MOD_DIR = "wangerry-DualSensePlus"

const LOG_NAME = "wangerry-DualSensePlus"
const SPEAKER_PREVIEW_SOUND_PATH = "res://ui/sounds/button_focus.wav"
const HAPTIC_LIBRARY_PATH = "res://mods-unpacked/wangerry-DualSensePlus/scripts/ds5_haptic_library.gd"



enum Pattern { MENU_TICK, SHORT_PULSE, MEDIUM_IMPACT, HEAVY_IMPACT, RAMP_UP, LOW_RUMBLE, EXPLOSION, RHYTHMIC, NOTIFICATION, BURST_FIRE, FLAME, PARACHUTE_LANDING, SWIM_LANDING, CROWD_IMPACT, KILL_IMPACT, CHARGE_TENSION, THRUST_RELEASE, SWEEP_RELEASE }



var PATTERN_DEFS = {

	Pattern.MENU_TICK:      {"weak": 0.15, "strong": 0.45, "duration": 0.06},

	Pattern.SHORT_PULSE:    {"weak": 0.1, "strong": 0.35, "duration": 0.02},

	Pattern.MEDIUM_IMPACT:  {"weak": 0.2, "strong": 0.55, "duration": 0.06},

	Pattern.HEAVY_IMPACT:   {"weak": 0.3, "strong": 0.8, "duration": 0.12},

	Pattern.RAMP_UP:        {"weak": 0.2, "strong": 0.65, "duration": 0.2},

	Pattern.LOW_RUMBLE:     {"weak": 0.1, "strong": 0.4, "duration": 0.3},

	Pattern.EXPLOSION:      {"weak": 0.4, "strong": 0.9, "duration": 0.1},

	Pattern.RHYTHMIC:       {"weak": 0.2, "strong": 0.55, "duration": 0.05},

	Pattern.NOTIFICATION:   {"weak": 0.05, "strong": 0.3, "duration": 0.005},

	Pattern.BURST_FIRE:     {"weak": 0.15, "strong": 0.25, "duration": 0.015},

	Pattern.FLAME:          {"weak": 0.05, "strong": 0.1, "duration": 0.08},

	Pattern.CROWD_IMPACT:   {"weak": 0.35, "strong": 0.85, "duration": 0.13},

	Pattern.KILL_IMPACT:    {"weak": 0.4, "strong": 0.95, "duration": 0.16},
	Pattern.CHARGE_TENSION: {"weak": 0.08, "strong": 0.24, "duration": 0.18},
	Pattern.THRUST_RELEASE: {"weak": 0.16, "strong": 0.48, "duration": 0.055},
	Pattern.SWEEP_RELEASE:  {"weak": 0.22, "strong": 0.42, "duration": 0.085},

}


var SEQUENCE_DEFS = {
	Pattern.PARACHUTE_LANDING: [
		{"delay": 0.0, "weak": 0.3, "strong": 0.5, "duration": 0.15},
		{"delay": 0.15, "weak": 0.2, "strong": 0.9, "duration": 0.2},
		{"delay": 0.35, "weak": 0.15, "strong": 0.5, "duration": 0.2},
		{"delay": 0.55, "weak": 0.1, "strong": 0.25, "duration": 0.25},
	],
	Pattern.SWIM_LANDING: [
		{"delay": 0.0, "weak": 0.4, "strong": 0.7, "duration": 0.15},
		{"delay": 0.15, "weak": 0.2, "strong": 0.4, "duration": 0.2},
	],
}



var SOUND_VIBRATION_MAP = {

	"level_up": {"pattern": Pattern.RAMP_UP, "mult": 1.0},

	"item_box_pickup": {"pattern": Pattern.SHORT_PULSE, "mult": 0.5},

	"starship_beam_won": {"pattern": Pattern.RAMP_UP, "mult": 1.2},

	"explosion_small_no_tail": {"pattern": Pattern.EXPLOSION, "mult": 1.0},

	"explosion_small_short": {"pattern": Pattern.EXPLOSION, "mult": 0.95},

	"flesh_explosion": {"pattern": Pattern.EXPLOSION, "mult": 0.9},

	"vorpal_one_shot": {"pattern": Pattern.EXPLOSION, "mult": 1.0},

	"zombie_voice_attack_grunt": {"pattern": Pattern.SHORT_PULSE, "mult": 0.5},

	"zombie_voice_general_emote": {"pattern": Pattern.SHORT_PULSE, "mult": 0.5},

	"birth_end_sound": {"pattern": Pattern.NOTIFICATION, "mult": 0.15},

	"end_wave": {"pattern": Pattern.RHYTHMIC, "mult": 0.8},

	"diceroll": {"pattern": Pattern.MENU_TICK, "mult": 0.6},

	"ban_item": {"pattern": Pattern.MENU_TICK, "mult": 0.7},

	"Shield 4": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"snd_codex_menu_open": {"pattern": Pattern.MENU_TICK, "mult": 0.5},

	"snd_codex_menu_close": {"pattern": Pattern.MENU_TICK, "mult": 0.4},

	"snd_open_profil_menu": {"pattern": Pattern.MENU_TICK, "mult": 0.5},

	"snd_close_profil_menu": {"pattern": Pattern.MENU_TICK, "mult": 0.4},

	"snd_switch_save": {"pattern": Pattern.MENU_TICK, "mult": 0.4},

	"button_press": {"pattern": Pattern.MENU_TICK, "mult": 0.7},

	"button_focus": {"pattern": Pattern.MENU_TICK, "mult": 0.8},

	"inventory_element_focus": {"pattern": Pattern.MENU_TICK, "mult": 0.75},

	"clock_tick": {"pattern": Pattern.MENU_TICK, "mult": 1.15},

	"goldfish": {"pattern": Pattern.NOTIFICATION, "mult": 0.3},

	"cant_buy": {"pattern": Pattern.NOTIFICATION, "mult": 0.3},

	"CGM3_Bubble_Button": {"pattern": Pattern.NOTIFICATION, "mult": 0.2},

	"blobfish": {"pattern": Pattern.NOTIFICATION, "mult": 0.2},

	"hurt_sounds/bullet_impact_body_flesh": {"pattern": Pattern.HEAVY_IMPACT, "mult": 0.95},

	"hurt_sounds/punch_general_body_impact": {"pattern": Pattern.HEAVY_IMPACT, "mult": 0.9},

	"crit_sounds/bullet_impact_metal_light": {"pattern": Pattern.HEAVY_IMPACT, "mult": 1.0},

	"dodge_sounds/whoosh_swish_small_harsh": {"pattern": Pattern.SHORT_PULSE, "mult": 0.35},

	# === Melee Weapons — sharp impact feel ===
	"whoosh_weapon_knife_swing": {"pattern": Pattern.MEDIUM_IMPACT, "mult": 0.55},
	"whoosh_swish_high_big": {"pattern": Pattern.MEDIUM_IMPACT, "mult": 0.55},
	"whoosh_swish_high_fast": {"pattern": Pattern.MEDIUM_IMPACT, "mult": 0.5},
	"whoosh_swish_small_harsh": {"pattern": Pattern.MEDIUM_IMPACT, "mult": 0.4},
	"glass_smashable_small_break": {"pattern": Pattern.SHORT_PULSE, "mult": 0.5},

	# === Ranged Weapons — light machine-gun feel ===
	"gun_shotgun_sawed_off_shot": {"pattern": Pattern.BURST_FIRE, "mult": 1.0},
	"gun_machinegun_auto_heavy": {"pattern": Pattern.BURST_FIRE, "mult": 0.7},
	"gun_pistol_shot": {"pattern": Pattern.BURST_FIRE, "mult": 0.65},
	"gun_submachine_auto_shot": {"pattern": Pattern.BURST_FIRE, "mult": 0.4},
	"gun_silenced_AR_sniper_shot": {"pattern": Pattern.BURST_FIRE, "mult": 0.4},
	"gun_silenced_sniper1_shot": {"pattern": Pattern.BURST_FIRE, "mult": 0.5},
	"gun_silenced_pistol2_shot": {"pattern": Pattern.BURST_FIRE, "mult": 0.4},
	"bow_crossbow_arrow_shoot": {"pattern": Pattern.BURST_FIRE, "mult": 0.3},
	"weapon_fun_pea_shooter": {"pattern": Pattern.BURST_FIRE, "mult": 0.25},
	"weapon_fun_small_zapper": {"pattern": Pattern.BURST_FIRE, "mult": 0.3},
	"taser": {"pattern": Pattern.BURST_FIRE, "mult": 0.35},

	# === Fire/Burn — gentle flame rumble ===
	"fireball_impact_burn": {"pattern": Pattern.FLAME, "mult": 0.5},
	"gas_med_flame_ignite": {"pattern": Pattern.FLAME, "mult": 0.4},
	"gas_small_flame_ignite": {"pattern": Pattern.FLAME, "mult": 0.3},
	"lighter_gas_flame_ignite": {"pattern": Pattern.FLAME, "mult": 0.25},

	"Fire 5 (DPS)": {"pattern": Pattern.FLAME, "mult": 0.4},

	"Madness": {"pattern": Pattern.LOW_RUMBLE, "mult": 0.45},

	"Fear": {"pattern": Pattern.LOW_RUMBLE, "mult": 0.4},

	"metal_small_movement": {"pattern": Pattern.NOTIFICATION, "mult": 0.05},

	"coin_bag_ring_gemstone": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"water_drop_drip_single": {"pattern": Pattern.NOTIFICATION, "mult": 0.2},

	"cartoon_boing_jump": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"comedy_bite_chew": {"pattern": Pattern.SHORT_PULSE, "mult": 0.35},

	"bonk_dog_attack": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"bonk_dog_bark": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"scapegoat_rising": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"scapegoat_dying": {"pattern": Pattern.SHORT_PULSE, "mult": 0.4},

	"scapegoat_heal": {"pattern": Pattern.NOTIFICATION, "mult": 0.3},

	"scapegoat_pet": {"pattern": Pattern.SHORT_PULSE, "mult": 0.3},

	"catling_purring": {"pattern": Pattern.LOW_RUMBLE, "mult": 0.3},

	"jellyshield_hit": {"pattern": Pattern.MEDIUM_IMPACT, "mult": 0.6},

	"lootworm_pet": {"pattern": Pattern.SHORT_PULSE, "mult": 0.3},

	"bot_o_mine_pet": {"pattern": Pattern.SHORT_PULSE, "mult": 0.3},

	"doc_moth": {"pattern": Pattern.NOTIFICATION, "mult": 0.25},

	"parachute": {"pattern": Pattern.PARACHUTE_LANDING, "mult": 1.0},

	"swim_landing": {"pattern": Pattern.SWIM_LANDING, "mult": 1.0},

	"sci-fi_code_fail": {"pattern": Pattern.NOTIFICATION, "mult": 0.3},

	"landmine": {"pattern": Pattern.HEAVY_IMPACT, "mult": 0.9},

	"Potion_Grab": {"pattern": Pattern.SHORT_PULSE, "mult": 0.5},

	"step_sounds/Step": {"pattern": Pattern.NOTIFICATION, "mult": 0.8},

	"step_sounds/Swim": {"pattern": Pattern.NOTIFICATION, "mult": 0.6},

	"alien_eyes": {"pattern": Pattern.SHORT_PULSE, "mult": 0.35},

	"bullet_impact_water": {"pattern": Pattern.SHORT_PULSE, "mult": 0.35},

	"punch_grit_wet_impact": {"pattern": Pattern.HEAVY_IMPACT, "mult": 0.9},

	"birth_begin_sound": {"pattern": Pattern.NOTIFICATION, "mult": 0.2},

	"buy": {"pattern": Pattern.MENU_TICK, "mult": 0.7},

	"ui_button_simple_click": {"pattern": Pattern.MENU_TICK, "mult": 0.4},

	"snd_switch_save_display": {"pattern": Pattern.MENU_TICK, "mult": 0.4},

	"blobfish_blink": {"pattern": Pattern.NOTIFICATION, "mult": 0.15},

	"blobfish_move": {"pattern": Pattern.NOTIFICATION, "mult": 0.15},

	"doc_moth_inside_enter_zone": {"pattern": Pattern.NOTIFICATION, "mult": 0.2},

	"doc_moth_outside_exit_zone": {"pattern": Pattern.NOTIFICATION, "mult": 0.2},

	"scapegoat_heal_loop": {"pattern": Pattern.LOW_RUMBLE, "mult": 0.4},

	"gun_silenced_sniper1_shot_04v2": {"pattern": Pattern.BURST_FIRE, "mult": 0.5},

}

var _vibration_enabled = true

var _intensity_mult = 1.0
var _menu_intensity_mult = 1.0
var _shop_intensity_mult = 1.0
var _battle_intensity_mult = 1.0
var _battle_weapon_melee_mult = 1.0
var _battle_weapon_ranged_mult = 1.0
var _battle_fire_mult = 1.0
var _battle_explosion_mult = 1.0
var _battle_player_damage_mult = 1.0
var _battle_landing_mult = 1.0
var _battle_notification_mult = 1.0
var _controller_steamdeck_mult = 1.8
var _controller_dualsense_mult = 1.0
var _controller_xbox_mult = 1.1
var _controller_generic_mult = 1.0
var _advanced_haptics_enabled = true

var _speaker_enabled = true

var _speaker_volume = 0.15

var _lightbar_enabled = true

var _last_vibration_time = {}

var _last_vibration_strength = {}

var _solo_active_joypad_id = -1

var _vibration_cooldown_ms = 5
var _steam_input = null
var _steam_input_ready = false
var _steam_rumble_handles = {}
var _steam_rumble_handle_warnings = {}
var _steam_rumble_deadlines_msec = {}
var _steam_haptic_last_msec = {}
var _steam_rumble_diag_count = 0
const STEAM_HAPTIC_LOCATION_BOTH = 3
const STEAM_HAPTIC_GAIN_DB = 6
const STEAM_HAPTIC_MIN_STRENGTH = 0.45
const STEAM_HAPTIC_MAX_DURATION = 0.18
const STEAM_HAPTIC_COOLDOWN_MSEC = 35
const STEAM_RUMBLE_DIAG_LIMIT = 8

var _lightbar_current = {}
var _lightbar_target = {}
var _lightbar_hp_pct = {}
var _lightbar_overlays = {}
var _lightbar_time = {}
var _lightbar_protected = {}
const TARDIGRADE_COLOR = Color(0.7, 0.2, 0.85)

var _ds5_native = null

var _native_ok = false

var _native_tried = false
var _advanced_haptics_available = false
var _advanced_haptics_retry_after = {}
var _haptic_library = null
var _combat_mixer = null
var _directional_haptics = null

var _spkr_ready = false
var _spkr_retry_count = 0
var _spkr_retry_elapsed = 0.0
const SPKR_RETRY_INTERVAL = 1.0
var _capture = null
var _capture_bus_idx = -1
var _last_vibration_preview_msec = -1000
var _last_speaker_preview_msec = -1000
var _speaker_preview_player = null
var _audio_diag_elapsed = 0.0
var _audio_diag_last_process_usec = 0
var _audio_diag_max_process_gap_ms = 0.0
var _audio_diag_read_frames_total = 0
var _audio_diag_last_read_frames = 0
var _audio_diag_last_pushed_frames = 0
var _audio_diag_last_discarded_frames = 0
var _audio_diag_probe_started_usec = 0

const AUDIO_DIAG_STAT_SUBMITTED = 0
const AUDIO_DIAG_STAT_PLAYED = 1
const AUDIO_DIAG_STAT_QUEUED = 2
const AUDIO_DIAG_STAT_BUSY = 3
const AUDIO_DIAG_STAT_DROPPED = 4
const AUDIO_DIAG_STAT_PREPARE_ERRORS = 5
const AUDIO_DIAG_STAT_WRITE_ERRORS = 6
const AUDIO_DIAG_STAT_DEVICE_INDEX = 7
const AUDIO_DIAG_PROBE_THRESHOLD = 0.0001

const CONTEXT_MENU = "menu"
const CONTEXT_SHOP = "shop"
const CONTEXT_BATTLE = "battle"
const DETAIL_DEFAULT = "default"
const DETAIL_MELEE = "melee"
const DETAIL_RANGED = "ranged"
const DETAIL_FIRE = "fire"
const DETAIL_EXPLOSION = "explosion"
const DETAIL_PLAYER_DAMAGE = "player_damage"
const DETAIL_LANDING = "landing"
const DETAIL_NOTIFICATION = "notification"
const PROGRESS_SETTINGS_KEY = "mod_wangerry_dualsense_plus"

# These sounds already have precise event-driven ownership. Ignoring them in
# the legacy bridge prevents an attack, hit, landing, or UI action from being
# emitted twice while retaining v1's countdown, hurt, dodge, wave, pickup and
# special-event coverage.
const BUS_OWNED_SOUND_KEYWORDS = [
	"button_press", "button_focus", "inventory_element_focus",
	"whoosh_weapon", "whoosh_swish", "gun_", "bow_crossbow",
	"weapon_fun_", "taser", "fireball_impact_burn", "flame_ignite",
	"fire 5 (dps)", "explosion_small", "flesh_explosion",
	"vorpal_one_shot", "landmine", "parachute", "swim_landing",
]


func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS

	var mod_data = ModLoaderMod.get_mod_data("wangerry-DualSensePlus")
	if mod_data != null and mod_data.current_config != null:
		var config = mod_data.current_config.data
		if config != null:
			_apply_config(_merge_progress_settings(config))

	# Startup/connection acknowledgement is the only broadcast to every
	# physical controller. Gameplay feedback is routed through CoopService.
	if not Input.is_connected("joy_connection_changed", self, "_on_joy_connection_changed"):
		Input.connect("joy_connection_changed", self, "_on_joy_connection_changed")
	for device_id in Input.get_connected_joypads():
		_pulse_connected_joypad(device_id)

	# DS5-only audio/native features stay completely dormant on generic pads.
	# This keeps Steam Deck, Xbox, Switch and other Linux controllers on the
	# ordinary Godot rumble path without loading ALSA/hidraw unnecessarily.
	if _speaker_enabled and _has_connected_dualsense():
		_setup_capture()

	# Early diagnostic: try loading native DLL now (not just in _process)
	# so any loading errors show up immediately in the log
	call_deferred("_diag_check_native")


func _apply_config(config: Dictionary) -> void:
	_vibration_enabled = bool(_config_value_multi(config, ["enable_vibration", "vibration_enabled"], true))
	_intensity_mult = float(_config_value_multi(config, ["overall_strength", "vibration_intensity"], 1.0))
	_menu_intensity_mult = float(_config_value_multi(config, ["menu_strength", "vibration_menu_intensity"], 1.0))
	_shop_intensity_mult = float(_config_value_multi(config, ["shop_strength", "vibration_shop_intensity"], 1.0))
	_battle_intensity_mult = float(_config_value_multi(config, ["battle_strength", "vibration_battle_intensity"], 1.0))
	_battle_weapon_melee_mult = float(_config_value_multi(config, ["battle_melee_strength", "vibration_battle_melee_intensity"], 1.0))
	_battle_weapon_ranged_mult = float(_config_value_multi(config, ["battle_ranged_strength", "vibration_battle_ranged_intensity"], 1.0))
	_battle_fire_mult = float(_config_value_multi(config, ["battle_fire_strength", "vibration_battle_fire_intensity"], 1.0))
	_battle_explosion_mult = float(_config_value_multi(config, ["battle_explosion_strength", "vibration_battle_explosion_intensity"], 1.0))
	_battle_player_damage_mult = float(_config_value_multi(config, ["battle_damage_strength", "vibration_battle_player_damage_intensity"], 1.0))
	_battle_landing_mult = float(_config_value_multi(config, ["battle_landing_strength", "vibration_battle_landing_intensity"], 1.0))
	_battle_notification_mult = float(_config_value_multi(config, ["battle_notification_strength", "vibration_battle_notification_intensity"], 1.0))
	_controller_steamdeck_mult = float(_config_value_multi(config, ["steamdeck_strength", "controller_steamdeck_intensity"], 1.8))
	_controller_dualsense_mult = float(_config_value_multi(config, ["dualsense_strength", "controller_dualsense_intensity"], 1.0))
	_controller_xbox_mult = float(_config_value_multi(config, ["xbox_strength", "controller_xbox_intensity"], 1.1))
	_controller_generic_mult = float(_config_value_multi(config, ["generic_strength", "controller_generic_intensity"], 1.0))
	_advanced_haptics_enabled = bool(_config_value(config, "advanced_haptics_enabled", true))
	_speaker_enabled = bool(_config_value(config, "speaker_enabled", true))
	_speaker_volume = float(_config_value(config, "speaker_volume", 0.15))
	_lightbar_enabled = bool(_config_value(config, "lightbar_enabled", true))


func reload_config_from_mod_loader() -> void:
	var mod_data = ModLoaderMod.get_mod_data("wangerry-DualSensePlus")
	if mod_data == null or mod_data.current_config == null:
		return
	apply_config_data(_merge_progress_settings(mod_data.current_config.data))


func _merge_progress_settings(base_config: Dictionary) -> Dictionary:
	var merged = base_config.duplicate(true) if base_config != null else {}
	if ProgressData == null or typeof(ProgressData.settings) != TYPE_DICTIONARY:
		return merged
	var saved = ProgressData.settings.get(PROGRESS_SETTINGS_KEY, {})
	if typeof(saved) != TYPE_DICTIONARY:
		return merged
	for key in saved:
		merged[key] = saved[key]
	return merged


func apply_config_data(config: Dictionary) -> void:
	if config == null:
		return
	var vibration_was_enabled = _vibration_enabled
	var speaker_was_enabled = _speaker_enabled
	var advanced_haptics_was_enabled = _advanced_haptics_enabled
	_apply_config(config)

	if vibration_was_enabled and not _vibration_enabled:
		stop_all_vibration()

	if speaker_was_enabled and not _speaker_enabled:
		_close_speaker_stream()
	elif not speaker_was_enabled and _speaker_enabled:
		_reset_speaker_retry()
		_clear_capture_buffer()

	if advanced_haptics_was_enabled and not _advanced_haptics_enabled:
		if _ds5_native != null and _native_ok and _ds5_native.has_method("ds5_haptics_close"):
			_ds5_native.ds5_haptics_close(-1)
		_advanced_haptics_available = false
		_advanced_haptics_retry_after.clear()
	elif not advanced_haptics_was_enabled and _advanced_haptics_enabled:
		_try_open_advanced_haptics()


func _close_speaker_stream() -> void:
	if _speaker_preview_player != null:
		_speaker_preview_player.stop()
	if _ds5_native != null and _native_ok and _ds5_native.has_method("ds5_mixer_close"):
		_ds5_native.ds5_mixer_close(0)
	_spkr_ready = false
	_reset_speaker_retry()
	_clear_capture_buffer()


func _reset_speaker_retry() -> void:
	_spkr_retry_count = 0
	_spkr_retry_elapsed = 0.0


func _clear_capture_buffer() -> void:
	if _capture != null and _capture.has_method("clear_buffer"):
		_capture.clear_buffer()


func preview_setting(setting_key: String) -> void:
	if setting_key == "speaker_enabled" or setting_key == "speaker_volume":
		_preview_speaker()
	elif setting_key == "enable_vibration" or setting_key == "advanced_haptics_enabled" or setting_key.ends_with("_strength"):
		_preview_vibration(setting_key)


func _preview_vibration(setting_key: String) -> void:
	if not _vibration_enabled:
		stop_all_vibration()
		return
	var now = OS.get_ticks_msec()
	if now - _last_vibration_preview_msec < 80:
		return
	_last_vibration_preview_msec = now
	for device_id in _get_all_player_joypads():
		var mult = _get_preview_vibration_mult(setting_key, device_id)
		var preview_pattern = _get_preview_haptic_pattern(setting_key)
		if not _play_advanced_haptic(preview_pattern, mult, device_id, -1, null):
			_start_compat_vibration(device_id, clamp(0.22 * mult, 0.0, 1.0), clamp(0.45 * mult, 0.0, 1.0), 0.12)


func _get_preview_haptic_pattern(setting_key: String) -> int:
	if setting_key == "battle_ranged_strength":
		return Pattern.BURST_FIRE
	if setting_key == "battle_fire_strength":
		return Pattern.FLAME
	if setting_key == "battle_explosion_strength":
		return Pattern.EXPLOSION
	if setting_key == "battle_landing_strength":
		return Pattern.PARACHUTE_LANDING
	if setting_key == "battle_notification_strength":
		return Pattern.NOTIFICATION
	if setting_key == "menu_strength" or setting_key == "shop_strength":
		return Pattern.MENU_TICK
	return Pattern.MEDIUM_IMPACT


func _get_preview_vibration_mult(setting_key: String, device_id: int) -> float:
	var context = CONTEXT_MENU
	var detail = DETAIL_DEFAULT
	if setting_key == "shop_strength":
		context = CONTEXT_SHOP
	elif setting_key.begins_with("battle_"):
		context = CONTEXT_BATTLE
		var detail_by_key = {
			"battle_melee_strength": DETAIL_MELEE,
			"battle_ranged_strength": DETAIL_RANGED,
			"battle_fire_strength": DETAIL_FIRE,
			"battle_explosion_strength": DETAIL_EXPLOSION,
			"battle_damage_strength": DETAIL_PLAYER_DAMAGE,
			"battle_landing_strength": DETAIL_LANDING,
			"battle_notification_strength": DETAIL_NOTIFICATION,
		}
		detail = detail_by_key.get(setting_key, DETAIL_DEFAULT)
	elif setting_key == "overall_strength" or setting_key == "enable_vibration" or setting_key.ends_with("controller_strength"):
		return _intensity_mult * _get_controller_intensity_mult(device_id)
	elif setting_key in ["steamdeck_strength", "dualsense_strength", "xbox_strength", "generic_strength"]:
		return _intensity_mult * _get_controller_intensity_mult(device_id)
	return _get_total_intensity_mult(context, detail, device_id)


func _preview_speaker() -> void:
	if not _speaker_enabled:
		return
	var now = OS.get_ticks_msec()
	if now - _last_speaker_preview_msec < 120:
		return
	var nat = _get_native()
	if nat == null:
		return
	var mix_rate = AudioServer.get_mix_rate()
	if not _spkr_ready:
		if not nat.ds5_mixer_open(0, mix_rate):
			return
		_spkr_ready = true
		_reset_speaker_retry()
	_last_speaker_preview_msec = now
	var player = _get_speaker_preview_player()
	if player != null:
		player.stop()
		player.pitch_scale = rand_range(0.8, 1.2)
		if OS.get_name() == "Windows":
			_audio_diag_probe_started_usec = OS.get_ticks_usec()
		player.play()


func _get_speaker_preview_player():
	if _speaker_preview_player != null and is_instance_valid(_speaker_preview_player):
		return _speaker_preview_player
	var sound = load(SPEAKER_PREVIEW_SOUND_PATH)
	if sound == null:
		ModLoaderLog.warning("[DS5] Speaker preview sound is unavailable: " + SPEAKER_PREVIEW_SOUND_PATH, LOG_NAME)
		return null
	_speaker_preview_player = AudioStreamPlayer.new()
	_speaker_preview_player.name = "SpeakerPreview"
	_speaker_preview_player.bus = "Sound"
	# Match the normal menu button focus sound. MyMenuButtonParent sends this
	# sample to SoundManager at 0 dB; applying the slider's -10 dB here made the
	# preview much quieter even though both paths used the same speaker setting.
	_speaker_preview_player.volume_db = 0.0
	_speaker_preview_player.stream = sound
	add_child(_speaker_preview_player)
	return _speaker_preview_player


func _config_value(config: Dictionary, key: String, fallback):
	if config.has(key) and config[key] != null:
		return config[key]
	return fallback


func _config_value_multi(config: Dictionary, keys: Array, fallback):
	for key in keys:
		if config.has(key) and config[key] != null:
			return config[key]
	return fallback


func _diag_check_native():
	if not _has_connected_dualsense():
		ModLoaderLog.info("[DS5] No DualSense connected; native speaker/lightbar features remain idle.", LOG_NAME)
		return
	var nat = _get_native()
	if nat == null:
		ModLoaderLog.error("[DS5] NATIVE DLL NOT AVAILABLE — lightbar and speaker will NOT work. Vibration only.", LOG_NAME)
	else:
		ModLoaderLog.info("[DS5] Native DLL ready — lightbar and speaker available.", LOG_NAME)
		# Pre-open speaker early so it's ready when game audio starts
		if _speaker_enabled:
			var mix_rate = AudioServer.get_mix_rate()
			if nat.ds5_mixer_open(0, mix_rate):
				_spkr_ready = true
				ModLoaderLog.info("[DS5] Speaker pre-opened at " + str(mix_rate) + " Hz, endpoint_index=" + str(_audio_diag_native_stat(nat, AUDIO_DIAG_STAT_DEVICE_INDEX)) + ", volume=" + str(_speaker_volume), LOG_NAME)
			else:
				ModLoaderLog.warning("[DS5] Native library loaded, but the DualSense speaker could not be opened.", LOG_NAME)
		_try_open_advanced_haptics()


func _try_open_advanced_haptics() -> void:
	if not _advanced_haptics_enabled or not (OS.get_name() in ["Windows", "OSX"]):
		return
	var nat = _get_native()
	if nat == null or not nat.has_method("ds5_haptics_open"):
		return
	var opened_devices = 0
	for device_id in Input.get_connected_joypads():
		var native_device_id = _get_native_dualsense_id(device_id)
		if native_device_id >= 0 and nat.ds5_haptics_open(native_device_id):
			opened_devices += 1
	_advanced_haptics_available = opened_devices > 0
	if _advanced_haptics_available:
		ModLoaderLog.info("[DS5-HAPTICS] WASAPI audio haptics ready for " + str(opened_devices) + " DualSense controller(s).", LOG_NAME)
	else:
		ModLoaderLog.warning("[DS5-HAPTICS] Four-channel DualSense endpoint unavailable; using compatibility vibration.", LOG_NAME)


func _setup_capture():
	var bus_idx = AudioServer.get_bus_index("Sound")
	if bus_idx < 0:
		ModLoaderLog.error("[DS5] Sound bus not found", LOG_NAME)
		return

	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 0.05
	AudioServer.add_bus_effect(bus_idx, _capture)
	_capture_bus_idx = bus_idx

	var mix_rate = AudioServer.get_mix_rate()
	ModLoaderLog.info("[DS5] AudioEffectCapture added to Sound bus, mix_rate=" + str(mix_rate), LOG_NAME)


func _exit_tree() -> void:
	stop_all_vibration()

	if _ds5_native != null and _native_ok and _ds5_native.has_method("ds5_haptics_close"):
		_ds5_native.ds5_haptics_close(-1)
	_advanced_haptics_available = false

	if _ds5_native != null and _native_ok and _ds5_native.has_method("ds5_mixer_close"):
		_ds5_native.ds5_mixer_close(0)
	_spkr_ready = false

	if _capture != null and _capture_bus_idx >= 0 and _capture_bus_idx < AudioServer.get_bus_count():
		for effect_idx in range(AudioServer.get_bus_effect_count(_capture_bus_idx) - 1, -1, -1):
			if AudioServer.get_bus_effect(_capture_bus_idx, effect_idx) == _capture:
				AudioServer.remove_bus_effect(_capture_bus_idx, effect_idx)
				break
	_capture = null
	_capture_bus_idx = -1
	_ds5_native = null
	_native_ok = false


func _process(_delta):
	_audio_diag_track_process_gap()
	_process_lightbar(_delta)
	_process_steam_rumble_stops()

	if not _speaker_enabled or not _has_connected_dualsense():
		return
	if _capture == null:
		_setup_capture()
	var nat = _get_native()
	if nat == null:
		return

	if not _spkr_ready:
		_spkr_retry_elapsed += _delta
		if _spkr_retry_elapsed < SPKR_RETRY_INTERVAL:
			return
		_spkr_retry_elapsed = 0.0
		_spkr_retry_count += 1
		var mix_rate = AudioServer.get_mix_rate()
		if nat.ds5_mixer_open(0, mix_rate):
			_spkr_ready = true
			_spkr_retry_count = 0
			ModLoaderLog.info("[DS5] Speaker opened at " + str(mix_rate) + " Hz, endpoint_index=" + str(_audio_diag_native_stat(nat, AUDIO_DIAG_STAT_DEVICE_INDEX)) + ", volume=" + str(_speaker_volume), LOG_NAME)
			# Fall through to process audio immediately
		else:
			if _spkr_retry_count == 1 or _spkr_retry_count % 10 == 0:
				ModLoaderLog.warning("[DS5] Waiting for a USB DualSense audio output (attempt " + str(_spkr_retry_count) + ").", LOG_NAME)
			return

	if _capture != null:
		var frames = _capture.get_frames_available()
		if frames > 0:
			var buffer = _capture.get_buffer(frames)
			if buffer.size() > 0:
				_audio_diag_read_frames_total += buffer.size()
				_audio_diag_check_probe(buffer, AudioServer.get_mix_rate(), nat)
				nat.ds5_mixer_write(0, buffer, _speaker_volume)

	nat.ds5_mixer_flush(0, _delta)
	_audio_diag_log_periodic(_delta, nat)


func _audio_diag_track_process_gap() -> void:
	if OS.get_name() != "Windows":
		return
	var now = OS.get_ticks_usec()
	if _audio_diag_last_process_usec > 0:
		var gap_ms = float(now - _audio_diag_last_process_usec) / 1000.0
		_audio_diag_max_process_gap_ms = max(_audio_diag_max_process_gap_ms, gap_ms)
	_audio_diag_last_process_usec = now


func _audio_diag_check_probe(buffer: PoolVector2Array, mix_rate: int, nat) -> void:
	if OS.get_name() != "Windows" or _audio_diag_probe_started_usec <= 0:
		return
	var first_signal_frame = -1
	for index in range(buffer.size()):
		var frame = buffer[index]
		if abs(frame.x) >= AUDIO_DIAG_PROBE_THRESHOLD or abs(frame.y) >= AUDIO_DIAG_PROBE_THRESHOLD:
			first_signal_frame = index
			break
	if first_signal_frame < 0:
		return
	var now = OS.get_ticks_usec()
	var frames_behind_now = buffer.size() - first_signal_frame
	var estimated_signal_usec = now - int(float(frames_behind_now) * 1000000.0 / float(max(1, mix_rate)))
	var request_to_capture_ms = max(0.0, float(estimated_signal_usec - _audio_diag_probe_started_usec) / 1000.0)
	var queued_frames = _audio_diag_native_stat(nat, AUDIO_DIAG_STAT_QUEUED)
	var queued_ms = float(queued_frames) * 1000.0 / 48000.0
	ModLoaderLog.info("[DS5-AUDIO-PROBE] request_to_capture_ms=" + str(stepify(request_to_capture_ms, 0.01)) \
		+ " queue_before_ms=" + str(stepify(queued_ms, 0.01)) \
		+ " block_frames=" + str(buffer.size()) \
		+ " first_signal_frame=" + str(first_signal_frame) \
		+ " max_process_gap_ms=" + str(stepify(_audio_diag_max_process_gap_ms, 0.01)), LOG_NAME)
	_audio_diag_probe_started_usec = 0


func _audio_diag_log_periodic(delta: float, nat) -> void:
	if OS.get_name() != "Windows" or not nat.has_method("ds5_mixer_get_stat"):
		return
	_audio_diag_elapsed += delta
	if _audio_diag_elapsed < 1.0:
		return
	_audio_diag_elapsed = 0.0
	var pushed_frames = int(_capture.get_pushed_frames()) if _capture != null and _capture.has_method("get_pushed_frames") else 0
	var discarded_frames = int(_capture.get_discarded_frames()) if _capture != null and _capture.has_method("get_discarded_frames") else 0
	var available_frames = int(_capture.get_frames_available()) if _capture != null else 0
	var submitted_frames = _audio_diag_native_stat(nat, AUDIO_DIAG_STAT_SUBMITTED)
	var played_frames = _audio_diag_native_stat(nat, AUDIO_DIAG_STAT_PLAYED)
	var queued_frames = _audio_diag_native_stat(nat, AUDIO_DIAG_STAT_QUEUED)
	var queued_ms = float(queued_frames) * 1000.0 / 48000.0
	ModLoaderLog.info("[DS5-AUDIO-DIAG] fps=" + str(Engine.get_frames_per_second()) \
		+ " max_process_gap_ms=" + str(stepify(_audio_diag_max_process_gap_ms, 0.01)) \
		+ " capture_available=" + str(available_frames) \
		+ " capture_pushed_delta=" + str(pushed_frames - _audio_diag_last_pushed_frames) \
		+ " capture_read_delta=" + str(_audio_diag_read_frames_total - _audio_diag_last_read_frames) \
		+ " discarded_delta=" + str(discarded_frames - _audio_diag_last_discarded_frames) \
		+ " discarded_total=" + str(discarded_frames) \
		+ " submitted=" + str(submitted_frames) \
		+ " played=" + str(played_frames) \
		+ " queued_frames=" + str(queued_frames) \
		+ " queued_ms=" + str(stepify(queued_ms, 0.01)) \
		+ " busy=" + str(_audio_diag_native_stat(nat, AUDIO_DIAG_STAT_BUSY)) \
		+ " dropped=" + str(_audio_diag_native_stat(nat, AUDIO_DIAG_STAT_DROPPED)) \
		+ " prepare_errors=" + str(_audio_diag_native_stat(nat, AUDIO_DIAG_STAT_PREPARE_ERRORS)) \
		+ " write_errors=" + str(_audio_diag_native_stat(nat, AUDIO_DIAG_STAT_WRITE_ERRORS)), LOG_NAME)
	_audio_diag_last_pushed_frames = pushed_frames
	_audio_diag_last_read_frames = _audio_diag_read_frames_total
	_audio_diag_last_discarded_frames = discarded_frames
	_audio_diag_max_process_gap_ms = 0.0


func _audio_diag_native_stat(nat, stat_id: int) -> int:
	if nat == null or not nat.has_method("ds5_mixer_get_stat"):
		return 0
	return int(nat.ds5_mixer_get_stat(stat_id))


func _match_sound_path(path: String):

	var lower = path.to_lower()

	if "resources/music/" in lower:

		return null

	for keyword in SOUND_VIBRATION_MAP:

		if keyword.to_lower() in lower:

			return SOUND_VIBRATION_MAP[keyword]

	return null



func trigger_vibration_by_sound(sound_path: String, is_2d: bool, position = null, sound_resource = null, vol_db = 0.0, pitch_rand = 0.0):
	# Speaker handled by AudioEffectCapture in _process()
	# Vibration
	if not _vibration_enabled:
		return
	var cfg = _match_sound_path(sound_path)
	if cfg == null:
		return
	var context = _get_sound_context(sound_path, cfg)
	var detail = _get_sound_detail(sound_path, cfg)
	var joypads = _get_target_joypads(context, is_2d, position)
	if joypads.empty():
		return
	
	# Check if this is a sequence pattern
	if SEQUENCE_DEFS.has(cfg.pattern):
		_trigger_sequence(cfg.pattern, cfg.mult, joypads, context, detail)
		return
	
	for device_id in joypads:
		var mult = _get_total_intensity_mult(context, detail, device_id)
		var w = clamp(PATTERN_DEFS[cfg.pattern].weak * cfg.mult * mult, 0.0, 1.0)
		var s = clamp(PATTERN_DEFS[cfg.pattern].strong * cfg.mult * mult, 0.0, 1.0)
		var d = PATTERN_DEFS[cfg.pattern].duration
		if _is_on_cooldown(device_id, s):
			continue
		if is_2d and position != null and typeof(position) == TYPE_VECTOR2:
			var player_index = _get_player_index_for_physical_joypad(device_id)
			var st = _compute_stereo(position, w, s, player_index); w = st.w; s = st.s
		if w < 0.02 and s < 0.02:
			continue
		_start_compat_vibration(device_id, w, s, d)
		_record_vibration_time(device_id, s)
		if cfg.pattern == Pattern.RHYTHMIC:
			_trigger_rhythmic(device_id, w, s)
		if "end_wave" in sound_path.to_lower():
			lightbar_reset(0)


func trigger_supplemental_vibration_by_sound(sound_path: String, is_2d: bool, position = null) -> void:
	var lower = sound_path.to_lower()
	for keyword in BUS_OWNED_SOUND_KEYWORDS:
		if keyword in lower:
			return
	trigger_vibration_by_sound(sound_path, is_2d, position)


func _get_sound_context(sound_path: String, cfg: Dictionary) -> String:
	var lower = sound_path.to_lower()
	if _is_shop_scene() or "buy" in lower or "cant_buy" in lower or "diceroll" in lower or "ban_item" in lower or "inventory_element" in lower:
		return CONTEXT_SHOP
	if cfg.pattern == Pattern.MENU_TICK or "button_" in lower or "menu" in lower:
		return CONTEXT_MENU
	return CONTEXT_BATTLE


func _get_sound_detail(sound_path: String, cfg: Dictionary) -> String:
	var lower = sound_path.to_lower()
	if cfg.pattern == Pattern.BURST_FIRE:
		return DETAIL_RANGED
	if cfg.pattern == Pattern.FLAME or "fire" in lower or "flame" in lower or "burn" in lower:
		return DETAIL_FIRE
	if cfg.pattern == Pattern.EXPLOSION or "explosion" in lower or "landmine" in lower:
		return DETAIL_EXPLOSION
	if cfg.pattern == Pattern.PARACHUTE_LANDING or cfg.pattern == Pattern.SWIM_LANDING:
		return DETAIL_LANDING
	if cfg.pattern == Pattern.NOTIFICATION or cfg.pattern == Pattern.MENU_TICK:
		return DETAIL_NOTIFICATION
	if "whoosh" in lower or "knife" in lower or "punch" in lower or "bonk" in lower:
		return DETAIL_MELEE
	return DETAIL_DEFAULT


func _is_shop_scene() -> bool:
	var tree = get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var scene_name = tree.current_scene.name.to_lower()
	var scene_path = tree.current_scene.filename.to_lower() if tree.current_scene.filename != null else ""
	return "shop" in scene_name or "shop" in scene_path


func _get_total_intensity_mult(context: String, detail: String, device_id: int) -> float:
	return _intensity_mult * _get_context_intensity_mult(context) * _get_detail_intensity_mult(context, detail) * _get_controller_intensity_mult(device_id)


func _get_context_intensity_mult(context: String) -> float:
	if context == CONTEXT_MENU:
		return _menu_intensity_mult
	if context == CONTEXT_SHOP:
		return _shop_intensity_mult
	if context == CONTEXT_BATTLE:
		return _battle_intensity_mult
	return 1.0


func _get_detail_intensity_mult(context: String, detail: String) -> float:
	if context != CONTEXT_BATTLE:
		return 1.0
	if detail == DETAIL_MELEE:
		return _battle_weapon_melee_mult
	if detail == DETAIL_RANGED:
		return _battle_weapon_ranged_mult
	if detail == DETAIL_FIRE:
		return _battle_fire_mult
	if detail == DETAIL_EXPLOSION:
		return _battle_explosion_mult
	if detail == DETAIL_PLAYER_DAMAGE:
		return _battle_player_damage_mult
	if detail == DETAIL_LANDING:
		return _battle_landing_mult
	if detail == DETAIL_NOTIFICATION:
		return _battle_notification_mult
	return 1.0


func _get_controller_intensity_mult(device_id: int) -> float:
	var joy_name = Input.get_joy_name(device_id).to_lower()
	if _is_steam_deck_device(device_id):
		return _controller_steamdeck_mult
	if "dualsense" in joy_name or "ps5" in joy_name or "playstation" in joy_name or "ps4" in joy_name:
		return _controller_dualsense_mult
	if "xbox" in joy_name or "xinput" in joy_name:
		return _controller_xbox_mult
	return _controller_generic_mult


func _is_steam_deck_device(device_id: int) -> bool:
	if OS.get_name() != "X11" or OS.get_environment("SteamDeck") != "1":
		return false
	var joy_name = Input.get_joy_name(device_id).to_lower()
	if "steam" in joy_name and "deck" in joy_name:
		return true
	# In Gaming Mode Steam Input exposes the built-in controls as an Xbox 360
	# pad. Its virtual device keeps Valve VID 28de and product 11ff in the GUID.
	var guid = Input.get_joy_guid(device_id).to_lower()
	var is_valve = "de28" in guid or "28de" in guid
	var is_deck_virtual_pad = "ff11" in guid or "11ff" in guid
	return is_valve and is_deck_virtual_pad


func _get_steam_input():
	if _steam_input_ready:
		return _steam_input
	if not Engine.has_singleton("Steam"):
		return null
	var steam = Engine.get_singleton("Steam")
	if steam == null or not steam.has_method("getControllerForGamepadIndex") or not steam.has_method("triggerVibration"):
		return null
	_steam_input = steam
	_steam_input_ready = true
	# Brotato initializes Steam Input before ModLoader creates this manager.
	# Calling inputInit() here again duplicates its idle-frame callback.
	ModLoaderLog.info("[DS5-STEAM-RUMBLE] Steam Input API available for Steam Deck.", LOG_NAME)
	return _steam_input


func _get_steam_rumble_handle(device_id: int) -> int:
	if _steam_rumble_handles.has(device_id):
		return int(_steam_rumble_handles[device_id])
	var steam = _get_steam_input()
	if steam == null:
		return 0
	var handle = int(steam.call("getControllerForGamepadIndex", device_id))
	if handle != 0:
		_steam_rumble_handles[device_id] = handle
		_steam_rumble_handle_warnings.erase(device_id)
		ModLoaderLog.info("[DS5-STEAM-RUMBLE] device=" + str(device_id) + " handle=" + str(handle) + " direct_output=True", LOG_NAME)
	elif not _steam_rumble_handle_warnings.has(device_id):
		_steam_rumble_handle_warnings[device_id] = true
		ModLoaderLog.warning("[DS5-STEAM-RUMBLE] device=" + str(device_id) + " has no Steam Input handle; using Godot FF_RUMBLE fallback.", LOG_NAME)
	return handle


func _start_steam_deck_vibration(device_id: int, weak: float, strong: float, duration: float) -> bool:
	if not _is_steam_deck_device(device_id):
		return false
	var steam = _get_steam_input()
	var handle = _get_steam_rumble_handle(device_id)
	if steam == null or handle == 0:
		return false
	# Steam's traditional rumble API follows XInput ordering: the left motor
	# carries the strong channel and the right motor carries the weak channel.
	# Steam Deck emulates both through its built-in LRA actuators.
	var left_speed = int(round(clamp(strong, 0.0, 1.0) * 65535.0))
	var right_speed = int(round(clamp(weak, 0.0, 1.0) * 65535.0))
	steam.call("triggerVibration", handle, left_speed, right_speed)
	var boosted = _trigger_steam_deck_impact_boost(steam, handle, device_id, weak, strong, duration)
	if _steam_rumble_diag_count < STEAM_RUMBLE_DIAG_LIMIT:
		_steam_rumble_diag_count += 1
		ModLoaderLog.info("[DS5-STEAM-RUMBLE] output device=" + str(device_id) \
			+ " handle=" + str(handle) \
			+ " left=" + str(left_speed) \
			+ " right=" + str(right_speed) \
			+ " duration=" + str(stepify(duration, 0.001)) \
			+ " impact_boost=" + str(boosted), LOG_NAME)
	if duration > 0.0:
		_steam_rumble_deadlines_msec[device_id] = OS.get_ticks_msec() + int(ceil(duration * 1000.0))
	else:
		_steam_rumble_deadlines_msec.erase(device_id)
	return true


func _trigger_steam_deck_impact_boost(steam, handle: int, device_id: int, weak: float, strong: float, duration: float) -> bool:
	if steam == null or not steam.has_method("triggerSimpleHapticEvent"):
		return false
	var strength = max(clamp(weak, 0.0, 1.0), clamp(strong, 0.0, 1.0))
	if strength < STEAM_HAPTIC_MIN_STRENGTH or duration > STEAM_HAPTIC_MAX_DURATION:
		return false
	var now = OS.get_ticks_msec()
	if now - int(_steam_haptic_last_msec.get(device_id, -STEAM_HAPTIC_COOLDOWN_MSEC)) < STEAM_HAPTIC_COOLDOWN_MSEC:
		return false
	_steam_haptic_last_msec[device_id] = now
	var primary_intensity = int(round(clamp(strong, 0.0, 1.0) * 255.0))
	var secondary_intensity = int(round(clamp(max(weak, strong * 0.8), 0.0, 1.0) * 255.0))
	# GodotSteam represents the signed char gain as a one-character String.
	# +6 dB is the maximum documented by Linux hid-steam for Deck haptics.
	var gain_db = char(STEAM_HAPTIC_GAIN_DB)
	steam.call(
		"triggerSimpleHapticEvent",
		handle,
		STEAM_HAPTIC_LOCATION_BOTH,
		primary_intensity,
		gain_db,
		secondary_intensity,
		gain_db
	)
	return true


func _start_compat_vibration(device_id: int, weak: float, strong: float, duration: float) -> void:
	if _start_steam_deck_vibration(device_id, weak, strong, duration):
		return
	Input.start_joy_vibration(device_id, weak, strong, duration)


func _stop_steam_deck_vibration(device_id: int) -> bool:
	if not _is_steam_deck_device(device_id):
		return false
	var steam = _get_steam_input()
	var handle = _get_steam_rumble_handle(device_id)
	if steam == null or handle == 0:
		return false
	steam.call("triggerVibration", handle, 0, 0)
	_steam_rumble_deadlines_msec.erase(device_id)
	return true


func _stop_compat_vibration(device_id: int) -> void:
	if not _stop_steam_deck_vibration(device_id):
		Input.stop_joy_vibration(device_id)


func _process_steam_rumble_stops() -> void:
	if _steam_rumble_deadlines_msec.empty():
		return
	var now = OS.get_ticks_msec()
	for device_id in _steam_rumble_deadlines_msec.keys():
		if now >= int(_steam_rumble_deadlines_msec[device_id]):
			_stop_steam_deck_vibration(int(device_id))


func _get_target_joypads(context: String, is_2d: bool, position) -> Array:
	if context == CONTEXT_BATTLE and is_2d and position != null and typeof(position) == TYPE_VECTOR2:
		var nearest_player = _get_nearest_player_index(position)
		if nearest_player >= 0:
			return _get_joypads_for_player(nearest_player)
	if context == CONTEXT_MENU or context == CONTEXT_SHOP:
		var active_player = _get_active_ui_player_index()
		if active_player >= 0:
			var active_joypads = _get_joypads_for_player(active_player)
			if not active_joypads.empty():
				return active_joypads
		var first_player = _get_first_gamepad_player_index()
		if first_player >= 0:
			return _get_joypads_for_player(first_player)
	if context == CONTEXT_BATTLE:
		var battle_player = _get_active_ui_player_index()
		if battle_player < 0:
			battle_player = _get_first_gamepad_player_index()
		if battle_player >= 0:
			var battle_joypads = _get_joypads_for_player(battle_player)
			if not battle_joypads.empty():
				return battle_joypads
	return _get_all_player_joypads()


func _get_all_player_joypads() -> Array:
	var result = []
	if has_node("/root/CoopService"):
		for player_index in range(CoopService.connected_players.size()):
			for device_id in _get_joypads_for_player(player_index):
				if not result.has(device_id):
					result.append(device_id)
		# An empty connected_players array is another valid solo transition
		# state. Resolve the observed player-zero controller through the same
		# ownership function used by direct combat events.
		if result.empty() and CoopService.connected_players.size() == 0:
			for device_id in _get_joypads_for_player(0):
				if not result.has(device_id):
					result.append(device_id)
		return result
	# CoopService is always present in Brotato. This fallback only keeps the
	# manager usable in isolated harnesses without broadcasting in the game.
	for device_id in Input.get_connected_joypads():
		if not result.has(device_id):
			result.append(device_id)
	return result


func _get_joypads_for_player(player_index: int) -> Array:
	var device_id = _get_physical_joypad_for_player(player_index)
	if device_id < 0:
		return []
	return [device_id]


func _pulse_connected_joypad(device_id: int) -> void:
	if not _vibration_enabled or not Input.get_connected_joypads().has(device_id):
		return
	var controller_mult = _get_controller_intensity_mult(device_id)
	ModLoaderLog.info("[DS5-CONTROLLER] device=" + str(device_id) \
		+ " name=" + Input.get_joy_name(device_id) \
		+ " guid=" + Input.get_joy_guid(device_id) \
		+ " steamdeck=" + str(_is_steam_deck_device(device_id)) \
		+ " multiplier=" + str(controller_mult), LOG_NAME)
	_start_compat_vibration(device_id, clamp(0.4 * controller_mult, 0.0, 1.0), clamp(0.6 * controller_mult, 0.0, 1.0), 0.15)
	_record_vibration_time(device_id, 0.6 * controller_mult)


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if connected:
		call_deferred("_pulse_connected_joypad", device_id)
		if _is_dualsense_device(device_id):
			_reset_speaker_retry()
			call_deferred("_diag_check_native")
		return
	_last_vibration_time.erase(device_id)
	_last_vibration_strength.erase(device_id)
	_advanced_haptics_retry_after.erase(device_id)
	_steam_rumble_handles.erase(device_id)
	_steam_rumble_handle_warnings.erase(device_id)
	_steam_rumble_deadlines_msec.erase(device_id)
	_steam_haptic_last_msec.erase(device_id)
	if _solo_active_joypad_id == device_id:
		_solo_active_joypad_id = -1


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_solo_active_joypad_id = event.device
	elif event is InputEventJoypadMotion and abs(event.axis_value) >= 0.35:
		_solo_active_joypad_id = event.device
	elif (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		_solo_active_joypad_id = -1


func _get_physical_joypad_for_player(player_index: int) -> int:
	if not has_node("/root/CoopService"):
		return player_index if Input.get_connected_joypads().has(player_index) else -1
	var remapped = CoopService.get_remapped_player_device(player_index)
	var mapped_device_id = _remapped_to_physical_joypad(remapped)
	if mapped_device_id >= 0:
		return mapped_device_id
	# In a solo run Brotato may leave player 0 registered as keyboard (or not
	# register it yet) even though a gamepad launched and controls the run.
	# Use the last real input device only for that one-player ambiguity. This
	# restores Xbox/Steam/Switch vibration without broadcasting to idle pads.
	var player_count = CoopService.connected_players.size()
	if player_index == 0 and player_count <= 1 and Input.get_connected_joypads().has(_solo_active_joypad_id):
		return _solo_active_joypad_id
	return -1


func _remapped_to_physical_joypad(remapped: int) -> int:
	if not has_node("/root/CoopService"):
		return remapped if Input.get_connected_joypads().has(remapped) else -1
	if remapped == CoopService.GAMEPAD_REMAPPED_DEVICE_ID:
		return 0 if Input.get_connected_joypads().has(0) else -1
	if remapped == CoopService.KEYBOARD_REMAPPED_DEVICE_ID:
		return -1
	if remapped >= CoopService.FIRST_DEBUG_DEVICE_ID:
		return -1
	return remapped if Input.get_connected_joypads().has(remapped) else -1


func _get_player_index_for_physical_joypad(device_id: int) -> int:
	if not has_node("/root/CoopService"):
		return -1
	for player_index in range(CoopService.connected_players.size()):
		if _get_physical_joypad_for_player(player_index) == device_id:
			return player_index
	if CoopService.connected_players.size() == 0 and _get_physical_joypad_for_player(0) == device_id:
		return 0
	return -1


func _get_nearest_player_index(pos: Vector2) -> int:
	var tree = get_tree()
	if tree == null:
		return -1
	var players = tree.get_nodes_in_group("player")
	var best_player = -1
	var best_dist = 999999999.0
	for player in players:
		if not is_instance_valid(player):
			continue
		var dist = player.global_position.distance_to(pos)
		if dist < best_dist:
			best_dist = dist
			var candidate_index = player.get("player_index")
			best_player = int(candidate_index) if candidate_index != null else -1
	if best_dist > 650.0:
		return -1
	return best_player


func _get_active_ui_player_index() -> int:
	var tree = get_tree()
	if tree == null or tree.current_scene == null:
		return -1
	for player_index in range(4):
		var focus_emulator = tree.current_scene.get_node_or_null("FocusEmulator" + str(player_index + 1))
		if focus_emulator != null and focus_emulator.get("_device") != null and focus_emulator.get("focused_control") != null:
			var device = int(focus_emulator.get("_device"))
			if device >= 0 and _remapped_to_physical_joypad(device) >= 0:
				return player_index
	var single_focus = tree.current_scene.get_node_or_null("FocusEmulator")
	if single_focus != null and single_focus.get("_device") != null:
		var single_device = int(single_focus.get("_device"))
		if single_device >= 0:
			return _get_player_index_for_remapped_device(single_device)
	return -1


func _get_player_index_for_remapped_device(remapped: int) -> int:
	if not has_node("/root/CoopService"):
		return -1
	for player_index in range(CoopService.connected_players.size()):
		if int(CoopService.connected_players[player_index][0]) == remapped:
			return player_index
	var physical_device_id = _remapped_to_physical_joypad(remapped)
	if CoopService.connected_players.size() <= 1 and physical_device_id >= 0 and _get_physical_joypad_for_player(0) == physical_device_id:
		return 0
	return -1


func _get_first_gamepad_player_index() -> int:
	if not has_node("/root/CoopService"):
		return 0 if not Input.get_connected_joypads().empty() else -1
	for player_index in range(CoopService.connected_players.size()):
		if _get_physical_joypad_for_player(player_index) >= 0:
			return player_index
	if CoopService.connected_players.size() == 0 and _get_physical_joypad_for_player(0) >= 0:
		return 0
	return -1


func _compute_stereo(pos: Vector2, bw: float, bs: float, player_index: int = -1):

	var pp = _get_player_pos(player_index)

	if pp == null:

		return {"w": bw, "s": bs}

	var offset = pos - pp

	var dist = offset.length()

	if dist > 500.0:

		return {"w": 0.0, "s": 0.0}

	var df = 1.0 - (dist / 500.0)

	var pan = clamp(offset.x / 500.0, -1.0, 1.0)

	return {"w": bw * df * clamp(1.0 - pan, 0.0, 1.0), "s": bs * df * clamp(1.0 + pan, 0.0, 1.0)}



func _get_player_pos(player_index: int = -1):

	var tree = get_tree()

	if tree == null: return null

	var players = tree.get_nodes_in_group("player")

	if player_index >= 0:
		for player in players:
			if is_instance_valid(player) and player.get("player_index") != null and int(player.player_index) == player_index:
				return player.global_position

	if players.size() > 0: return players[0].global_position

	return null



func _is_on_cooldown(device_id: int, new_strong: float):

	if not _last_vibration_time.has(device_id): return false

	if OS.get_ticks_msec() - _last_vibration_time[device_id] >= _vibration_cooldown_ms: return false

	var last = _last_vibration_strength.get(device_id, 0.0)

	if new_strong > last * 1.5 and new_strong > 0.2: return false

	return true



func _record_vibration_time(device_id: int, strong_val: float):

	_last_vibration_time[device_id] = OS.get_ticks_msec()

	if strong_val > 0: _last_vibration_strength[device_id] = strong_val



func _trigger_rhythmic(device_id: int, w: float, s: float):

	var t = Timer.new()
	t.one_shot = false
	t.wait_time = 0.12
	t.set_meta("remaining_ticks", 2)
	add_child(t)

	t.connect("timeout", self, "_on_rhythmic_tick", [t, device_id, w, s])
	t.start()



func _on_rhythmic_tick(timer: Timer, device_id: int, w: float, s: float):

	_stop_compat_vibration(device_id)

	_start_compat_vibration(device_id, w, s, PATTERN_DEFS[Pattern.RHYTHMIC].duration)

	var remaining = int(timer.get_meta("remaining_ticks")) - 1
	timer.set_meta("remaining_ticks", remaining)

	if remaining <= 0:
		timer.stop()
		timer.queue_free()


func _trigger_sequence(pattern: int, mult: float, joypads: Array, context: String = CONTEXT_BATTLE, detail: String = DETAIL_DEFAULT):
	if not SEQUENCE_DEFS.has(pattern):
		return
	var fallback_joypads = []
	for candidate_device_id in joypads:
		var device_id = int(candidate_device_id)
		var total_mult = _get_total_intensity_mult(context, detail, device_id)
		var player_index = _get_player_index_for_physical_joypad(device_id)
		if _play_advanced_haptic(pattern, mult * total_mult, device_id, player_index, null):
			_record_vibration_time(device_id, mult * total_mult)
		else:
			fallback_joypads.append(device_id)
	if fallback_joypads.empty():
		return
	var stages = SEQUENCE_DEFS[pattern]
	for stage in stages:
		if float(stage.delay) <= 0.0:
			_apply_sequence_stage(stage, mult, fallback_joypads, context, detail)
			continue
		var t = Timer.new()
		t.one_shot = true
		t.wait_time = stage.delay
		add_child(t)
		t.connect("timeout", self, "_on_sequence_stage", [t, stage, mult, fallback_joypads, context, detail])
		t.start()


func _on_sequence_stage(timer: Timer, stage: Dictionary, mult: float, joypads: Array, context: String, detail: String):
	timer.queue_free()
	_apply_sequence_stage(stage, mult, joypads, context, detail)


func _apply_sequence_stage(stage: Dictionary, mult: float, joypads: Array, context: String, detail: String) -> void:
	if not _vibration_enabled:
		return
	for device_id in joypads:
		var total_mult = _get_total_intensity_mult(context, detail, device_id)
		var w = clamp(stage.weak * mult * total_mult, 0.0, 1.0)
		var s = clamp(stage.strong * mult * total_mult, 0.0, 1.0)
		if w < 0.02 and s < 0.02:
			continue
		_start_compat_vibration(device_id, w, s, stage.duration)
		_record_vibration_time(device_id, s)


func _process_lightbar(_delta):
	if not _lightbar_enabled or not _has_connected_dualsense():
		return
	var nat = _get_native()
	if nat == null:
		return

	for pi in _lightbar_target.keys():
		if not _lightbar_time.has(pi):
			_lightbar_time[pi] = 0.0
		_lightbar_time[pi] += _delta

		var base_color = _lightbar_target.get(pi, Color(0.0, 1.0, 0.0))
		var hp_pct = _lightbar_hp_pct.get(pi, 1.0)

		if _lightbar_protected.get(pi, false):
			base_color = TARDIGRADE_COLOR

		var breathe = 0.85 + sin(_lightbar_time[pi] * 0.5 * PI * 2.0) * 0.15
		var color = Color(base_color.r * breathe, base_color.g * breathe, base_color.b * breathe)

		if hp_pct <= 0.25 and hp_pct > 0.0 and not _lightbar_protected.get(pi, false):
			var freq = lerp(1.0, 4.0, 1.0 - (hp_pct / 0.25))
			var pulse = (sin(_lightbar_time[pi] * freq * PI * 2.0) + 1.0) * 0.5
			var intensity = lerp(0.3, 1.0, pulse)
			color = Color(color.r * intensity, color.g * intensity, color.b * intensity)

		if _lightbar_overlays.has(pi):
			var overlays = _lightbar_overlays[pi]
			var i = overlays.size() - 1
			while i >= 0:
				var ov = overlays[i]
				ov.alpha -= _delta / ov.duration
				if ov.alpha <= 0.0:
					overlays.remove(i)
				else:
					color = color.linear_interpolate(ov.color, ov.alpha)
				i -= 1
			if overlays.empty():
				_lightbar_overlays.erase(pi)

		var current = _lightbar_current.get(pi, Color(-1.0, -1.0, -1.0))
		var lerp_speed = 5.0
		color = current.linear_interpolate(color, clamp(_delta * lerp_speed, 0.0, 1.0))

		if abs(color.r - current.r) > 0.005 or abs(color.g - current.g) > 0.005 or abs(color.b - current.b) > 0.005:
			_lightbar_current[pi] = color
			var physical_device_id = _get_physical_joypad_for_player(pi)
			var native_device_id = _get_native_dualsense_id(physical_device_id)
			if native_device_id >= 0:
				nat.ds5_set_lightbar(native_device_id, color.r, color.g, color.b)


func lightbar_reset(player_index: int = 0):
	_lightbar_target[player_index] = Color(0.0, 1.0, 0.0)
	_lightbar_hp_pct[player_index] = 1.0
	_lightbar_overlays.erase(player_index)


func _hp_to_color(pct: float):
	if pct >= 0.5: return Color(1.0, 0.85, 0.0).linear_interpolate(Color(0.0, 1.0, 0.0), (pct - 0.5) / 0.5)
	elif pct >= 0.25: return Color(1.0, 0.1, 0.0).linear_interpolate(Color(1.0, 0.85, 0.0), (pct - 0.25) / 0.25)
	else: return Color(1.0, 0.0, 0.1).linear_interpolate(Color(1.0, 0.1, 0.0), pct / 0.25)


func update_lightbar_hp(player_index: int, current_hp: int, max_hp: int):
	if not _lightbar_enabled: return
	var pct = float(current_hp) / float(max(max_hp, 1))
	_lightbar_hp_pct[player_index] = pct
	_lightbar_target[player_index] = _hp_to_color(pct)


func update_lightbar_protection(player_index: int, has_prot: bool):
	_lightbar_protected[player_index] = has_prot


func _add_overlay(player_index: int, color: Color, duration: float):
	if not _lightbar_overlays.has(player_index):
		_lightbar_overlays[player_index] = []
	_lightbar_overlays[player_index].append({"color": color, "duration": duration, "alpha": 1.0})


func lightbar_shield_flash(player_index: int):
	_add_overlay(player_index, Color(1.0, 0.85, 0.2), 0.4)


func lightbar_damage_flash(player_index: int):
	_add_overlay(player_index, Color(1.0, 1.0, 1.0), 0.15)


func lightbar_dodge_flash(player_index: int):
	_add_overlay(player_index, Color(0.3, 0.5, 1.0), 0.2)



func _get_native():

	if _native_tried:

		return _ds5_native if _native_ok else null

	_native_tried = true

	var tmp_dir = OS.get_user_data_dir().plus_file("ds5_tmp")
	var native_file_name = _get_native_library_file_name()
	var native_entry_name = _get_native_entry_name()
	if native_file_name == "" or native_entry_name == "":
		ModLoaderLog.error("[DS5] Native speaker/lightbar library is not supported on this platform.", LOG_NAME)
		return null
	var native_path = tmp_dir.plus_file(native_file_name)
	var gdnlib_path = tmp_dir.plus_file("ds5_native.gdnlib")
	var gdns_path = tmp_dir.plus_file("ds5_native.gdns")

	native_path = native_path.replace("\\", "/")
	gdnlib_path = gdnlib_path.replace("\\", "/")
	gdns_path = gdns_path.replace("\\", "/")

	var f = File.new()
	var vfs_native = "res://mods-unpacked/" + MOD_DIR + "/gdnative/build/" + native_file_name
	if not f.file_exists(vfs_native):
		ModLoaderLog.error("[DS5] Native library not found in mod: " + vfs_native, LOG_NAME)
		return null

	var dir = Directory.new()
	if not dir.dir_exists(tmp_dir) and dir.make_dir_recursive(tmp_dir) != OK:
		ModLoaderLog.error("[DS5] Failed to create native cache directory: " + tmp_dir, LOG_NAME)
		return null

	# Refresh on every process start so a Mod update can never reuse an older DLL.
	var src = File.new()
	if src.open(vfs_native, File.READ) != OK:
		ModLoaderLog.error("[DS5] Failed to open packaged native library: " + vfs_native, LOG_NAME)
		return null
	var native_bytes = src.get_buffer(src.get_len())
	src.close()
	var dst = File.new()
	if dst.open(native_path, File.WRITE) != OK:
		ModLoaderLog.error("[DS5] Failed to refresh native library cache: " + native_path, LOG_NAME)
		return null
	dst.store_buffer(native_bytes)
	dst.close()
	ModLoaderLog.info("[DS5] Native library cache refreshed: " + native_path, LOG_NAME)

	# Always regenerate .gdnlib to ensure path is correct
	var gdnlib = File.new()
	if gdnlib.open(gdnlib_path, File.WRITE) != OK:
		ModLoaderLog.error("[DS5] Failed to write GDNative library config: " + gdnlib_path, LOG_NAME)
		return null
	gdnlib.store_line("[gd_resource type=\"GDNativeLibrary\" load_steps=2 format=2]")
	gdnlib.store_line("")
	gdnlib.store_line("[entry]")
	gdnlib.store_line(native_entry_name + "=\"" + native_path + "\"")
	gdnlib.store_line("")
	gdnlib.store_line("[dependencies]")
	gdnlib.store_line(native_entry_name + "=[  ]")
	gdnlib.close()

	# Always regenerate .gdns to ensure gdnlib path is correct
	var gdns = File.new()
	if gdns.open(gdns_path, File.WRITE) != OK:
		ModLoaderLog.error("[DS5] Failed to write NativeScript config: " + gdns_path, LOG_NAME)
		return null
	gdns.store_line("[gd_resource type=\"NativeScript\" load_steps=2 format=2]")
	gdns.store_line("")
	gdns.store_line("[ext_resource path=\"" + gdnlib_path + "\" type=\"GDNativeLibrary\" id=1]")
	gdns.store_line("")
	gdns.store_line("[resource]")
	gdns.store_line("resource_name=\"DS5Native\"")
	gdns.store_line("class_name=\"DS5Native\"")
	gdns.store_line("library=ExtResource( 1 )")
	gdns.close()
	ModLoaderLog.info("[DS5] GDNative config regenerated in: " + tmp_dir, LOG_NAME)

	if not f.file_exists(native_path):
		ModLoaderLog.error("[DS5] Native library not found at: " + native_path, LOG_NAME)
		return null

	var s = load(gdns_path)
	if s == null:
		ModLoaderLog.error("[DS5] Failed to load GDNative script: " + gdns_path + " — native library may be missing dependencies or corrupt", LOG_NAME)
		return null

	_ds5_native = Reference.new()
	_ds5_native.set_script(s)

	var required_methods = [
		"ds5_set_lightbar",
		"ds5_mixer_open",
		"ds5_mixer_write",
		"ds5_mixer_flush",
		"ds5_mixer_close",
		"ds5_haptics_open",
		"ds5_haptics_is_available",
		"ds5_haptics_play",
		"ds5_haptics_stop",
		"ds5_haptics_close"
	]
	var missing_methods = []
	for method_name in required_methods:
		if not _ds5_native.has_method(method_name):
			missing_methods.append(method_name)

	if missing_methods.empty():
		_native_ok = true
		ModLoaderLog.info("[DS5] Native library loaded successfully, methods verified", LOG_NAME)
	else:
		ModLoaderLog.error("[DS5] Native library unavailable; missing GDNative methods: " + str(missing_methods) + ". Lightbar and speaker are disabled.", LOG_NAME)
		_ds5_native = null
		return null

	return _ds5_native


func _get_native_library_file_name() -> String:
	match OS.get_name():
		"Windows":
			return "libds5_native.dll"
		"OSX":
			return "libds5_native.dylib"
		"X11":
			return "libds5_native.so"
		_:
			return ""


func _get_native_entry_name() -> String:
	match OS.get_name():
		"Windows":
			return "Windows.64"
		"OSX":
			return "OSX.64"
		"X11":
			return "X11.64"
		_:
			return ""



func _set_lightbar(device_id: int, r: float, g: float, b: float):

	var nat = _get_native()

	if nat == null: return

	var native_device_id = _get_native_dualsense_id(device_id)
	if native_device_id >= 0:
		nat.ds5_set_lightbar(native_device_id, r, g, b)



func trigger_vibration(pattern: int, player_index: int = 0, mult: float = 1.0, detail: String = DETAIL_PLAYER_DAMAGE):
	_trigger_vibration_for_player(pattern, player_index, mult, CONTEXT_BATTLE, detail)


func trigger_bus_event(event_type: String, player_index: int, payload: Dictionary = {}) -> void:
	if not _vibration_enabled:
		return
	if event_type == "menu_focus" or event_type == "menu_press":
		var context = CONTEXT_SHOP if _is_shop_scene() else CONTEXT_MENU
		var menu_mult = 1.0 if event_type == "menu_press" else 0.8
		_trigger_vibration_for_player(Pattern.MENU_TICK, player_index, menu_mult, context, DETAIL_DEFAULT)
	elif event_type == "weapon_attack":
		var attack_detail = str(payload.get("detail", DETAIL_DEFAULT))
		var base_damage = float(payload.get("base_damage", 0))
		var attack_mult = clamp(0.25 + sqrt(max(0.0, base_damage)) / 24.0, 0.3, 0.75)
		var attack_pattern = Pattern.SHORT_PULSE if attack_detail == DETAIL_MELEE else Pattern.BURST_FIRE
		_trigger_vibration_for_player(attack_pattern, player_index, attack_mult, CONTEXT_BATTLE, attack_detail)
	elif event_type == "weapon_charge" or event_type == "weapon_release":
		var weapon_shape = _shape_combat_event(event_type, player_index, payload)
		if not bool(weapon_shape.play):
			return
		var phase_detail = str(payload.get("detail", DETAIL_DEFAULT))
		var phase_pattern = Pattern.CHARGE_TENSION
		if event_type == "weapon_release":
			phase_pattern = _get_weapon_release_pattern(payload)
		var phase_mult = float(payload.get("release_strength", 0.55)) * float(weapon_shape.mult)
		if phase_pattern == Pattern.SWEEP_RELEASE:
			_trigger_sweep_for_player(player_index, phase_mult, phase_detail, payload)
		else:
			_trigger_vibration_for_player(phase_pattern, player_index, phase_mult, CONTEXT_BATTLE, phase_detail, payload.get("position", null))
	elif event_type == "combat_contact" or event_type == "combat_summary":
		if event_type == "combat_summary" and not _summary_needs_confirmation(payload):
			_record_combat_damage(player_index, payload)
			return
		var hit_shape = _shape_combat_event(event_type, player_index, payload)
		if not bool(hit_shape.play):
			if event_type == "combat_summary":
				_record_combat_damage(player_index, payload)
			return
		var hit_detail = str(payload.get("detail", DETAIL_DEFAULT))
		var damage = float(payload.get("damage", 0))
		var full_damage = max(damage, float(payload.get("full_damage", damage)))
		var hits = int(payload.get("hits", 1))
		var kills = int(payload.get("kills", 0))
		var theoretical_dps = max(0.01, float(payload.get("theoretical_dps", damage)))
		var attack_cycle = max(0.01, float(payload.get("attack_cycle_seconds", 1.0)))
		var damage_share = full_damage / max(1.0, theoretical_dps * attack_cycle)
		var hit_count_coeff = 1.0 + (log(max(1, hits)) / log(2.0)) * 0.24
		var kill_coeff = 1.0 + sqrt(max(0, kills)) * 0.14
		var impact_score = pow(max(0.01, damage_share), 0.42) * hit_count_coeff * kill_coeff
		var hit_mult = clamp(0.2 + 0.8 * impact_score, 0.25, 2.8) * float(hit_shape.mult)
		var hit_pattern = Pattern.MEDIUM_IMPACT
		if hit_detail == DETAIL_EXPLOSION:
			hit_pattern = Pattern.EXPLOSION
		elif hit_detail == DETAIL_FIRE:
			hit_pattern = Pattern.FLAME
			hit_mult *= 0.85
		elif kills > 0 or int(payload.get("one_shots", 0)) > 0:
			hit_pattern = Pattern.KILL_IMPACT
		elif hits >= 3 and event_type == "combat_summary":
			hit_pattern = Pattern.CROWD_IMPACT
		elif int(payload.get("crits", 0)) > 0:
			hit_pattern = Pattern.HEAVY_IMPACT
		elif impact_score >= 1.25:
			hit_pattern = Pattern.HEAVY_IMPACT
		_trigger_vibration_for_player(hit_pattern, player_index, hit_mult, CONTEXT_BATTLE, hit_detail, payload.get("position", null))
		if event_type == "combat_summary":
			_record_combat_damage(player_index, payload)
	elif event_type == "player_damage":
		var damage_taken = float(payload.get("damage", 0))
		_trigger_vibration_for_player(Pattern.MEDIUM_IMPACT, player_index, clamp(damage_taken / 20.0, 0.3, 1.5), CONTEXT_BATTLE, DETAIL_PLAYER_DAMAGE)
	elif event_type == "player_landing":
		trigger_parachute_landing(player_index)


func _summary_needs_confirmation(payload: Dictionary) -> bool:
	return int(payload.get("hits", 1)) > 1 \
		or int(payload.get("kills", 0)) > 0 \
		or int(payload.get("crits", 0)) > 0 \
		or int(payload.get("one_shots", 0)) > 0 \
		or bool(payload.get("special", false))


func _get_weapon_release_pattern(payload: Dictionary) -> int:
	var motion = str(payload.get("motion", "projectile"))
	if motion == "thrust":
		return Pattern.THRUST_RELEASE
	if motion == "sweep":
		return Pattern.SWEEP_RELEASE
	var release = str(payload.get("release", ""))
	var material = str(payload.get("material", ""))
	var cadence = str(payload.get("cadence", "steady"))
	if "flame" in release or cadence == "continuous":
		return Pattern.FLAME
	if "heavy_launch" in release or "rocket" in release or "rail" in release or "charged" in release or "particle" in release:
		return Pattern.HEAVY_IMPACT
	if "wide_blast" in release or "triple" in release:
		return Pattern.CROWD_IMPACT
	if "energy" in material and cadence in ["slow", "very_slow"]:
		return Pattern.MEDIUM_IMPACT
	return Pattern.BURST_FIRE


func _shape_combat_event(event_type: String, player_index: int, payload: Dictionary) -> Dictionary:
	var mixer = _get_combat_mixer()
	if mixer == null:
		return {"play": true, "mult": 1.0, "lane": "foreground"}
	var source_id = int(payload.get("source_id", 0))
	if source_id != 0:
		mixer.register_weapon(player_index, source_id, str(payload.get("family", payload.get("detail", "default"))), float(payload.get("theoretical_dps", 1.0)), -1, str(payload.get("detail", "")))
	return mixer.shape_event(event_type, player_index, payload)


func _record_combat_damage(player_index: int, payload: Dictionary) -> void:
	var mixer = _get_combat_mixer()
	var source_id = int(payload.get("source_id", 0))
	if mixer != null and source_id != 0:
		mixer.record_damage(player_index, source_id, float(payload.get("damage", 0)), float(payload.get("attack_cycle_seconds", 1.0)))


func _get_combat_mixer():
	if _combat_mixer != null:
		return _combat_mixer
	var mixer_path = get_script().resource_path.get_base_dir().plus_file("ds5_combat_mixer.gd")
	var mixer_script = load(mixer_path)
	if mixer_script == null:
		return null
	_combat_mixer = Reference.new()
	_combat_mixer.set_script(mixer_script)
	return _combat_mixer


func _trigger_sweep_for_player(player_index: int, mult: float, detail: String, payload: Dictionary) -> void:
	var from_position = payload.get("sweep_from_position", payload.get("position", null))
	var to_position = payload.get("sweep_to_position", payload.get("position", null))
	var joypads = _get_joypads_for_player(player_index)
	for device_id in joypads:
		var total_mult = _get_total_intensity_mult(CONTEXT_BATTLE, detail, device_id)
		if _play_advanced_haptic(Pattern.SWEEP_RELEASE, mult * total_mult, device_id, player_index, from_position):
			var timer = Timer.new()
			timer.one_shot = true
			timer.wait_time = 0.042
			add_child(timer)
			timer.connect("timeout", self, "_on_sweep_haptic_stage", [timer, device_id, player_index, to_position, mult * total_mult * 0.68])
			timer.start()
			_record_vibration_time(device_id, mult * total_mult)
		else:
			var pattern = PATTERN_DEFS[Pattern.SWEEP_RELEASE]
			_start_compat_vibration(device_id, clamp(pattern.weak * mult * total_mult, 0.0, 1.0), clamp(pattern.strong * mult * total_mult, 0.0, 1.0), pattern.duration)
			_record_vibration_time(device_id, pattern.strong * mult * total_mult)


func _on_sweep_haptic_stage(timer: Timer, device_id: int, player_index: int, position, intensity: float) -> void:
	timer.queue_free()
	if _vibration_enabled:
		_play_advanced_haptic(Pattern.SWEEP_RELEASE, intensity, device_id, player_index, position)


func _trigger_vibration_for_player(pattern: int, player_index: int, mult: float, context: String, detail: String, position = null) -> void:

	if not _vibration_enabled: return

	var d = PATTERN_DEFS.get(pattern)

	if d == null: return

	var joypads = _get_joypads_for_player(player_index) if player_index >= 0 else _get_target_joypads(context, false, null)
	if joypads.empty():
		return

	for device_id in joypads:
		var total_mult = _get_total_intensity_mult(context, detail, device_id)
		if _is_on_cooldown(device_id, d.strong * mult * total_mult): continue

		var w = clamp(d.weak * mult * total_mult, 0.0, 1.0)

		var s = clamp(d.strong * mult * total_mult, 0.0, 1.0)

		var played_advanced = _play_advanced_haptic(pattern, mult * total_mult, device_id, player_index, position)
		if not played_advanced:
			_start_compat_vibration(device_id, w, s, d.duration)

		_record_vibration_time(device_id, s)



func stop_all_vibration():
	if _ds5_native != null and _native_ok and _ds5_native.has_method("ds5_haptics_stop"):
		_ds5_native.ds5_haptics_stop(-1)

	for device_id in Input.get_connected_joypads():

		_stop_compat_vibration(device_id)


func _play_advanced_haptic(pattern: int, intensity: float, device_id: int, player_index: int, position) -> bool:
	if not _advanced_haptics_enabled or not (OS.get_name() in ["Windows", "OSX"]):
		return false
	if not _is_dualsense_device(device_id):
		return false
	var nat = _get_native()
	if nat == null or not nat.has_method("ds5_haptics_is_available"):
		return false
	var native_device_id = _get_native_dualsense_id(device_id)
	if native_device_id < 0:
		return false
	if not nat.ds5_haptics_is_available(native_device_id):
		var now = OS.get_ticks_msec()
		if now < int(_advanced_haptics_retry_after.get(device_id, 0)):
			return false
		_advanced_haptics_retry_after[device_id] = now + 5000
		if not nat.ds5_haptics_open(native_device_id):
			return false
		_advanced_haptics_retry_after.erase(device_id)
		_advanced_haptics_available = true
	if _haptic_library == null:
		var sibling_path = get_script().resource_path.get_base_dir().plus_file("ds5_haptic_library.gd")
		var library_script = load(sibling_path)
		if library_script == null:
			library_script = load(HAPTIC_LIBRARY_PATH)
		if library_script != null:
			_haptic_library = Reference.new()
			_haptic_library.set_script(library_script)
	if _haptic_library == null or not _haptic_library.has_method("get_pattern"):
		return false
	var pattern_name = _get_advanced_haptic_pattern_name(pattern)
	var haptic_data = _haptic_library.get_pattern(pattern_name)
	if haptic_data == null or not haptic_data.has("amplitude") or not haptic_data.has("frequency"):
		return false
	var pitch_scale = _get_advanced_haptic_pitch(pattern)
	var stereo_gains = _get_advanced_haptic_stereo_gains(player_index, position)
	return bool(nat.ds5_haptics_play(
		native_device_id,
		haptic_data.amplitude,
		haptic_data.frequency,
		clamp(intensity, 0.0, 1.35),
		stereo_gains.left,
		stereo_gains.right,
		pitch_scale
	))


func _get_advanced_haptic_stereo_gains(player_index: int, position) -> Dictionary:
	if player_index < 0 or position == null or typeof(position) != TYPE_VECTOR2:
		return {"left": 1.0, "right": 1.0}
	var player_position = _get_player_pos(player_index)
	if player_position == null or typeof(player_position) != TYPE_VECTOR2:
		return {"left": 1.0, "right": 1.0}
	var direction = _get_directional_haptics()
	if direction == null:
		return {"left": 1.0, "right": 1.0}
	return direction.stereo_gains(player_position, position)


func _get_directional_haptics():
	if _directional_haptics != null:
		return _directional_haptics
	var path = get_script().resource_path.get_base_dir().plus_file("ds5_directional_haptics.gd")
	var direction_script = load(path)
	if direction_script == null:
		return null
	_directional_haptics = Reference.new()
	_directional_haptics.set_script(direction_script)
	return _directional_haptics


func _get_advanced_haptic_pattern_name(pattern: int) -> String:
	match pattern:
		Pattern.MENU_TICK:
			return "menu_tick"
		Pattern.SHORT_PULSE:
			return "short_pulse"
		Pattern.MEDIUM_IMPACT:
			return "medium_impact"
		Pattern.HEAVY_IMPACT:
			return "heavy_impact"
		Pattern.RAMP_UP:
			return "ramp_up"
		Pattern.LOW_RUMBLE:
			return "low_rumble"
		Pattern.EXPLOSION:
			return "explosion"
		Pattern.RHYTHMIC:
			return "rhythmic"
		Pattern.NOTIFICATION:
			return "notification"
		Pattern.BURST_FIRE:
			return "burst_fire"
		Pattern.FLAME:
			return "flame"
		Pattern.PARACHUTE_LANDING, Pattern.SWIM_LANDING:
			return "landing"
		Pattern.CROWD_IMPACT:
			return "crowd_impact"
		Pattern.KILL_IMPACT:
			return "kill_impact"
		Pattern.CHARGE_TENSION:
			return "charge_tension"
		Pattern.THRUST_RELEASE:
			return "thrust_release"
		Pattern.SWEEP_RELEASE:
			return "sweep_release"
	return "medium_impact"


func _get_advanced_haptic_pitch(pattern: int) -> float:
	match pattern:
		Pattern.MENU_TICK, Pattern.NOTIFICATION, Pattern.SHORT_PULSE:
			return 1.15
		Pattern.BURST_FIRE:
			return 1.10
		Pattern.HEAVY_IMPACT:
			return 0.82
		Pattern.CROWD_IMPACT:
			return 0.88
		Pattern.KILL_IMPACT:
			return 0.78
		Pattern.EXPLOSION:
			return 0.72
		Pattern.CHARGE_TENSION:
			return 0.68
		Pattern.THRUST_RELEASE:
			return 1.05
		Pattern.SWEEP_RELEASE:
			return 0.92
		Pattern.LOW_RUMBLE:
			return 0.75
	return 1.0


func _is_dualsense_device(device_id: int) -> bool:
	var joy_name = Input.get_joy_name(device_id).to_lower()
	if "dualsense" in joy_name or "ps5" in joy_name:
		return true
	# Windows commonly exposes a USB DualSense as only "Wireless Controller".
	# That name is not unique (Switch and third-party pads also use it), so
	# require Sony's VID and a supported DualSense/Edge PID from Godot's GUID.
	if joy_name != "wireless controller":
		return false
	var guid = Input.get_joy_guid(device_id).to_lower()
	var is_sony = "4c05" in guid or "054c" in guid
	var is_dualsense_product = "e60c" in guid or "0ce6" in guid or "f20d" in guid or "0df2" in guid
	return is_sony and is_dualsense_product


func _has_connected_dualsense() -> bool:
	for device_id in Input.get_connected_joypads():
		if _is_dualsense_device(device_id):
			return true
	return false


func _get_native_dualsense_id(device_id: int) -> int:
	if device_id < 0 or not _is_dualsense_device(device_id):
		return -1
	var dualsense_device_ids = []
	for connected_device_id in Input.get_connected_joypads():
		if _is_dualsense_device(connected_device_id):
			dualsense_device_ids.append(connected_device_id)
	dualsense_device_ids.sort()
	return dualsense_device_ids.find(device_id)


func trigger_parachute_landing(player_index: int = 0):
	if not _vibration_enabled:
		return
	var joypads = _get_joypads_for_player(player_index)
	if joypads.empty():
		return
	ModLoaderLog.info("[DS5-VIB] Parachute landing sequence", LOG_NAME)
	_trigger_sequence(Pattern.PARACHUTE_LANDING, 1.0, joypads, CONTEXT_BATTLE, DETAIL_LANDING)
