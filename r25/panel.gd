extends Control
signal changed
signal closed
const SKIN := preload("res://r25/skin.gd")
const PATHS := preload("res://r25/paths.gd")
var model: RefCounted
var skin: RefCounted
var selected := ""
var variant := 0
var targets := {}
var _finger := -99
var _held := ""
var _start := Vector2.ZERO
var _ghost: TextureRect
var _info := ""
var _reset := false
var _preview: RefCounted
var _width := 0.0
var _height := 0.0

func bind(profile: RefCounted) -> void:
	model = profile
	skin = SKIN.new(self)
	mouse_filter = MOUSE_FILTER_STOP
	if not resized.is_connected(refresh):
		resized.connect(refresh)
	_select(model.plan().bar[0])
	refresh()

func _select(id: String) -> void:
	selected = id if model.tree.nodes.has(id) else model.tree.lanes[0][0]
	variant = model.form(selected)
	_preview = null
	_reset = false

func notice(value: String) -> void:
	_info = value
	refresh()

func _btn(key: String, title: String, box: Rect2, lit := false, px := 14.0) -> void:
	targets[key] = skin.px(box)
	skin.button(title,box,lit,px)

func _position(branch: int, row: int, col: float) -> Vector2:
	var dx := minf(34.0,col*0.245)
	var hop := (_height-104.0)/4.0
	return Vector2((branch+0.5)*col+dx*(-1 if row%2==0 else 1),79+floori(row*0.5)*hop)

func _thread(a: Vector2, b: Vector2, lit: bool) -> void:
	var vec := b-a
	var link: TextureRect = skin.pic(skin.image("res://art/fx/beam.webp"),
		Rect2(a.x-5.5,a.y,11,vec.length()))
	link.pivot_offset = Vector2(5.5*skin.unit,0)
	link.rotation = vec.angle()-PI*0.5
	link.modulate = Color(1.6,1.26,0.45) if lit else Color(0.79,0.91,1.0)
	SKIN.ART.additive(link)

func _branch(b: int, col: float) -> void:
	var lane: Array = model.tree.lanes[b]
	var owned := 0
	for r in 10:
		var id: String = lane[r]
		var p := _position(b,r,col)
		if model.rank_of(id)>0:
			owned += 1
		for parent in model.tree.nodes[id].parents:
			_thread(_position(b,model.tree.nodes[parent].row,col),p,model.rank_of(parent)>0)
	skin.words("%s·%s %d/10"%[model.tree.names[b],model.tree.builds[b][0],owned],Rect2(b*col,41,col,17),12,
		SKIN.GOLD if b==model.tree.nodes[selected].lane else SKIN.WHITE)
	for r in 10:
		var n: Dictionary = model.tree.nodes[lane[r]]
		var p := _position(b,r,col)
		var box := Rect2(p-Vector2(22,22),Vector2(44,44))
		targets["node:"+n.id] = skin.px(box)
		var known: bool = model.rank_of(n.id)>0
		var can: bool = model.reason(n.id)==""
		if n.id==selected:
			skin.pic(skin.image("pick"),box.grow(2))
		var pad := 1.0 if r==9 else 3.0
		if n.id==selected:
			pad += 1.5
		skin.pic(skin.icon(n),box.grow(-pad),Color.WHITE if known or can else Color(.54,.58,.66))
		if can:
			skin.words("+",Rect2(box.end.x-14,box.position.y-2,16,18),16,SKIN.MINT)
		elif known:
			var slot: int = model.plan().bar.find(n.id)
			if n.kind=="passive":
				skin.words(str(model.rank_of(n.id)),Rect2(box.position.x-1,box.position.y-2,17,18),12,SKIN.GOLD)
			elif slot>=0 and model.level>=model.OPEN[slot]:
				skin.words(str(slot+1),Rect2(box.position.x-1,box.position.y-2,16,18),12,SKIN.MINT)
		skin.words(n.name,Rect2(box.position.x-3,box.end.y-16,50,17),12.5,
			SKIN.GOLD if known else (SKIN.MINT if can else SKIN.WHITE))

func _detail(x: float) -> void:
	var n: Dictionary = model.tree.nodes[selected]
	var known: bool = model.rank_of(selected)>0
	var w := _width-x-14
	var h := _height
	skin.pic(skin.image("slate"),Rect2(x-7,40,w+14,h-40),Color(.64,.7,.82))
	if _preview:
		var lane: Array = model.tree.lanes[n.lane]
		var goal: Dictionary = model.tree.nodes[lane[9]]
		var title := "%s · %s" % [model.tree.names[n.lane],model.tree.builds[n.lane][0]]
		skin.words(title,Rect2(x,43,w,22),15,SKIN.GOLD)
		var advice: String = model.tree.builds[n.lane][1]
		if model.level<10:
			var unlock: Dictionary = model.tree.nodes[lane[model.level]]
			advice = "%d 級先學%s。%s" % [unlock.level,unlock.name,advice]
		skin.words(advice,Rect2(x+3,69,w-6,46),13,SKIN.WHITE,true)
		skin.words("10 級終點 · "+goal.name,Rect2(x,117,w,21),13,SKIN.GOLD)
		skin.words(goal.desc,Rect2(x+3,140,w-6,h-267),12.5,SKIN.WHITE,true)
		_btn("learn","套用並取代第 %d 組"%(int(model.state().slot)+1),Rect2(x,h-123,w,44),true,13.3)
		skin.words("套用後的技能 · 其他兩組不變",Rect2(x,h-79,w,23),12.5,SKIN.MINT)
		_slots(x,w,h,_preview)
		return
	var line := ""
	var desc: String = model.tree.explain(n,model.rank_of(selected))
	if n.kind=="skill":
		line = "%s · %s　%d 能量　%.1f 秒" % [n.name,PATHS.MODES[n.mode][0],n.cost,n.cd*model.mods().cooldown]
		desc = n.variants[variant].desc + desc
		for v in 4:
			_btn("form:"+str(v),n.variants[v].name,Rect2(x+v*w/4,h-188,w/4,44),variant==v,13.0)
	else:
		line = "%s · %s"%[n.name,"被動 %d 級"%model.rank_of(selected) if n.kind=="passive" else "分支終點"]
		skin.pic(skin.icon(n),Rect2(x+w/2-22,h-188,44,44))
	skin.words(line,Rect2(x,43,w,21),13.7,SKIN.GOLD)
	skin.words(desc,Rect2(x+3,64,w-6,h-254),12.4,SKIN.WHITE,true)
	var next := PackedStringArray()
	for id in n.next:
		if model.rank_of(id)==0:
			next.append(model.tree.nodes[id].name)
	var route := "接著學 "+"、".join(next) if not next.is_empty() else "三個終點只能選一個"
	if known and next.is_empty():
		var goal: Dictionary = model.tree.nodes[model.tree.lanes[n.lane][9]]
		route = ("已取得終點 · " if model.rank_of(goal.id)>0 else "路線終點 · ")+goal.name
	if not known and not n.parents.is_empty():
		var need := PackedStringArray()
		for parent in n.parents:
			need.append(model.tree.nodes[parent].name)
		route = "%d 級 · 前置 %s" % [n.level,"、".join(need)]
	var why: String = model.reason(selected)
	var call_ := "學會這招 · 1 點" if n.kind=="skill" else "投入 1 點"
	if why!="":
		call_ = why
		if known and n.kind=="skill":
			call_ = "已學會，點下方欄位裝上"
	if _reset:
		call_ = "確定重置本組，保留其他兩組"
	skin.words(_info if _info!="" else route,Rect2(x,h-144,w,21),12.7,SKIN.MINT)
	_btn("learn",call_,Rect2(x,h-123,w,44),why=="" or _reset,13.3)
	skin.words("綠字是裝備格，拖到下方就能換招",Rect2(x,h-79,w,23),12.5)
	_slots(x,w,h,model)

func _slots(x: float, w: float, h: float, sheet: RefCounted) -> void:
	for i in 4:
		var box := Rect2(x+i*w/4+(w/4-46)*0.5,h-55,46,46)
		if not _preview:
			targets["slot:"+str(i)] = skin.px(box)
		var id: String = sheet.plan().bar[i]
		if model.level<model.OPEN[i] or id=="":
			skin.button("%d 級"%model.OPEN[i] if model.level<model.OPEN[i] else "放這",box,false,12.5)
		else:
			var item: Dictionary = model.tree.nodes[id]
			skin.pic(skin.icon(item),box)
			skin.words(item.name,Rect2(box.position.x,box.end.y-17,46,18),13,SKIN.GOLD if id==selected else SKIN.WHITE)

func refresh() -> void:
	if not model or size.x<1 or size.y<1:
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	targets.clear()
	_ghost = null
	skin.unit = minf(size.y/320.0,size.x/568.0)
	_width = minf(780.0,size.x/skin.unit)
	_height = minf(420.0,size.y/skin.unit)
	skin.offset = (size-Vector2(_width,_height)*skin.unit)*0.5
	var bg := TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = skin.image("hall")
	bg.size = size
	bg.modulate = Color(.53,.58,.65)
	add_child(bg)
	if not model.tree.nodes.has(selected):
		_select("")
	var label := "%s  %d 級  ·  剩 %d 點"%[model.tree.title,model.level,model.left()]
	var col := (_width-clampf(_width*.405,236,302))/3
	var space := _width-404
	skin.pic(skin.image("off"),Rect2(1,1,space-2,39),Color(.72,.80,.91,.92))
	skin.words(label,Rect2(0,0,space,40),14,SKIN.GOLD)
	for i in 3:
		_btn("set:"+str(i),"第%d組"%(i+1),Rect2(space+i*54,0,54,44),int(model.state().slot)==i,13)
	_btn("clear","取消" if _reset else "免費重置",Rect2(space+162,0,83,44),_reset,13)
	_btn("plan","取消預覽" if _preview else "配點範例",Rect2(space+245,0,88,44),true,13)
	_btn("back","返回",Rect2(space+333,0,71,44))
	for b in 3:
		_branch(b,col)
	_detail(col*3+7)

func _put(id: String, slot: int) -> void:
	if model.level<model.OPEN[slot]:
		_info = "%d 級開放第 %d 格"%[model.OPEN[slot],slot+1]
	elif model.equip(id,slot):
		_select(id)
		_info = "已裝在第 %d 格"%(slot+1)
		changed.emit()
	else:
		_info = "先學會要裝的招式"

func activate(key: String) -> void:
	var parts := key.split(":")
	var arg := parts[1] if parts.size()>1 else ""
	var branch: int = model.tree.nodes[selected].lane
	_info = ""
	if parts[0] not in ["plan","learn"]:
		_preview = null
	if parts[0] not in ["clear","learn"]:
		_reset = false
	match parts[0]:
		"node": _select(arg)
		"form":
			variant = int(arg)
			if model.change(selected,variant):
				_info = "已改用"+str(model.tree.nodes[selected].variants[variant].name)
				changed.emit()
		"learn":
			if _preview:
				model.recommend(branch)
				_select(model.tree.lanes[branch][0])
				_info = "已套用"+str(model.tree.names[branch])+"配法"
				changed.emit()
			elif _reset:
				model.reset(branch)
				_select(model.tree.lanes[branch][0])
				_info = "已重置，第一點用在"+str(model.tree.nodes[selected].name)
				changed.emit()
			elif model.learn(selected,variant):
				_info = "已投入 1 點，剩 %d 點"%model.left()
				changed.emit()
			else:
				_info = model.reason(selected)
		"set":
			model.switch(int(arg))
			_select(model.plan().bar[0])
			_info = "配置會自動儲存"
			changed.emit()
		"clear":
			_reset = not _reset
			_info = "第一點會重選"+str(model.tree.names[branch]) if _reset else ""
		"plan":
			if _preview:
				_preview = null
			else:
				_preview = preload("res://r25/profile.gd").new()
				_preview.setup(model.data,{},model.job,model.level)
				_preview.recommend(branch)
		"slot": _put(selected,int(arg))
		"back":
			closed.emit()
			return
	refresh()

func _at(pos: Vector2) -> String:
	for key in targets:
		if targets[key].has_point(pos):
			return key
	return ""

func _drag_id() -> String:
	if _held.begins_with("node:"):
		return _held.get_slice(":",1)
	if _held.begins_with("slot:"):
		var index := int(_held.get_slice(":",1))
		if model.OPEN[index]<=model.level:
			return model.plan().bar[index]
	return ""

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not model:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	if event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	var finger: int = event.index if touch else -1
	var pos: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
	get_viewport().set_input_as_handled()
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _finger!=finger or _held=="":
			return
		var id := _drag_id()
		if id!="" and model.plan().forms.has(id) and _start.distance_to(pos)>skin.unit*7:
			if not _ghost:
				_ghost = skin.pic(skin.icon(model.tree.nodes[id]),Rect2(0,0,43,43),Color(1,1,1,.85))
			_ghost.position = pos-_ghost.size/2
		return
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if event.pressed and _finger==-99:
		_held = _at(pos)
		_finger = finger
		_start = pos
	elif not event.pressed and _finger==finger:
		var src := _held
		var dest := _at(pos)
		var dragged := _drag_id()
		_held = ""
		_finger = -99
		if not event.canceled and src!="" and src==dest:
			activate(src)
		elif not event.canceled and dragged!="" and dest.begins_with("slot:"):
			_put(dragged,int(dest.get_slice(":",1)))
			refresh()
		elif _ghost:
			_ghost.queue_free()
			_ghost = null

