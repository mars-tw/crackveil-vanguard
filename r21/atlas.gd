extends Control
## 放在戰鬥 CanvasLayer 的最上層，保留右上角暫停鍵。地圖只讀取本趟紀錄。
signal expanded_changed(open: bool)
signal destination(id:int)
var _floor:=-1
var _dest:=-1
var _stones:Array[int]=[]

const UI := "res://art/ui/"
const GLOW := "res://art/fx/glow.png"
const CLOUDS := "res://art/fx/clouds.webp"
const GOLD := Color("ffdc93")
const ICE := Color("a1f6f0")
const IVORY := Color("fff5d9")
const ICONS := {
	"player": UI + "mark_up.png",
	"spawn": UI + "ic_lantern.png",
	"camp": "res://r13/art/beacon.webp",
	"pack": "res://r13/art/s01.webp",
	"event": "res://r13/art/bell.webp",
	"chest": "res://r13/art/c03.webp",
	"elite": "res://r13/art/nest.webp",
	"key": UI + "ic_lock.png",
	"portal": "res://r13/art/s10.webp",
	"stairs": "res://r13/art/d03_open.webp",
	"ascent": "res://r13/art/d03_open.webp",
	"exit": "res://r13/art/d04_open.webp",
	"vault": "res://r13/art/d01_open.webp",
	"mini": "res://art/hero/icons/boss_moon.png",
	"boss": "res://art/hero/icons/ad_relic_crown_eternity.png",
}
const LEGEND := [
	["player", "你在這裡"], ["?", "未探索"],
	["spawn", "起點"], ["camp", "營火"],
	["pack", "怪群"], ["elite", "精英巢"],
	["event", "事件"], ["chest", "寶箱"],
	["key", "鑰匙"], ["portal", "傳送石"],
	["mini", "小王"], ["boss", "首領"],
]
const MINI := Vector2(202, 158)
const PROJECTION := Vector2(1.0, -0.725)
var expanded := false
var recorder: Callable
var world: Node2D
var _font: Font
var _panel := NinePatchRect.new()
var _chart := Control.new()
var _labels := Control.new()
var _area := Rect2()
var _close := Rect2()
var _positions := {}
var _bounds := Rect2()
var _images := {}
var _last: Array = []
var _held := -2
var _start := Vector2.ZERO

func setup(source: Node2D) -> void:
	world = source
	_font = world.font_face() if world.has_method("font_face") else get_theme_default_font()
	if not _panel.get_parent():
		mouse_filter = MOUSE_FILTER_IGNORE
		for child: Control in [_panel, _chart, _labels]:
			child.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(child)
		_panel.texture = _art(UI + "panel.png")
		_panel.scale = Vector2.ONE * 0.5
		_chart.clip_contents = true
		_chart.draw.connect(_paint_map)
		_labels.draw.connect(_paint_labels)
		visibility_changed.connect(_visibility)
	_floor=-1
	_bounds_for_floor()
	_last.clear()
	_held=-2
	set_expanded(false)

func _bounds_for_floor() -> void:
	_floor=int(world.below())
	_positions.clear()
	_stones.clear()
	for n: Dictionary in world.route.nodes:
		if int(n.get("below",false))!=_floor:continue
		if n.kind=="portal":_stones.append(int(n.id))
		var p := Vector2(n.x, n.y) * PROJECTION
		_bounds = Rect2(p, Vector2.ZERO) if _positions.is_empty() else _bounds.expand(p)
		_positions[int(n.id)] = p
	_bounds = _bounds.grow(38.0)

func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()

func _visibility() -> void:
	_held = -2
	if not is_visible_in_tree() and expanded:
		set_expanded(false)

func set_expanded(open: bool) -> void:
	var changed := expanded != open
	expanded = open
	_layout()
	if changed:
		expanded_changed.emit(open)

func _layout() -> void:
	if not is_inside_tree() or not is_instance_valid(world):
		return
	size = get_viewport_rect().size
	var pad := 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		if win.x > 0 and safe.size.x > 0:
			pad = maxf(safe.position.x, win.x - safe.end.x) * size.x / win.x
	var space := size - Vector2(pad * 2.0, 0)
	var k := minf(space.x / 1176.0, space.y / 720.0)

	var box := MINI
	if expanded:
		box = (space / k - Vector2(32, 28)).min(Vector2(1400, 948))
		_area = Rect2((size - box * k) * 0.5, box * k)
	else:
		k = minf(k, 1.0)
		_area = Rect2(Vector2(size.x - pad - (116 + MINI.x) * k, 10 * k), MINI * k)
	_panel.position = _area.position
	_panel.size = box * 2
	_panel.scale = Vector2.ONE * k * 0.5
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		_panel.set_patch_margin(side, 88 if expanded else 48)
	_labels.position = _area.position
	_labels.size = box
	_labels.scale = Vector2.ONE * k
	var inset := Vector2(34, 32) if expanded else Vector2(10, 10)
	_chart.position = _area.position + inset * k
	_chart.size = box - inset * 2.0 - (Vector2(422, 0) if expanded else Vector2(0, 26))
	_chart.scale = Vector2.ONE * k
	_close = Rect2(_area.end.x - 113 * k, _area.position.y, 113 * k, 108 * k)
	_last.clear()
	refresh()

## 移動時只重畫縮圖，原始大圖的分塊載入由場景管理。
func refresh() -> void:
	if not is_instance_valid(world) or not is_inside_tree() or _positions.is_empty():
		return
	if _floor!=int(world.below()):_bounds_for_floor()
	var p: Vector2 = world.player
	var state := [(p * 4.0).round(), world.seen.size(), world.visited.size(),
		world.crossed.size(), world.done.size(), world.boss_ready, int(world.energy)]
	if state != _last:
		_last = state
		_chart.queue_redraw()
		_labels.queue_redraw()

func _art(path: String) -> Texture2D:
	if not _images.has(path):
		_images[path] = world.tex(path)
	return _images[path]


func capture(callback: Callable) -> void:
	if not callback.is_valid() or not is_instance_valid(world) or recorder.is_valid():
		return
	recorder = callback
	_image(_panel, _panel.texture, Rect2(Vector2.ZERO, _panel.size), Color.WHITE)
	_paint_map()
	_paint_labels()
	recorder = Callable()

func _image(layer: Control, tex: Texture2D, rect: Rect2, tint: Color) -> void:
	if recorder.is_valid():
		recorder.call("image", layer, tex, rect, tint)
	else:
		layer.draw_texture_rect(tex, rect, false, tint)

func _picture(layer: Control, path: String, center: Vector2, extent: Vector2, tint := Color.WHITE) -> void:
	var tex := _art(path)
	if tex:
		_image(layer, tex, Rect2(center - extent * 0.5, extent), tint)

func _word(layer: Control, text: String, center: Vector2, px: int, ink: Color, width: float) -> void:
	var natural := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if natural > width:
		px = maxi(12, int(px * width / natural))
	if recorder.is_valid():
		var extent := Vector2(width, px)
		recorder.call("text", layer, text, Rect2(center - extent * 0.5, extent), ink)
		return
	var base := center + Vector2(-width * 0.5, (_font.get_ascent(px) - _font.get_descent(px)) * 0.5)
	layer.draw_string_outline(_font, base, text, HORIZONTAL_ALIGNMENT_CENTER, width, px, 5, Color("111126"))
	layer.draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_CENTER, width, px, ink)

func _pin(layer: Control, kind: String, p: Vector2, w: float, dim := false) -> void:
	if kind == "?":
		_word(layer, "？", p, int(w), GOLD, w * 1.4)
		return
	if not ICONS.has(kind):
		return
	var tint := Color("7e95adbc") if dim else Color.WHITE
	if kind == "player" or (kind == "boss" and not dim):
		var hue := Color(0.08, 1.0, 0.91, 0.94) if kind == "player" else Color(1.0, 0.38, 0.15, 0.88)
		_picture(layer, GLOW, p, Vector2.ONE * w * 2.4, hue)
		tint = Color(2.1, 2.2, 2.2)
	_picture(layer, ICONS[kind], p + Vector2(0, 1.5), Vector2.ONE * w * 1.1, Color("080716df"))
	_picture(layer, ICONS[kind], p, Vector2.ONE * w, tint)

func _paint_map() -> void:
	if not is_instance_valid(world) or _positions.is_empty():
		return
	var field := Rect2(Vector2.ZERO, _chart.size)
	var focus: Vector2 = world.player * PROJECTION
	var scale_px := minf(field.size.x / _bounds.size.x, field.size.y / _bounds.size.y) if expanded else 1.32
	var origin := field.get_center() - (_bounds.get_center() if expanded else focus) * scale_px
	_picture(_chart, CLOUDS, field.get_center(), field.size, Color("8295c3a8"))
	var visible_nodes := {}
	for n: Dictionary in world.route.nodes:
		var id := int(n.id)
		if not _positions.has(id):continue
		var found: bool = world.visited.has(id)
		
		if n.kind == "vault" and not found:
			continue
		if found:
			visible_nodes[id] = n
	for i in world.route.edges.size():
		var link: Dictionary = world.route.edges[i]
		var a := int(link.a)
		var b := int(link.b)
		if not world.crossed.has(i) or not visible_nodes.has(a) or not visible_nodes.has(b):
			continue
		var diff: Vector2 = _positions[b] - _positions[a]
		var at: Vector2 = origin + (_positions[a] + diff * 0.5) * scale_px
		if not field.grow(35).has_point(at):
			continue
		var passed: bool = world.crossed.has(i)
		var hue := Color(2.8, 2.6, 1.8) if passed else Color("9da9b9af")
		var sz := (Vector2(absf(diff.x)*.71,6) if absf(diff.x)>0 else Vector2(6,absf(diff.y)*.73)) * scale_px
		var road: Texture2D = world.thumb(world.route.nodes[a].tile)
		if road:
			_image(_chart, road, Rect2(at - sz * 0.5, sz), hue)
	for id: int in visible_nodes:
		var n: Dictionary = visible_nodes[id]
		var p: Vector2 = origin + _positions[id] * scale_px
		if not field.grow(36).has_point(p):
			continue
		var found: bool = world.visited.has(id)
		var tile: Texture2D = world.thumb(n.tile)
		var span := Vector2(n.width, n.height*.725) * scale_px
		if tile:
			var tint := Color(1.4, 1.4, 1.4) if found else Color("929bbf88")
			_image(_chart, tile, Rect2(p - span * 0.5, span), tint)
		var kind := str(n.kind)
		if kind=="camp":p=origin+Vector2(n.at[0],n.at[1])*PROJECTION*scale_px
		if (kind=="boss" and not world.boss_ready) or (not found and not (kind == "boss" and world.boss_ready)):
			kind = "?"
		var spent: bool = world.done.has(id) and kind not in ["portal", "spawn", "camp"]
		if spent and kind == "pack":
			continue
		var w := clampf(16.0 * scale_px, 19, 32)
		if kind == "boss" and world.boss_ready:
			w *= 1.18
		_pin(_chart, kind, p, w, spent)
	_pin(_chart, "player", origin + focus * scale_px, 25.0 if expanded else 23.0)

func _paint_labels() -> void:
	if not is_instance_valid(world):
		return
	var box := _labels.size
	var nearby := INF
	var zone := ""
	var portal_count := 0
	var vault_found := false
	for n: Dictionary in world.route.nodes:
		var id := int(n.id)
		if n.kind == "portal" and world.done.has(id):
			portal_count += 1
		if not world.visited.has(id):
			continue
		if n.kind == "vault":
			vault_found = true
		var d := Vector2(n.x, n.y).distance_squared_to(world.player)
		if d < nearby and int(n.zone) >= 0 and int(n.zone) < world.route.zones.size():
			nearby = d
			zone = str(world.route.zones[int(n.zone)])
	if _floor==1:zone="地下迷宮"
	if not expanded:
		_word(_labels, zone + "　全圖", Vector2(box.x * 0.5, box.y - 22), 20, GOLD, box.x - 32)
		return
	_picture(_labels, UI + "close.png", Vector2(box.x - 58, 54), Vector2(64, 64))
	var x := box.x - 238
	var y := (box.y - 628.0) * 0.5
	_word(_labels, str(world.route.title), Vector2(x, y + 26), 35, GOLD, 292)
	_word(_labels, zone, Vector2(x, y + 74), 26, IVORY, 340)
	_picture(_labels, UI + "ribbon.png", Vector2(x, y + 133), Vector2(392, 61))
	var status := "首領已現身" if world.boss_ready else "裂隙能量　%d／100" % int(world.energy)
	if world.has_meta("chapter26"):status=world.get_meta("chapter26").status()
	_word(_labels, status, Vector2(x, y + 130), 26, GOLD, 318)
	var hint := "前往王冠標記，挑戰首領。" if world.boss_ready else "打怪集滿能量，首領就會現身。"
	if world.has_meta("chapter26"):
		hint=world.get_meta("chapter26").objective()
	if _floor==1:hint="清掉精英巢，再開寶箱、穿過藍門。"
	elif _at_stone():hint="點選已啟動的傳送石。"
	if _floor==0 and not _at_stone() and world.route.stage==1 and not world.boss_ready and world._source>=0:
		var k:=int(world._source)
		if k<world.route.boss:
			var delta:Vector2=_positions[k+1]-_positions[k]
			var where:="東" if delta.x>0 else "西" if delta.x<0 else "南" if delta.y>0 else "北"
			hint="沿主路往%s走。"%where+("找守鑰者拿鑰匙。" if world.energy>=72 else "打怪集能量。")
	_word(_labels, hint, Vector2(x, y + 184), 23, IVORY, 395)
	for j in LEGEND.size():
		var at := Vector2(x - 154 + (j % 2) * 193, y + 245 + floori(j * 0.5) * 46)
		_pin(_labels, LEGEND[j][0], at, 34)
		_word(_labels, LEGEND[j][1], at + Vector2(76, 0), 23, IVORY, 110)
	if _at_stone():
		for j in _stones.size():
			var id:=_stones[j]
			var active:bool=world.done.has(id)
			var mid:=_button(j).get_center()
			_picture(_labels,UI+"btn_side.png",mid,Vector2(127,80),Color.WHITE if active else Color(.53,.56,.64))
			var name_:String="所在地" if id==world.here else ("石碑 %d"%(j+1) if active else "未啟動")
			_word(_labels,name_,mid,23,GOLD if active else IVORY,108)
	elif vault_found:
		_pin(_labels, "vault", Vector2(x - 70, y + 518), 33)
		_word(_labels, "隱藏寶庫", Vector2(x + 10, y + 518), 23, GOLD, 140)
	else:
		_pin(_labels,"stairs",Vector2(x-72,y+518),36)
		_word(_labels,"地下階梯",Vector2(x+15,y+518),23,GOLD,130)
	_word(_labels,"已探索 %d 處　傳送石 %d 座"%[world.visited.size(),portal_count],Vector2(x,y+577),23,ICE,398)
	var foot:="靠近已啟動的石碑就能互傳。"
	if world.has_meta("chapter26") and not _at_stone():foot=world.get_meta("chapter26").rumour()
	_word(_labels,foot,Vector2(x,y+613),21,IVORY,386)

func _at_stone() -> bool:
	return world.here in _stones and world.done.has(world.here) and world.player.distance_to(world.point(world.route.nodes[world.here]))<=2.55

func _button(i:int) -> Rect2:
	return Rect2(Vector2(_labels.size.x-238+(i-1)*132,(_labels.size.y-628)*.5+521)-Vector2(65,42),Vector2(130,84))

func _stone_at(p:Vector2) -> int:
	if not expanded or not _at_stone():return -1
	var hit:Vector2=_labels.get_transform().affine_inverse()*p
	var k:=minf(_chart.size.x/_bounds.size.x,_chart.size.y/_bounds.size.y)
	for j in _stones.size():
		var id:=_stones[j]
		if not world.done.has(id) or id==world.here:continue
		var pos:Vector2=_chart.get_transform()*(_chart.size*.5+(_positions[id]-_bounds.get_center())*k)
		if _button(j).has_point(hit) or pos.distance_to(p)<23:return id
	return -1


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not is_instance_valid(world):
		return
	if expanded and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		set_expanded(false)
		return
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventScreenDrag or e is InputEventMouseMotion:
		if expanded or (_held != -2 and _held == (e.index if e is InputEventScreenDrag else -1)):
			get_viewport().set_input_as_handled()
		return
	if not (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT)):
		return
	var finger: int = e.index if e is InputEventScreenTouch else -1
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
	var target: bool = _close.has_point(p) or not _area.has_point(p) if expanded else _area.has_point(p)
	var dest:=_stone_at(p)
	if dest>=0:target=true
	if e.pressed:
		if not expanded and not target:
			return
		if target and _held == -2:
			_held = finger
			_start = p
			_dest=dest
	elif finger == _held:
		_held = -2
		if target and not e.canceled and _start.distance_to(p) < 28:
			if _dest>=0 and dest==_dest:
				set_expanded(false)
				destination.emit(dest)
			elif _dest==-1 and dest==-1:set_expanded(not expanded)
	elif not expanded:
		return
	get_viewport().set_input_as_handled()