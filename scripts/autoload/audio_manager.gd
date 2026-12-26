extends Node

signal settings_changed
signal audio_unlocked

const SAVE_PATH := "user://crackveil_audio.cfg"
const SAFE_CONFIG := preload("res://scripts/services/safe_config.gd")
var save_path:=SAVE_PATH
const BUS_NAME := "Master"
const PLAYER_POOL_SIZE := 18
# R42：戰鬥背景音樂（本機 ACE-Step 原創生成，來源見 CREDITS.md）。
const BATTLE_MUSIC_PATH := "res://assets/audio/r42_battle_loop.ogg"
const BATTLE_MUSIC_DB := -8.0
const MENU_MUSIC_DB := -11.0
const MUSIC_FADE_SECONDS := 1.0
const BIOME_BGM_PATHS: Dictionary = {
	"bgm_menu": "res://assets/audio/bgm_menu.wav",
	"bgm_grove": "res://assets/audio/bgm_grove.wav",
	"bgm_forge": "res://assets/audio/bgm_forge.wav",
	"bgm_storm": "res://assets/audio/bgm_storm.wav",
	"bgm_ruins": "res://assets/audio/bgm_ruins.wav",
	"bgm_boss": "res://assets/audio/bgm_boss.wav",
}
const SFX_PATHS: Dictionary = {
	"fire": "res://assets/audio/fire.wav",
	"hit": "res://assets/audio/hit.wav",
	"critical_impact": "res://assets/audio/critical_impact.wav",
	"upgrade": "res://assets/audio/upgrade.wav",
	"contract": "res://assets/audio/contract.wav",
	"elite": "res://assets/audio/elite.wav",
	"death": "res://assets/audio/death.wav",
	"pulse": "res://assets/audio/pulse.wav",
	"pickup": "res://assets/audio/pickup.wav",
	"kill_thump": "res://assets/audio/kill_thump.wav",
	"combo": "res://assets/audio/combo.wav",
	"footstep": "res://assets/audio/footstep.wav",
	"boss_roar": "res://assets/audio/boss_roar.wav",
	"combo_milestone": "res://assets/audio/combo_milestone.wav",
	"boomerang_catch": "res://assets/audio/boomerang_catch.wav",
	"explosion": "res://assets/audio/explosion.wav",
	"ui_click": "res://assets/audio/ui_click.wav",
	"gacha_ssr": "res://assets/audio/gacha_ssr.wav",
	"gacha_sr": "res://assets/audio/gacha_sr.wav",
	"gacha_open": "res://assets/audio/gacha_open.wav"
}
const SFX_ALIASES: Dictionary = {
	"attack_hit": "hit",
	"level_up": "upgrade",
	"recruit": "contract",
	"hurt": "hit",
	"boss": "boss_roar",
	"ui": "ui_click"
}
const SFX_COOLDOWNS: Dictionary = {
	"fire": 0.07,
	"hit": 0.045,
	"critical_impact": 0.20,
	"upgrade": 0.08,
	"contract": 0.12,
	"elite": 0.8,
	"death": 1.0,
	"pulse": 0.18,
	"pickup": 0.025,
	"kill_thump": 0.055,
	"combo": 0.18,
	"footstep": 0.045,
	"boss_roar": 1.2,
	"combo_milestone": 0.8,
	"boomerang_catch": 0.12,
	"explosion": 0.11,
	"ui_click": 0.035,
	"cleave": 0.2,
	"cleave_heavy": 0.3,
	"boss_volley": 0.35,
	"boss_phase": 1.0,
	"elite_cast": 0.28,
	"enemy_shot": 0.14,
	"gacha_roll": 0.25,
	"gacha_ssr": 0.20,
	"gacha_sr": 0.12,
	"gacha_open": 0.04
}
const PITCH_JITTER_SFX := {
	"fire": 0.07,
	"hit": 0.09,
	"kill_thump": 0.08,
	"pickup": 0.06,
	"explosion": 0.08,
	"footstep": 0.10,
	"enemy_shot": 0.08,
	"elite_cast": 0.05,
}

var master_volume: float = 0.75
var muted: bool = false
var music_enabled: bool = true
var sfx_enabled: bool = true
var unlocked: bool = false
var unlock_mouse_button := 0
var unlock_touch_index := -1
var unlock_keycode := 0
var unlock_joy_button := -1
var unlock_joy_device := -1
var unlock_emulation_until := 0
var unlock_emulated_mouse_pending_touch := false
var players: Array[AudioStreamPlayer] = []
var next_player_index: int = 0
var last_play_msec: Dictionary = {}
var sfx_streams: Dictionary = {}
var audio_runtime_enabled: bool = true
var music_player: AudioStreamPlayer = null
var music_target_db: float = -80.0
var current_bgm_key: String = ""
var bgm_streams: Dictionary = {}
var _web_audio_epoch: int = 0
var _web_audio_check_timer: float = 0.0


func _ready() -> void:
	save_path=preload("res://scripts/services/qa_bridge.gd").save_path(SAVE_PATH)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	audio_runtime_enabled = not _is_headless_runtime()
	if not audio_runtime_enabled:
		_apply_bus_settings()
		return
	_load_streams()
	_build_player_pool()
	_build_music_player()
	_apply_bus_settings()
	get_tree().node_added.connect(_on_scene_node_added)
	call_deferred("_bind_existing_ui_buttons")


func _input(event: InputEvent) -> void:
	if _consume_unlock_tail(event):
		get_viewport().set_input_as_handled()
		return
	if unlocked:
		# iOS Safari often ignores AudioContext.resume() during touchstart; retry on touchend/mouseup.
		if OS.has_feature("web") and ((event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and not event.pressed)):
			_resume_web_audio(false)
		return
	if _is_unlock_event(event):
		# The audio signal hides the start gate during _input, before GUI input.
		# Consume this gate gesture first so it cannot press the newly exposed
		# summon/equipment button. Menu gestures without a gate keep their action.
		if _visible_unlock_gate():
			_arm_unlock_tail(event)
			get_viewport().set_input_as_handled()
		unlock_audio()


func _visible_unlock_gate() -> bool:
	if not OS.has_feature("web") or not is_instance_valid(GameManager.arena):
		return false
	var hud := GameManager.arena.get_node_or_null("HUD")
	return is_instance_valid(hud) and is_instance_valid(hud.audio_prompt_button) and hud.audio_prompt_button.is_visible_in_tree()


func _arm_unlock_tail(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		# Wheel pulses have no matching release event.
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]:
			unlock_mouse_button = event.button_index
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			# Web may deliver the emulated mouse BEFORE its raw ScreenTouch.
			unlock_emulated_mouse_pending_touch = true
			unlock_emulation_until = Time.get_ticks_msec() + 600
	elif event is InputEventScreenTouch:
		unlock_touch_index = event.index
		unlock_emulation_until = Time.get_ticks_msec() + 600
	elif event is InputEventKey:
		unlock_keycode = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	elif event is InputEventJoypadButton:
		unlock_joy_button = event.button_index
		unlock_joy_device = event.device


func _consume_unlock_tail(event: InputEvent) -> bool:
	if event is InputEventScreenTouch and event.pressed and unlock_emulated_mouse_pending_touch and Time.get_ticks_msec() <= unlock_emulation_until:
		unlock_touch_index = event.index
		unlock_emulated_mouse_pending_touch = false
		return true
	if event is InputEventMouseButton and unlock_mouse_button != 0 and event.button_index == unlock_mouse_button:
		if not event.pressed: unlock_mouse_button = 0
		return true
	if event is InputEventMouseMotion and unlock_mouse_button != 0:
		return true
	if event is InputEventScreenTouch and event.index == unlock_touch_index:
		if not event.pressed:
			unlock_touch_index = -1
			unlock_emulation_until = Time.get_ticks_msec() + 600
		return true
	if event is InputEventScreenDrag and event.index == unlock_touch_index:
		return true
	if event is InputEventScreenTouch and event.pressed and unlock_touch_index == -1:
		# A new real touch owns its own emulated mouse events, even if it starts
		# immediately after the unlock tap.
		unlock_emulation_until = 0
		unlock_emulated_mouse_pending_touch = false
	# Godot can emit a mouse press/release for the touch that opened audio.
	# Suppress only emulated events; a subsequent real mouse click still works.
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec() <= unlock_emulation_until:
		if event is InputEventMouseButton and not event.pressed: unlock_emulation_until = 0
		return true
	if event is InputEventKey and unlock_keycode != 0 and (event.physical_keycode == unlock_keycode or event.keycode == unlock_keycode):
		if not event.pressed: unlock_keycode = 0
		return true
	if event is InputEventJoypadButton and event.device == unlock_joy_device and event.button_index == unlock_joy_button:
		if not event.pressed: unlock_joy_button = -1
		return true
	return false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		unlock_mouse_button = 0
		unlock_touch_index = -1
		unlock_keycode = 0
		unlock_joy_button = -1
		unlock_joy_device = -1
		unlock_emulation_until = 0
		unlock_emulated_mouse_pending_touch = false
	elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_apply_bus_settings()
		if OS.has_feature("web"):
			_resume_web_audio(false)
		if music_player != null and not ad_audio_paused and music_enabled and not muted and master_volume > 0.001:
			music_player.stream_paused = false


func _exit_tree() -> void:
	for player in players:
		if player != null and is_instance_valid(player):
			player.stop()
			player.stream = null
	players.clear()
	sfx_streams.clear()


func _resume_web_audio(force: bool = false) -> void:
	if not OS.has_feature("web"):
		return
	if force:
		JavaScriptBridge.eval("window.CrackveilAudio && window.CrackveilAudio.unlock()", true)
	else:
		JavaScriptBridge.eval("window.CrackveilAudio && window.CrackveilAudio.resumeIfSuspended()", true)


func unlock_audio() -> void:
	_resume_web_audio(true)
	if unlocked:
		return
	unlocked = true
	audio_unlocked.emit()
	play_sfx("upgrade", true, -18.0)


func is_audio_unlocked() -> bool:
	return unlocked


func play_sfx(sfx_id: String, bypass_lock: bool = false, gain_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not audio_runtime_enabled:
		return
	var resolved_id := _resolve_sfx_id(sfx_id)
	if not sfx_streams.has(resolved_id):
		return
	if OS.has_feature("web") and not unlocked and not bypass_lock:
		return
	if muted or ad_audio_paused or not sfx_enabled or master_volume <= 0.001:
		return
	if not _cooldown_ready(resolved_id):
		return
	var player := _acquire_player()
	if player == null:
		return
	player.stream = sfx_streams[resolved_id] as AudioStream
	if player.stream == null:
		return
	player.volume_db = gain_db
	var final_pitch := pitch_scale
	if PITCH_JITTER_SFX.has(resolved_id):
		var jitter := float(PITCH_JITTER_SFX[resolved_id])
		final_pitch *= randf_range(1.0 - jitter, 1.0 + jitter)
	if resolved_id in ["pickup", "kill_thump"] and GameManager != null and GameManager.has_method("get_combo_count"):
		final_pitch += minf(0.18, float(GameManager.get_combo_count()) * 0.003)
	player.pitch_scale = clamp(final_pitch, 0.4, 2.2)
	player.play()


func set_master_volume(value: float) -> void:
	master_volume = clamp(value, 0.0, 1.0)
	_apply_bus_settings()
	_save_settings()
	settings_changed.emit()


func set_muted(value: bool) -> void:
	muted = value
	_apply_bus_settings()
	_save_settings()
	settings_changed.emit()


var ad_audio_paused: bool = false


func set_ad_audio_paused(paused: bool) -> void:
	ad_audio_paused = paused
	if music_player != null:
		music_player.stream_paused = paused
	if not paused:
		_apply_bus_settings()
		if OS.has_feature("web"):
			_resume_web_audio(false)


func set_music_enabled(value: bool) -> void:
	music_enabled = value
	_save_settings()
	settings_changed.emit()


func set_sfx_enabled(value: bool) -> void:
	sfx_enabled = value
	_save_settings()
	settings_changed.emit()


func bgm_key_for_context(stage_id: String, special_mode: String = "") -> String:
	if special_mode in ["world_boss", "spire", "special_trial", "daily_rift"]:
		return "bgm_boss"
	match stage_id:
		"garden", "bloom":
			return "bgm_grove"
		"ember", "forge":
			return "bgm_forge"
		"storm", "frost":
			return "bgm_storm"
		"dunes", "tide":
			return "bgm_ruins"
		_:
			return "bgm_default"


func _get_or_build_bgm_stream(key: String) -> AudioStream:
	if bgm_streams.has(key):
		return bgm_streams[key] as AudioStream
	if key == "bgm_default":
		var stream := load(BATTLE_MUSIC_PATH) as AudioStream
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		if stream != null:
			bgm_streams[key] = stream
			return stream
	if BIOME_BGM_PATHS.has(key):
		var path := str(BIOME_BGM_PATHS[key])
		var loaded: AudioStream = null
		if ResourceLoader.exists(path):
			loaded = load(path) as AudioStream
		if loaded == null and FileAccess.file_exists(path):
			loaded = AudioStreamWAV.load_from_file(path)
		if loaded is AudioStreamWAV:
			var wav := loaded as AudioStreamWAV
			if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
			if wav.loop_end <= 0:
				var total_frames := int(round(wav.get_length() * float(wav.mix_rate)))
				if total_frames <= 0 and wav.data.size() > 0:
					var bytes_per_frame := 4 if wav.stereo else 2
					total_frames = int(wav.data.size() / bytes_per_frame)
				if total_frames > 0:
					wav.loop_end = total_frames
		if loaded != null:
			bgm_streams[key] = loaded
			return loaded
	var synth := _make_biome_bgm_stream(key)
	bgm_streams[key] = synth
	return synth


func _make_biome_bgm_stream(key: String) -> AudioStreamWAV:
	# 8-second seamless musical loop (11025 Hz mono 16-bit ~= 176 KB RAM)
	var rate := 11025
	var dur := 8.0
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var chords: Array = []
	var tempo_hz := 2.0
	match key:
		"bgm_grove":
			# Bright D major fantasy arpeggio
			chords = [[293.66, 369.99, 440.0], [246.94, 293.66, 369.99], [196.0, 246.94, 293.66], [220.0, 277.18, 329.63]]
			tempo_hz = 2.0
		"bgm_forge":
			# Driving E minor industrial pulse
			chords = [[164.81, 196.0, 246.94], [146.83, 174.61, 220.0], [130.81, 164.81, 196.0], [146.83, 185.0, 220.0]]
			tempo_hz = 2.5
		"bgm_storm":
			# Crystalline A minor fast arpeggio
			chords = [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66], [164.81, 196.0, 246.94]]
			tempo_hz = 3.0
		"bgm_ruins":
			# Atmospheric D Phrygian desert/ocean pad
			chords = [[146.83, 155.56, 220.0], [130.81, 155.56, 196.0], [116.54, 146.83, 174.61], [146.83, 174.61, 220.0]]
			tempo_hz = 2.0
		_:
			# Epic G minor Boss / Trial theme
			chords = [[196.0, 233.08, 293.66], [155.56, 196.0, 233.08], [174.61, 207.65, 261.63], [146.83, 185.0, 220.0]]
			tempo_hz = 3.0
	for i in range(frames):
		var t := float(i) / float(rate)
		var bar := int(floor(t / 2.0)) % chords.size()
		var chord: Array = chords[bar]
		var root_f := float(chord[0])
		var mid_f := float(chord[1])
		var top_f := float(chord[2])
		var step_idx := int(floor(t * tempo_hz * 2.0)) % 4
		var arp_f := root_f * 2.0 if step_idx == 0 else (mid_f * 2.0 if step_idx == 1 else (top_f * 2.0 if step_idx == 2 else mid_f * 2.0))
		var beat_frac := fmod(t * tempo_hz * 2.0, 1.0)
		var arp_env := pow(1.0 - beat_frac, 2.0)
		var pulse_env := 0.55 + 0.45 * sin(TAU * tempo_hz * t)
		var pad := (sin(TAU * root_f * 0.5 * t) * 0.32 + sin(TAU * root_f * t) * 0.18 + sin(TAU * mid_f * t) * 0.12) * pulse_env
		var arp := sin(TAU * arp_f * t) * 0.24 * arp_env
		# Smooth loop seam fade (first/last 20ms)
		var seam := 1.0
		if t < 0.02:
			seam = t / 0.02
		elif t > dur - 0.02:
			seam = (dur - t) / 0.02
		var v := clampi(int(round((pad + arp) * seam * 14000.0)), -32767, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	wav.data = data
	return wav


func _build_music_player() -> void:
	var stream := _get_or_build_bgm_stream("bgm_default")
	if stream == null:
		return
	current_bgm_key = "bgm_default"
	music_player = AudioStreamPlayer.new()
	music_player.name = "BattleMusic"
	music_player.bus = BUS_NAME
	music_player.stream = stream
	music_player.volume_db = -80.0
	add_child(music_player)


func _process(delta: float) -> void:
	if music_player == null:
		return
	var in_battle := GameManager.game_running and not GameManager.is_game_over
	var in_menu := not GameManager.game_running and not GameManager.is_game_over
	var want := (in_battle or in_menu) and not muted and not ad_audio_paused and music_enabled and master_volume > 0.001
	if OS.has_feature("web") and not unlocked:
		want = false
	if want:
		var desired_key := bgm_key_for_context(str(GameManager.selected_stage_id), str(GameManager.special_mode)) if in_battle else "bgm_menu"
		var web_resumed := false
		if OS.has_feature("web"):
			_web_audio_check_timer += delta
			if _web_audio_check_timer >= 0.25:
				_web_audio_check_timer = 0.0
				var epoch := int(JavaScriptBridge.eval("window.CrackveilAudio ? window.CrackveilAudio.epoch() : 0", true))
				if epoch != _web_audio_epoch:
					_web_audio_epoch = epoch
					web_resumed = true
		if desired_key != current_bgm_key or web_resumed:
			current_bgm_key = desired_key
			music_player.stream = _get_or_build_bgm_stream(desired_key)
			music_player.volume_db = -36.0
			music_player.stop()
			music_player.play()
	music_target_db = (BATTLE_MUSIC_DB if in_battle else MENU_MUSIC_DB) if want else -80.0
	if want and not music_player.playing:
		music_player.volume_db = -40.0
		music_player.play()
	var step := 60.0 * delta / MUSIC_FADE_SECONDS
	music_player.volume_db = move_toward(music_player.volume_db, music_target_db, step)
	if not want and music_player.playing and music_player.volume_db <= -60.0:
		music_player.stop()


func is_battle_music_playing() -> bool:
	return music_player != null and music_player.playing


func _build_player_pool() -> void:
	for child in get_children():
		child.queue_free()
	players.clear()
	for index in range(PLAYER_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%d" % index
		player.bus = BUS_NAME
		add_child(player)
		players.append(player)


func _load_streams() -> void:
	sfx_streams.clear()
	for sfx_id in SFX_PATHS.keys():
		var path := str(SFX_PATHS[sfx_id])
		var stream := load(path) as AudioStream
		if stream == null:
			stream = AudioStreamWAV.load_from_file(path)
		if stream == null:
			stream = _make_procedural_stream(str(sfx_id))
		if stream != null:
			sfx_streams[str(sfx_id)] = stream
	for alias_id in SFX_ALIASES.keys():
		var target_id := str(SFX_ALIASES[alias_id])
		if not sfx_streams.has(alias_id) and sfx_streams.has(target_id):
			sfx_streams[str(alias_id)] = sfx_streams[target_id]
	# Authored in code, so these two short transients require no download and
	# never silently fall back to the old high-pitched pulse tone.
	sfx_streams["cleave"] = _make_cleave_stream(false)
	sfx_streams["cleave_heavy"] = _make_cleave_stream(true)
	sfx_streams["boss_volley"] = _make_combat_synth_stream("boss_volley")
	sfx_streams["boss_phase"] = _make_combat_synth_stream("boss_phase")
	sfx_streams["elite_cast"] = _make_combat_synth_stream("elite_cast")
	sfx_streams["enemy_shot"] = _make_combat_synth_stream("enemy_shot")
	sfx_streams["gacha_roll"] = _make_combat_synth_stream("gacha_roll")
	if not sfx_streams.has("gacha_ssr"):
		sfx_streams["gacha_ssr"] = _make_combat_synth_stream("gacha_ssr")
	if not sfx_streams.has("gacha_sr"):
		sfx_streams["gacha_sr"] = _make_combat_synth_stream("gacha_sr")
	if not sfx_streams.has("gacha_open"):
		sfx_streams["gacha_open"] = _make_combat_synth_stream("gacha_open")


func _make_combat_synth_stream(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.14 if kind == "enemy_shot" else (0.24 if kind == "elite_cast" else (0.34 if kind == "boss_volley" else 0.52))
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / float(maxi(1, frames - 1))
		var env := sin(minf(1.0, t * 8.0) * PI * 0.5) * pow(1.0 - t, 1.6)
		var freq := 420.0
		var sample := 0.0
		match kind:
			"enemy_shot":
				freq = lerpf(580.0, 220.0, t)
				phase += TAU * freq / float(rate)
				sample = sin(phase) * 0.42 + sin(phase * 2.0) * 0.14
			"elite_cast":
				freq = lerpf(320.0, 880.0, t)
				phase += TAU * freq / float(rate)
				sample = sin(phase) * 0.45 + sin(phase * 1.5) * 0.22
			"boss_volley":
				freq = lerpf(190.0, 95.0, t)
				phase += TAU * freq / float(rate)
				sample = sin(phase) * 0.55 + sin(phase * 3.0) * 0.20
			"gacha_roll":
				freq = lerpf(280.0, 960.0, t)
				phase += TAU * freq / float(rate)
				sample = sin(phase) * 0.40 + sin(phase * 1.5) * 0.24
			"gacha_ssr":
				# Radiant golden major-9th chime
				var s1 := sin(TAU * 523.25 * float(i) / float(rate))
				var s2 := sin(TAU * 659.25 * float(i) / float(rate))
				var s3 := sin(TAU * 783.99 * float(i) / float(rate))
				var s4 := sin(TAU * 1174.66 * float(i) / float(rate))
				sample = (s1 + s2 + s3 + s4 * 0.7) * 0.25
			"gacha_sr":
				var p1 := sin(TAU * 440.0 * float(i) / float(rate))
				var p2 := sin(TAU * 659.25 * float(i) / float(rate))
				sample = (p1 + p2) * 0.35
			"gacha_open":
				freq = lerpf(720.0, 1180.0, t)
				phase += TAU * freq / float(rate)
				sample = sin(phase) * 0.42
			_:
				# boss_phase: deep resonant power surge
				freq = lerpf(110.0, 260.0, t)
				phase += TAU * freq / float(rate)
				sample = sin(phase) * 0.58 + sin(phase * 2.0) * 0.26 + sin(phase * 0.5) * 0.22
		var v := clampi(int(round(sample * env * 22000.0)), -32767, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _resolve_sfx_id(sfx_id: String) -> String:
	if sfx_streams.has(sfx_id):
		return sfx_id
	return str(SFX_ALIASES.get(sfx_id, sfx_id))


func _make_procedural_stream(sfx_id: String) -> AudioStream:
	var sample_rate := 22050
	var duration := 0.16
	var base_freq := 520.0
	match sfx_id:
		"hit", "attack_hit", "hurt":
			duration = 0.09
			base_freq = 190.0
		"upgrade", "level_up":
			duration = 0.24
			base_freq = 660.0
		"contract", "recruit":
			duration = 0.18
			base_freq = 440.0
		"boss_roar", "boss":
			duration = 0.34
			base_freq = 96.0
		"ui_click", "ui":
			duration = 0.045
			base_freq = 880.0
	var sample_count := int(float(sample_rate) * duration)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for index in range(sample_count):
		var t := float(index) / float(sample_rate)
		var decay := pow(1.0 - float(index) / maxf(1.0, float(sample_count)), 2.2)
		var wave := sin(TAU * base_freq * t) * 0.52 + sin(TAU * base_freq * 1.51 * t) * 0.22
		var value := int(clamp(wave * decay * 24000.0, -32768.0, 32767.0))
		if value < 0:
			value = 65536 + value
		data[index * 2] = value & 0xFF
		data[index * 2 + 1] = (value >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


func _make_cleave_stream(heavy: bool) -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.21 if heavy else 0.12
	var sample_count := int(float(sample_rate) * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for index in range(sample_count):
		var t := float(index) / float(sample_rate)
		var progress := t / duration
		var envelope := minf(1.0, t / 0.003) * pow(1.0 - progress, 2.4)
		# A dry downward blade swish, then a low, brief contact thump. The
		# deterministic noise does not touch the seeded gameplay RNG.
		var noise := fposmod(sin(float(index) * 12.9898 + 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
		var swish := sin(TAU * (1380.0 * t - 2450.0 * t * t)) * 0.14 + noise * 0.26
		var contact_t := maxf(0.0, t - 0.012)
		var bass := sin(TAU * ((74.0 if heavy else 120.0) * contact_t - 70.0 * contact_t * contact_t)) * exp(-contact_t * (24.0 if heavy else 42.0))
		var wave := (swish + bass * (0.58 if heavy else 0.36)) * envelope
		var sample := int(clampf(wave * 29000.0, -32767.0, 32767.0))
		if sample < 0:
			sample += 65536
		pcm[index * 2] = sample & 0xFF
		pcm[index * 2 + 1] = (sample >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _acquire_player() -> AudioStreamPlayer:
	for player in players:
		if player != null and not player.playing:
			return player
	if players.is_empty():
		return null
	var player := players[next_player_index % players.size()]
	next_player_index += 1
	player.stop()
	return player


func _cooldown_ready(sfx_id: String) -> bool:
	var now := Time.get_ticks_msec()
	var cooldown_msec := int(round(float(SFX_COOLDOWNS.get(sfx_id, 0.0)) * 1000.0))
	var last := int(last_play_msec.get(sfx_id, -1000000))
	if now - last < cooldown_msec:
		return false
	last_play_msec[sfx_id] = now
	return true


func _apply_bus_settings() -> void:
	var bus_index := AudioServer.get_bus_index(BUS_NAME)
	if bus_index < 0:
		return
	AudioServer.set_bus_mute(bus_index, muted)
	var safe_volume: float = max(master_volume, 0.001)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(safe_volume))


func _load_settings() -> void:
	var config := ConfigFile.new()
	if SAFE_CONFIG.fetch(config, save_path) != OK:
		return
	master_volume = clamp(float(config.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	muted = bool(config.get_value("audio", "muted", muted))
	music_enabled = bool(config.get_value("audio", "music_enabled", music_enabled))
	sfx_enabled = bool(config.get_value("audio", "sfx_enabled", sfx_enabled))


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "muted", muted)
	config.set_value("audio", "music_enabled", music_enabled)
	config.set_value("audio", "sfx_enabled", sfx_enabled)
	if not SAFE_CONFIG.store(config, save_path):
		printerr("AUDIO_SETTINGS_SAVE_FAIL")
		if GameManager != null and GameManager.has_method("announce"):
			GameManager.announce("音量沒存好，請看看手機空間夠不夠。")


func _is_headless_runtime() -> bool:
	return DisplayServer.get_name().to_lower() == "headless"


func _is_unlock_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventMouseButton:
		return event.pressed
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventJoypadButton:
		return event.pressed
	return false


func _on_scene_node_added(node: Node) -> void:
	_bind_ui_button(node)


func _bind_existing_ui_buttons() -> void:
	var root := get_tree().root
	if root == null:
		return
	_bind_ui_buttons_recursive(root)


func _bind_ui_buttons_recursive(node: Node) -> void:
	_bind_ui_button(node)
	for child in node.get_children():
		_bind_ui_buttons_recursive(child)


func _bind_ui_button(node: Node) -> void:
	if not node is BaseButton:
		return
	var button := node as BaseButton
	if not button.pressed.is_connected(_on_ui_button_pressed):
		button.pressed.connect(_on_ui_button_pressed)


func _on_ui_button_pressed() -> void:
	play_sfx("ui_click", false, -8.0)
