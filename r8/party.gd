extends Node2D
## 只呈現遠征伺服器回報的座位與怪物。腳底位置在兩次快照間補間，
## 角色姿勢由職業骨架與怪物逐格圖集播放，沒有客戶端命中判定。
const Champion := preload("res://r8/champion.gd")
const Beast := preload("res://r8/beast.gd")
const SMALL := {10:"stone_hound", 11:"capital_crab", 12:"bell_bearer"}
const MOTION := ["idle","walk","attack","hurt","death"]
const LENGTH := {"idle":0.0, "walk":0.0, "attack":0.48, "hurt":0.17,
	"death":0.63, "dodge":0.22, "skill":0.50}

var _job := ""
var _pilot := ""
var _units: Dictionary = {}
var _time_ms := -1
var _interval := 0.10
var _age := 0.0
var _tag: Label
var _effects: Array[Sprite2D] = []
var _active := 0
const FX := {"shot":"r3/fx/ball","zone":"fx/crack","slam":"fx/crack","burst":"r3/fx/raise"}

func _effect(kind:String, x:float, y:float, radius:float, opacity:float) -> void:
	if _active >= _effects.size():
		var sprite := Sprite2D.new()
		add_child(sprite)
		_effects.append(sprite)
	var fx := _effects[_active]
	_active += 1
	fx.show()
	fx.texture = load("res://art/"+FX[kind]+".png")
	fx.position = _point([0,x,y])
	fx.z_index = 550 if kind=="shot" else 1
	fx.scale = Vector2(2.75,2.75 if kind=="shot" else 1.25)*radius / fx.texture.get_size()
	fx.modulate = Color(1,0.41,0.14,opacity) if kind=="zone" else Color(1,1,1,opacity)

func _signals(frame:Dictionary) -> void:
	_active = 0
	for shot in frame.get("shots",[]):
		_effect("shot",shot[0],shot[1],12,1)
	for zone in frame.get("zones",[]):
		_effect("zone",zone[0],zone[1],zone[2],clampf(1.0-float(zone[3])/1600.0,0.5,1.0))
	for fx in frame.get("fx",[]):
		if fx[4] in ["burst","slam"]: _effect(fx[4],fx[0],fx[1],fx[2],1.0)
	for i in range(_active,_effects.size()): _effects[i].hide()

func setup(job: String, pilot_id: String) -> void:
	for u in _units.values():
		u.root.queue_free()
	_units.clear()
	_job = job
	_pilot = pilot_id
	_time_ms = -1
	_age = 0.0
	if not _tag:
		_tag = Label.new()
		_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tag.add_theme_font_override("font",load("res://r8/Sans.ttf"))
		_tag.add_theme_font_size_override("font_size",20)
		_tag.add_theme_color_override("font_color",Color("ffe8a5"))
		_tag.add_theme_color_override("font_outline_color",Color("110f18"))
		_tag.add_theme_constant_override("outline_size",7)
		_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tag.size = Vector2(200,36)
		_tag.z_index = 600
		add_child(_tag)
	_tag.hide()

func _point(a: Array) -> Vector2:
	return Vector2(145.0 + 990.0*clampf(float(a[1])/720.0,0,1),
		230.0 + 300.0*clampf(float(a[2])/480.0,0,1))

func _spawn(id: String, kind: int, wave: int, at: Vector2) -> Dictionary:
	var pivot := Node2D.new()
	pivot.position = at
	add_child(pivot)
	var view: Node2D
	var player := kind < 4
	if player:
		var hero := Champion.new()
		pivot.add_child(hero)
		# 1.x 快照沒有隊友職業，隊友統一穿隊長的起始裝。
		hero.setup(_job if id == _pilot else "vanguard")
		hero.set_process(false)
		hero.scale = Vector2.ONE * (0.57 if id == _pilot else 0.50)
		view = hero
	else:
		var mob := Beast.new()
		pivot.add_child(mob)
		if kind == 16:
			mob.setup("lamp_warden" if wave == 2 else "moon_oni", 146.0)
		else:
			mob.setup(SMALL.get(kind,"stone_hound"), 83.0 if kind == 12 else 70.0)
		view = mob
	return {"root":pivot, "view":view, "player":player, "from":at, "to":at,
		"motion":"", "right":false}

func paint(frame: Dictionary) -> void:
	var now := int(frame.t)
	if now < _time_ms:
		return
	_interval = clampf(float(now-_time_ms)*0.001,0.05,0.15)
	_time_ms = now
	_signals(frame)
	_age = 0.0
	var seen := {}
	for a: Array in frame.actors:
		var id := str(a[0])
		var at := _point(a)
		seen[id] = true
		if not _units.has(id):
			_units[id] = _spawn(id, int(a[5]), int(frame.wave), at)
		var u: Dictionary = _units[id]
		u.from = u.root.position
		u.to = at
		var clip: String = MOTION[clampi(int(a[7]),0,4)]
		if u.player and clip != "death":
			if float(a[9]) > 2400:
				clip = "dodge"
			elif clip == "attack" and float(a[10]) > 4500:
				clip = "skill"
		var right := int(a[6]) > 0
		if u.player:
			# 循環姿勢可以只更新朝向。非循環姿勢等下一招才重啟。
			if u.motion != clip or (right != u.right and clip in ["idle","walk"]):
				u.view.pose(clip,right,LENGTH[clip])
		else:
			if u.motion != clip:
				u.view.pose(clip,LENGTH[clip])
			u.view.scale = Vector2(-1 if right else 1, 1)
		u.right = right
		u.motion = clip
		if id == _pilot:
			_tag.text = "自己  %d / %d" % [int(a[3]),int(a[4])] if int(a[3]) > 0 else "復活  %d 秒" % ceili(float(a[13])*0.001)
			_tag.show()
	for id in _units.keys():
		if not seen.has(id):
			_units[id].root.queue_free()
			_units.erase(id)
			if id == _pilot:
				_tag.hide()
	_place(0.0)

func _place(fraction: float) -> void:
	for id in _units:
		var u: Dictionary = _units[id]
		var pos: Vector2 = u.from.lerp(u.to,fraction)
		u.root.position = pos
		u.root.z_index = roundi(pos.y)
		if id == _pilot:
			_tag.position = (pos - Vector2(100,155)).round()

func advance(dt: float) -> void:
	_age += dt
	_place(minf(1.0,_age/_interval))
	for u in _units.values():
		u.view.advance(dt)
