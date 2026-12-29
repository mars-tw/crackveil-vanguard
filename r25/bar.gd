extends Control
signal changed
const SKIN := preload("res://r25/skin.gd")
var model: RefCounted
var battle: RefCounted
var skin: RefCounted
var arena: Dictionary
var fx: Variant
var boxes := []
var _cells := []
var _panel: TextureRect
var _energy: Label
var _notice: Label
var _hold := -99
var _src := -1
var _origin := Vector2.ZERO
var _drag := false
var _begun := false
var _elapsed := 0.0
var _time := 0.0
var _ghost: TextureRect
var _embedded := false
var _wheel := preload("res://scripts/ui/r20_controls.gd").new()
var _touches := {}
var _feedback := false
var _potions := 3
var _drink_cd := 0.0

func bind(profile: RefCounted, fight: RefCounted, world: Dictionary, effects: Variant = null) -> void:
	model = profile
	battle = fight
	skin = SKIN.new(self)
	arena = world
	fx = effects
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.resolved.connect(_resolved)
	if fx==null:
		resized.connect(_fit)
		_fit()

func _fit() -> void:
	if size.x<1 or size.y<1:
		return
	var unit := minf(size.y/320.0,size.x/568.0)
	var centers := []
	for i in 6:
		centers.append(size-Vector2(218-60*(i%4),101 if i<4 else 38)*unit)
	_build(centers,54.0*unit)

func place(centers: Array, side: float) -> void:
	_embedded = true
	set_process_input(false)
	_build(centers,side)

func _build(centers: Array, side: float) -> void:
	cancel()
	for item in get_children():
		remove_child(item)
		item.queue_free()
	boxes.clear()
	_cells.clear()
	var unit := side/54.0
	var anchor: Vector2 = (centers[1]+centers[2])*0.5
	var width := 192.0 if _embedded else 244.0
	var y := 61.0 if _embedded else 71.0
	var zone := Rect2(anchor-Vector2(width/2,y)*unit,Vector2(width,33)*unit)
	_panel = skin.pic(skin.image("off"),zone,Color(.66,.73,.82,.97))
	_energy = skin.words("",Rect2(zone.position,Vector2(zone.size.x,17*unit)),12.4*unit,SKIN.MINT)
	_notice = skin.words("",Rect2(zone.position+Vector2(0,15*unit),Vector2(zone.size.x,17*unit)),11.5*unit)
	for i in centers.size():
		var rect := Rect2(centers[i]-Vector2.ONE*side/2,Vector2.ONE*side)
		boxes.append(rect)
		if _embedded:
			_build_disc(rect, unit)
			continue
		var img: TextureRect = skin.pic(skin.image("off"),rect.grow(-unit))
		var title: Label = skin.words("",Rect2(rect.position+Vector2(0,36*unit),Vector2(side,18*unit)),12.7*unit)
		var cd: Label = skin.words("",Rect2(rect.position+Vector2(0,11*unit),Vector2(side,26*unit)),18*unit,SKIN.GOLD)
		var cost: Label = skin.words("",Rect2(rect.position,Vector2(side,16*unit)),11.8*unit,SKIN.MINT)
		_cells.append({"img":img,"cd":cd,"title":title,"cost":cost})
	_ghost = skin.pic(skin.image("off"),Rect2(Vector2.ZERO,Vector2.ONE*side),Color(1,1,1,.82))
	_ghost.hide()
	refresh()

func _build_disc(rect: Rect2, unit: float) -> void:
	var center := rect.get_center()
	var disc: Texture2D = skin.image(_wheel.DISC)
	var face := rect.grow(-4.0*unit)
	var glow: TextureRect = skin.pic(skin.image(_wheel.GLOW),rect.grow(12.0*unit),SKIN.MINT)
	var back: TextureRect = skin.pic(disc,face,Color("17243b"))
	var img: TextureRect = skin.pic(disc,face)
	var mask: TextureRect = skin.pic(disc,face,Color(1,1,1,.82))
	mask.material = ShaderMaterial.new()
	mask.material.shader = preload("res://shaders/cooldown.gdshader")
	var ring: TextureRect = skin.pic(skin.image("res://art/ui/ring_small.png"),rect)
	var title: Label = skin.words("",Rect2(rect.position+Vector2(0,35*unit),Vector2(rect.size.x,18*unit)),11.6*unit)
	var cost: Label = skin.words("",Rect2(rect.position+Vector2(0,-1*unit),Vector2(rect.size.x,15*unit)),10.0*unit,SKIN.MINT)
	var cd: Label = skin.words("",Rect2(rect.position+Vector2(0,13*unit),Vector2(rect.size.x,25*unit)),16*unit)
	for item in [back,ring,img,mask]:
		item.pivot_offset = center-item.position
	_cells.append({"img":img,"ring":ring,"back":back,"mask":mask,"glow":glow,"cd":cd,
		"title":title,"cost":cost,"key":"?","pulse":0.0,"held":false})

func _disc(i: int, cell: Dictionary) -> void:
	var shown: bool = i<2 or model.level>=model.OPEN[i-1]
	if not shown:
		for item in [cell.img,cell.ring,cell.mask,cell.glow,cell.title,cell.cost,cell.cd,cell.back]:
			item.hide()
		return
	var id: String = model.plan().bar[i]
	var locked: bool = model.level < model.OPEN[i]
	var key := "locked" if locked else id
	var ready := not locked and id!=""
	var node: Dictionary = model.tree.nodes[id] if ready else {}
	if cell.key != key or not cell.img.visible:
		cell.key = key
		for item in [cell.img,cell.ring,cell.back,cell.title]:
			item.show()
		cell.img.material = _wheel.disc_material(skin.icon(node)) if ready else null
		cell.img.texture = skin.image(_wheel.DISC if ready else "res://art/ui/ic_lock.png" if locked else "off")
		cell.title.text = node.name if ready else "%d 級"%model.OPEN[i] if locked else "未裝"
		cell.cost.text = (("按住 " if node.mode=="channel" else "")+str(node.cost)) if ready else ""
		cell.cost.visible = ready
	var left: float = battle.remaining(id) if ready else 0.0
	var low: bool = ready and battle.energy < node.cost
	var active: bool = cell.held or cell.pulse>0.0
	var amount := .92 if cell.held else 1.+.055*float(cell.pulse)/.14
	var scale_ := Vector2.ONE * amount * (1. if ready else .84)
	cell.back.scale = scale_
	cell.ring.scale = scale_
	cell.mask.scale = scale_
	cell.img.scale = scale_ if ready else scale_*.58
	cell.mask.visible = left>0
	cell.cd.visible = left>0
	if left>0:
		cell.mask.material.set_shader_parameter("left",clampf(left/maxf(.01,battle.duration(id)),0.,1.))
		var text := "%.1f"%(ceilf(left*10.)*.1)
		if cell.cd.text != text:
			cell.cd.text = text
	cell.glow.visible = active
	cell.glow.modulate = Color("ff906d") if low or left>0 else SKIN.MINT
	cell.ring.modulate = Color(1.42,1.32,1.04) if active else Color.WHITE if ready else Color(.60,.70,.83)
	cell.cost.modulate = Color(1,.41,.34) if low else Color.WHITE
	cell.img.modulate = Color(.53,.58,.67) if low else Color.WHITE
	cell.title.modulate = Color.WHITE if ready else Color(.76,.84,.97)

func _resolved(line: String) -> void:
	_say(line, not battle.reason.is_empty())

func _say(line: String, feedback := true) -> void:
	if _embedded and not feedback and not fx.game.show_damage():
		if not _feedback or battle._next.is_empty():
			_time = 0.
		return
	_feedback = feedback
	if is_instance_valid(_notice):
		_notice.text = line
		_time = 1.1 if _feedback else 2.2
		_notice.modulate = SKIN.GOLD if _feedback else Color.WHITE
		var font_px := roundi(boxes[0].size.x*0.215)
		while font_px>roundi(boxes[0].size.x*.18) and skin.font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x>_notice.size.x:
			font_px -= 1
		_notice.add_theme_font_size_override("font_size",font_px)

func refresh() -> void:
	if _cells.is_empty():
		return
	if _embedded:
		_energy.hide()
		_notice.visible = _time > 0 and (_feedback or fx.game.show_damage())
		_panel.visible = _notice.visible
		_panel.size.y = _notice.size.y * 1.18
		_panel.position.y = boxes[1].position.y - 4 - _panel.size.y
		_notice.position.y = _panel.position.y + (_panel.size.y - _notice.size.y) * .5
	else:
		_energy.text = "技能能量  %d / 100   每秒 +%s" % [floori(battle.energy),str(snappedf(10.0*model.mods().regen,.1))]
	if not _embedded and _time<=0:
		_notice.text = "引導中，放開就停" if battle.channel_id!="" else "拖曳換位　按住引導技"
	for i in _cells.size():
		var cell: Dictionary = _cells[i]
		if _embedded:
			_disc(i,cell)
			continue
		var left := 0.0
		var title := ""
		var cost := ""
		var muted := false
		if i<4:
			var id: String = model.plan().bar[i]
			if model.level<model.OPEN[i] or id=="":
				cell.img.texture = skin.image("res://art/ui/ic_lock.png") if model.level<model.OPEN[i] else skin.image("off")
				title = "%d 級"%model.OPEN[i] if model.level<model.OPEN[i] else "未裝"
			else:
				var n: Dictionary = model.tree.nodes[id]
				cell.img.texture = skin.icon(n)
				title = n.name
				cost = ("按住 " if n.mode=="channel" else "")+str(n.cost)
				left = battle.remaining(id)
				muted = battle.energy<n.cost
		elif i==4:
			cell.img.texture = skin.image("res://art/ui/icon_roll.png")
			title = "閃避"
			left = float(arena.get("dodge_cd",0))
		else:
			cell.img.texture = skin.image("res://art/hero/icons/jade_flask.png")
			title = "藥水 %d"%_potions
			left = _drink_cd
		cell.title.text = title
		cell.cost.text = cost
		cell.cost.modulate = Color(1,.45,.4) if muted else Color.WHITE
		cell.cd.text = "%.1f"%(ceilf(left*10-0.00001)/10.0) if left>0 else ""
		cell.img.modulate = Color(.45,.49,.58) if left>0 or muted else Color.WHITE

func _process(dt: float) -> void:
	if not is_visible_in_tree() or not model:
		return
	_time = maxf(0,_time-dt)
	if _embedded:
		for cell in _cells:
			cell.pulse = maxf(0.,cell.pulse-dt)
		return
	if fx==null:
		_drink_cd = maxf(0,_drink_cd-dt)
		arena.dodge_cd = maxf(0,float(arena.get("dodge_cd",0))-dt)
	if _src>=0 and _src<4 and not _drag and not _begun:
		_elapsed += dt
		var id: String = model.plan().bar[_src]
		if _elapsed>=0.16 and id!="" and model.level>=model.OPEN[_src] and model.tree.nodes[id].mode=="channel":
			_begun = true
			_fire(_src)
	if not _embedded:
		refresh()

func _fire(i: int) -> void:
	if i>=4:
		_utility(i)
	elif model.level<model.OPEN[i]:
		_say("%d 級開放第 %d 格。"%[model.OPEN[i],i+1])
	else:
		var id: String = model.plan().bar[i]
		if id=="":
			_say("先在技能樹裝上一招。")
		else:
			if fx!=null:
				arena.aim = fx.game.flip(fx.game.ui.stick)
			var result: Dictionary = battle.request(model.tree.nodes[id],model.form(id),model.mods(),arena,fx)
			_say(result.get("summary",battle.reason),result.is_empty() or result.get("queued",false))
	refresh()

func _utility(i: int) -> void:
	if i==4:
		if arena.get("dodge_cd",0)>0:
			_say("閃避還要 %.1f 秒。"%arena.dodge_cd)
		else:
			arena.dodge_cd = 2.0
			arena.safe_until = float(arena.get("clock",0))+.46
			battle.release()
			_say("閃避成功。")
	elif _potions<=0:
		_say("到營火旁補藥水。")
	elif _drink_cd>0:
		_say("等一下再喝。")
	elif arena.hp>=arena.max_hp:
		_say("生命已滿。")
	else:
		arena.hp = minf(arena.max_hp,arena.hp+arena.max_hp*.45)
		_potions -= 1
		_drink_cd = .5
		_say("剩下 %d 瓶藥水。"%_potions)

func cancel() -> void:
	if _embedded:
		_touches.clear()
		battle.cancel_input()
		for cell in _cells:
			cell.held = false
			cell.pulse = 0.
		_time = 0.
	if _begun and battle:
		battle.release()
	_hold = -99
	_src = -1
	_drag = false
	_begun = false
	_elapsed = 0.0
	if is_instance_valid(_ghost):
		_ghost.hide()

func _input(event: InputEvent) -> void:
	if handle(event):
		get_viewport().set_input_as_handled()

func handle(event: InputEvent) -> bool:
	if not model or not is_visible_in_tree() or event.device==InputEvent.DEVICE_ID_EMULATION:
		return false
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return false
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
		return false
	var pos: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
	var finger: int = event.index if touch else -1
	var dest := -1
	for i in boxes.size():
		if _cells[i].img.visible and boxes[i].has_point(pos):
			dest = i
			break
	if _embedded:
		return _combat_touch(event,finger,dest,pos)
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _hold!=finger:
			return false
		if _origin.distance_to(pos)>boxes[_src].size.x*.22 and _src<4 and not _begun:
			_drag = true
			_ghost.texture = _cells[_src].img.texture
			_ghost.position = pos-_ghost.size*.5
			_ghost.show()
		if _begun and dest!=_src:
			battle.release()
		return true
	if event.pressed:
		if dest<0:
			return false
		if _hold==-99:
			_hold = finger
			_src = dest
			_origin = pos
		return true
	if finger!=_hold:
		return false
	if not event.canceled and not _begun:
		if _drag and dest>=0 and dest<4 and dest!=_src:
			if model.level>=model.OPEN[_src] and model.equip(model.plan().bar[_src],dest):
				_say("已交換招式。")
				changed.emit()
				refresh()
			else:
				_say("只能拖到已開放的欄位。")
		elif dest==_src and not _drag:
			_fire(_src)
			if _src<4:
				battle.release()
	cancel()
	return true


func _combat_touch(event: InputEvent, finger: int, dest: int, pos: Vector2) -> bool:
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if not _touches.has(finger):
			return false
		var held: int = _touches[finger]
		if not boxes[held].grow(boxes[held].size.x*.24).has_point(pos):
			_lift(finger,true)
		return true
	if event.pressed and not event.canceled:
		if dest < 0:
			return false
		if _touches.has(finger) or _cells[dest].held:
			return true
		_touches[finger] = dest
		_cells[dest].held = true
		_cells[dest].pulse = .14
		_fire(dest)
		return true
	if not _touches.has(finger):
		return false
	_lift(finger,event.canceled)
	return true

func _lift(finger: int, canceled: bool) -> void:
	var i: int = _touches[finger]
	_touches.erase(finger)
	_cells[i].held = false
	battle.lift(model.plan().bar[i], canceled)
