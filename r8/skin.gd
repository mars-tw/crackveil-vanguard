extends CanvasLayer
## 共用手機畫布。命中框在邏輯座標計算，寬螢幕及平板均以安全範圍置中。
const GOLD := Color("ffd789")
const IVORY := Color("fff3d7")
const COOL := Color("bcdaee")
const SEA := Color("89efda")
const RED := Color("ff987a")
const INK := Color("27140a")
const ART := "res://art/"
var regular:Font = load("res://r8/Sans.ttf")
var display:Font = load("res://r8/Serif.ttf")
var canvas := Control.new()
var buttons:Dictionary = {}
var held:Dictionary = {}
var delay := 0.0
var wall:TextureRect
var stage:Control
var view := Vector2(1280,720)
var code_box:LineEdit
var pressed_art := {}
signal tap(key:String)
signal move_stick(pos:Vector2, released:bool)
var can_walk := false
var walk_id := -1
var stick_at := Vector2.ZERO

func _ready() -> void:
	layer = 12
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.size = view
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	var vp := get_viewport()
	var area := vp.get_visible_rect()
	if OS.has_feature("mobile") and not OS.has_feature("web"):
		var safe := DisplayServer.get_display_safe_area()
		if safe.has_area():
			area = area.intersection(vp.get_screen_transform().affine_inverse() * Rect2(safe))
	var factor := minf(area.size.x/view.x,area.size.y/view.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = area.get_center() - view*factor/2.0
	if is_instance_valid(wall):
		var extent := vp.get_visible_rect().size / factor
		wall.position = -canvas.position / factor
		wall.size = extent

func clear_panel() -> void:
	if is_instance_valid(stage):
		canvas.remove_child(stage)
		stage.queue_free()
	stage = Control.new()
	stage.size = view
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(stage)
	code_box = null
	held.clear()
	buttons.clear()
	delay = 0.35
	walk_id = -1
	can_walk = false

func image_at(path:String,x:float,y:float,w:float,h:float, parent:Node=null) -> TextureRect:
	var tex := TextureRect.new()
	var file := path if path.ends_with(".webp") else path+".png"
	tex.texture = load(ART+file)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.position = Vector2(x,y)
	tex.size = Vector2(w,h)
	(parent if parent else stage).add_child(tex)
	return tex

func backdrop(room:="") -> void:
	clear_panel()
	wall = image_at("ui/boot_back",0,0,1280,720)
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layout()
	if room == "": return
	var folder := "rooms/"+room+"_boss/"
	var data:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART+folder+"room.json"))
	var scenery := Control.new()
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var framing := maxf(0.795,1600.0/float(data.size[0]))
	scenery.position = Vector2(640,433) - Vector2(data.h[2],data.h[5])*framing
	scenery.scale = Vector2.ONE*framing
	stage.add_child(scenery)
	image_at(folder+"base.webp",0,0,data.size[0],data.size[1],scenery)
	for key in data.occ:
		if key.ends_with("_down"): continue
		var ob:Dictionary = data.occ[key]
		image_at(folder+key+".webp",ob.pos[0],ob.pos[1],ob.size[0],ob.size[1],scenery)

func label(caption:String,x:float,y:float,w:float,h:float,px:int,tint:=IVORY,serif:=false,left:=false,parent:Node=null) -> Label:
	var lb := Label.new()
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.text = caption
	lb.add_theme_font_override("font", display if serif else regular)
	lb.add_theme_font_size_override("font_size",px)
	lb.add_theme_color_override("font_color",tint)
	if tint != INK:
		lb.add_theme_color_override("font_outline_color",Color(0.025,0.038,0.065,0.9))
		lb.add_theme_constant_override("outline_size",5)
		lb.add_theme_color_override("font_shadow_color",Color(0,0,0,0.9))
		lb.add_theme_constant_override("shadow_offset_y",2)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.position = Vector2(x,y)
	lb.size = Vector2(w,h)
	(parent if parent else stage).add_child(lb)
	return lb

func button(key:String,caption:String,x:int,y:int,w:int,h:int,style:="side",px:=25) -> Label:
	var tex:String = {"gold":"btn_main","side":"btn_side","on":"tab_on","off":"tab_off"}[style]
	var plate := image_at("ui/"+tex,x,y,w,h)
	var lb := label(caption,0,-2,w,h,px,INK if style=="gold" else (GOLD if style=="on" else IVORY),true,false,plate)
	if tex.begins_with("btn") and not pressed_art.has(tex):
		pressed_art[tex] = load(ART+"ui/"+tex+"_down.png")
	buttons[key] = {"plate":plate,"area":Rect2(x,y,w,h),"label":lb,"up":plate.texture,"down":pressed_art.get(tex,plate.texture)}
	return lb

func _highlight(key:String,down:bool) -> void:
	var entry:Dictionary = buttons[key]
	entry.plate.texture = entry.down if down else entry.up
	entry.plate.modulate = Color(1,0.84,0.71) if down else Color.WHITE

func _pick(p:Vector2) -> String:
	for k in buttons:
		if buttons[k].area.has_point(p): return k
	return ""

func _point(id:int,p:Vector2,down:bool,up:bool) -> bool:
	if down:
		if delay > 0.0: return true
		var k := _pick(p)
		if k != "":
			if k not in held.values():
				held[id] = k
				_highlight(k,true)
			return true
		if code_box and Rect2(code_box.position,code_box.size).has_point(p): return false
		if can_walk and walk_id == -1:
			walk_id = id
			stick_at = p
			move_stick.emit(Vector2.ZERO,false)
		return true
	if id == walk_id and walk_id != -1:
		move_stick.emit(((p-stick_at)/65.0).limit_length(),up)
		if up: walk_id = -1
		return true
	if not held.has(id): return false
	var key:String = held[id]
	var inside:bool = _pick(p)==key
	_highlight(key,inside and not up)
	if up:
		held.erase(id)
		if inside: tap.emit(key)
	return true

func _input(e:InputEvent) -> void:
	if not visible or not is_instance_valid(stage): return
	var yes := false
	var local := canvas.get_global_transform_with_canvas().affine_inverse()
	if e is InputEventScreenTouch:
		if e.canceled:
			_point(e.index,Vector2(-500,-500),false,true)
			yes = true
		else: yes = _point(e.index, local*e.position,e.pressed,not e.pressed)
	elif e is InputEventScreenDrag:
		yes = _point(e.index,local*e.position,false,false)
	elif e.device != InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			yes = _point(-2,local*e.position,e.pressed,not e.pressed)
		elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			yes = _point(-2,local*e.position,false,false)
		elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
			tap.emit("back")
			yes = true
	if yes: get_viewport().set_input_as_handled()
