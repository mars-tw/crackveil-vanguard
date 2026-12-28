extends Node
## 遊戲音樂音效總管（Godot 4.3 以上，4.7.2 實測）。設成 Autoload，名稱 AudioDirector。
## AudioDirector.load_set("res://audio/fantasy")
## AudioDirector.music("explore")   換場景音樂：自動等到下一小節，有過門就先播過門
## AudioDirector.play("hit_heavy")  同一音效自動換變化，不連續重複
## AudioDirector.ambience("amb_forest")
## 廣告前後呼叫 ad_begin()、ad_end()；暫停選單呼叫 set_dim(true)

signal music_changed(clip: String)
# 2.0 加的：逐格錄影時不出聲，只記「第幾秒、哪一聲、音量」，之後用 tools/mix.py 合成同一條聲軌
var tape: Array = []; var tape_t := -1.0
const CFG := "user://audio.cfg"
const BUS := {"Music": -2.0, "SFX": -3.0, "UI": -2.0, "Ambience": 0.0}   # 各匯流排的基準音量 dB；配樂比音效低，打擊才聽得清楚
var volume := {"Music": 1.0, "SFX": 1.0, "UI": 1.0, "Ambience": 1.0}   # 玩家設定 0～1
var _set := {}; var _clips := PackedStringArray(); var _streams := {}; var _last := {}; var _when := {}; var _busy := {}
var _music: AudioStreamPlayer; var _amb: AudioStreamPlayer; var _want := ""; var _duck := 0.0; var _dim := 0.0; var _fade := 0.0; var _ads := 0
var _duck_tween: Tween; var _fade_tween: Tween
var _duck_until := 0
var _duck_peak := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in BUS:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; AudioServer.add_bus_effect(0, lim)   # 最後一道防破音
	var c := ConfigFile.new()
	if c.load(CFG) == OK: for b: String in BUS: volume[b] = clampf(float(c.get_value("volume", b, 1.0)), 0.0, 1.0)
	_music = AudioStreamPlayer.new(); _music.bus = "Music"; add_child(_music)
	_amb = AudioStreamPlayer.new(); _amb.bus = "Ambience"; add_child(_amb)

func _process(_d: float) -> void:
	for b: String in BUS:
		var v: float = float(BUS[b]) + linear_to_db(maxf(float(volume[b]), 0.0001)) + _dim + _fade + (_duck if b == "Music" else 0.0)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), v)

var _folder:String
func load_set(dir: String) -> void:
	_folder=dir
	_set = (load(dir + "/audio.json") as JSON).data; _streams.clear(); _last.clear(); _clips.clear(); _music.stop(); _want = ""
	var it := AudioStreamInteractive.new(); it.clip_count = _set.music.size()
	for n: String in _set.music:
		var m: Dictionary = _set.music[n]; it.set_clip_name(_clips.size(), n); it.set_clip_stream(_clips.size(), _looped(load(dir + "/" + m.file + ".ogg"), m)); _clips.append(n)
	# 過門不要用 add_transition 的 filler 參數：4.7 會把過門後的新曲強制淡入 1 秒，第一個重拍會不見。改成過門曲播完自動接下一首。
	for b in _clips.size():
		if not _clips[b].begins_with("to_"):
			it.add_transition(AudioStreamInteractive.CLIP_ANY, b, AudioStreamInteractive.TRANSITION_FROM_TIME_NEXT_BAR, AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_CROSS, 4.0); continue
		var next := _clips.find(_clips[b].trim_prefix("to_")); it.set_clip_auto_advance(b, AudioStreamInteractive.AUTO_ADVANCE_ENABLED); it.set_clip_auto_advance_next_clip(b, next)
		it.add_transition(AudioStreamInteractive.CLIP_ANY, b, AudioStreamInteractive.TRANSITION_FROM_TIME_NEXT_BAR, AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_OUT, 1.0)
		it.add_transition(b, next, AudioStreamInteractive.TRANSITION_FROM_TIME_END, AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_DISABLED, 0.0)
	_music.stream = it

func _looped(src: AudioStream, m: Dictionary) -> AudioStream:
	var s := src.duplicate() as AudioStreamOggVorbis; s.loop = m.get("loop", true)
	if m: s.bpm = m.bpm; s.beat_count = int(m.beats); s.bar_beats = int(m.bar)
	return s

func music(clip: String) -> void:
	if clip == _want: return
	var via := "to_" + clip if _clips.has("to_" + clip) and _want != "boss" else clip; _want = clip
	if clip == "": _music.stop(); return
	if not _music.playing: (_music.stream as AudioStreamInteractive).initial_clip = _clips.find(clip); _music.play()
	else: (_music.get_stream_playback() as AudioStreamPlaybackInteractive).switch_to_clip_by_name(via)
	music_changed.emit(clip)

func ambient_stream(n:String) -> AudioStream:
	if not _streams.has(n):
		_streams[n]=_looped(load(_folder+"/"+_set.ambience[n].file+".ogg"),{})
	return _streams[n]

func ambience(n: String) -> void:
	if tape_t >= 0.0: tape.append([tape_t, "amb:" + n, 0]); return
	if n == "": _amb.stop(); return
	_amb.stream = ambient_stream(n); _amb.play()

## 挑一個和上次不同的變化。要有左右位置時，自己拿 pick() 的結果放進 AudioStreamPlayer2D／3D。
func pick(n: String) -> AudioStream:
	if not _streams.has(n):
		var sounds:Array[AudioStream]=[]
		for f:String in _set.sfx[n].files:sounds.append(load(_folder+"/"+f))
		_streams[n]=sounds
	var a: Array = _streams[n]; var i: int = randi() % a.size()
	if a.size() > 1 and i == int(_last.get(n, -1)): i = (i + 1 + randi() % (a.size() - 1)) % a.size()
	_last[n] = i; return a[i]

func play(n: String, db := 0.0) -> void:
	if _ads > 0 or not _set.get("sfx",{}).has(n): return
	if tape_t >= 0.0: tape.append([snappedf(tape_t, .001), n, snappedf(db, .1)]); return
	var e: Dictionary = _set.sfx[n]; var now := Time.get_ticks_msec() / 1000.0; var on: Array = _busy.get_or_add(n, [])
	if now - float(_when.get(n, -9.0)) < float(e.gap): return          # 同一瞬間連打十隻怪，只出一聲，不會爆音
	_when[n] = now
	if on.size() >= int(e.voices): var old: AudioStreamPlayer = on.pop_front(); old.queue_free()
	var p := AudioStreamPlayer.new(); p.stream = pick(n); p.bus = "UI" if n.begins_with("ui_") else "SFX"
	p.volume_db = db + randf_range(-e.gain, 0.0); p.pitch_scale = 1.0 + randf_range(-e.pitch, e.pitch); add_child(p); on.append(p)
	p.finished.connect(func() -> void: on.erase(p); p.queue_free()); p.play()
	if float(e.duck) > 0.0: duck(float(e.duck), p.stream.get_length() * 0.6)

## 短樂句或台詞出現時，配樂先讓開再慢慢回來。
func duck(db: float, hold: float) -> void:
	# 同幀的普通命中不可蓋掉暗金落地或首領預警的配樂讓位。
	var now := Time.get_ticks_msec()
	if now < _duck_until and db < _duck_peak: return
	_duck_peak = db
	_duck_until = now + ceili((hold + .08) * 1000.0)
	if _duck_tween: _duck_tween.kill()
	_duck_tween = create_tween(); _duck_tween.tween_property(self, "_duck", -db, 0.08); _duck_tween.tween_interval(hold); _duck_tween.tween_property(self, "_duck", 0.0, 0.8)

func set_dim(on: bool) -> void: _dim = -9.0 if on else 0.0
func set_volume(bus: String, v: float) -> void:
	volume[bus] = clampf(v, 0.0, 1.0); var c := ConfigFile.new()
	for b: String in BUS: c.set_value("volume", b, volume[b])
	c.save(CFG)

func ad_begin() -> void: _ads += 1; _hold(true)
func ad_end() -> void:
	_ads = maxi(0, _ads - 1)
	if _ads == 0: _hold(false)
func _hold(on: bool) -> void:
	_music.stream_paused = on; _amb.stream_paused = on
	for n: String in _busy: for p: AudioStreamPlayer in _busy[n]: p.stream_paused = on
	if not on: _fade_in()
func _fade_in() -> void:
	if _fade_tween: _fade_tween.kill()
	_fade = -40.0; _fade_tween = create_tween(); _fade_tween.tween_property(self, "_fade", 0.0, 0.5)

## iPhone 來電、Siri、鬧鐘、切到背景：引擎會先停掉音訊驅動，再送 FOCUS_OUT；結束時送 FOCUS_IN。播放位置不會跑掉，這裡只負責淡入。
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready() and _ads == 0: _fade_in()
