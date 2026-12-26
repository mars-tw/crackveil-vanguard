extends CanvasLayer
## Touch layout shared by the live equipment view, the shop and the collection.
const CAT := preload("res://scripts/services/armory_catalog.gd")
const GROW := preload("res://scripts/services/expedition_growth.gd")
const ART := preload("res://scripts/services/armory_art.gd")
const STATS := preload("res://scripts/services/gear_rules.gd")
const BOOK := preload("res://scripts/services/oath_book.gd")
const FRAMES := preload("res://scripts/animation/true_animation_library.gd")
const DOLL := preload("res://scripts/player/paper_doll.gd")
const PROFILE := preload("res://scripts/services/hero_equipment_visual_catalog.gd")
const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const SKILL := preload("res://scripts/services/path_mastery.gd")
const ROLES := {"all":"通用","captain":"先鋒隊長","necromancer":"死靈法師","storm":"雷鳴術士"}
const FORMS := ["hero_captain","hero_void_weaver","hero_tide_oracle"]
const TITLES := ["穿戴","背包","商店","工坊","圖鑑","符文","成長"]
const GOLD := Color("ffda91")
const MINT := Color("7ae4cc")
const INK := Color("eff4ff")
const MUTED := Color("abc2d9")
const WARN := Color("ffa293")
var inv: RefCounted
var role := ""
var state: Dictionary
var bg := ColorRect.new()
var panel := VBoxContainer.new()
var nav := HBoxContainer.new()
var content := BoxContainer.new()
var portrait := VBoxContainer.new()
var stage := ColorRect.new()
var caption := Label.new()
var status := Label.new()
var model := AnimatedSprite2D.new()
var doll:Node2D
var walk:Button
var browser := HBoxContainer.new()
var list := VBoxContainer.new()
var info := VBoxContainer.new()
var scroller := ScrollContainer.new()
var detail := ScrollContainer.new()
var tab := 0
var sub := 0
var choices: Array = []
var current := ""
var previewing := false
var confirm := {}
var picking := {}
var selected := {}
var message := ""
var stack := false

func _ready() -> void:
	layer=62
	process_mode=Node.PROCESS_MODE_ALWAYS
	inv=MetaProgress.armory
	role=MetaProgress.captain_path
	state=inv.state
	bg.color=Color("081324")
	add_child(bg)
	bg.add_child(panel)
	panel.add_child(nav)
	panel.add_child(status)
	_style(status,MINT,13)
	status.clip_text=true
	panel.add_child(content)
	content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",9)
	for element in [portrait,browser]:
		element.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		element.size_flags_vertical=Control.SIZE_EXPAND_FILL
		content.add_child(element)
	portrait.add_child(caption)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.clip_text=true
	_style(caption,GOLD,14)
	stage.color=Color("122740")
	stage.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stage.clip_contents=true
	portrait.add_child(stage)
	var art:=TextureRect.new()
	stage.add_child(art)
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.modulate=Color(.5,.65,.88,.26)
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stage.add_child(model)
	var suit:Dictionary=MetaProgress.current_suit()
	var n:=CAT.ROLES.find(role)
	art.texture=BOOK.card(suit.hero if suit.hero>=0 else n)
	model.sprite_frames=FRAMES.get_sprite_frames(BOOK.FORMS[suit.hero] if suit.hero>=0 else FORMS[n])
	model.play(&"idle")
	model.animation_finished.connect(_rest)
	doll=DOLL.new()
	doll.tint=Color(str(MetaProgress.get_equipped_skin().get("tint","ffffff")))
	doll.bind(model,role,suit,PROFILE.resolve_from_meta(MetaProgress))
	stage.resized.connect(_fit)
	var bar:=row(portrait)
	walk=button(bar,"走路",_walk)
	button(bar,"攻擊",_attack)
	browser.add_theme_constant_override("separation",8)
	for s in [scroller,detail]:
		browser.add_child(s)
		s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		s.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		s.scroll_deadzone=8
		var col:=list if s==scroller else info
		s.add_child(col)
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation",6)
		scroller.size_flags_stretch_ratio=.76
	for i in TITLES.size():
		button(nav,TITLES[i],go.bind(i))
	button(nav,"返回",queue_free)
	get_viewport().size_changed.connect(_layout)
	_layout()
	go(tab)
	_layout.call_deferred()

func _layout() -> void:
	var size:=MOBILE.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,bg)
	var safe:=MOBILE.safe_rect(size).grow_individual(-7,-5,-7,-5)
	stack=safe.size.y>safe.size.x
	var zoom:=minf(MOBILE.page_zoom(size),maxf(1.0,safe.size.x/780.0))
	bg.scale=Vector2.ONE*zoom
	bg.size=size/zoom
	content.vertical=stack
	portrait.size_flags_stretch_ratio=.52 if stack else .41
	panel.position=safe.position/zoom
	panel.size=safe.size/zoom
	nav.add_theme_constant_override("separation",1 if stack else 4)
	for b in nav.get_children():
		b.add_theme_font_size_override("font_size",12 if panel.size.x<470 else 15)
		b.custom_minimum_size.x=minf(44,(panel.size.x-10)/8.0)

func _input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not confirm.is_empty() or not picking.is_empty():cancel()
		else:queue_free()

func _fit() -> void:
	if is_instance_valid(doll) and doll.using_character:
		model.transform=DOLL.preview_transform(stage.size)
		return
	var zoom:=minf(stage.size.x/123.0,stage.size.y/130.0)
	model.scale=Vector2.ONE*zoom
	model.position=stage.size*Vector2(.48,.49)

func _rest() -> void:
	model.play(&"idle")
	walk.text="走路"

func _walk() -> void:
	if model.animation==&"walk":_rest()
	else:
		model.play(&"walk")
		walk.text="站立"

func _attack() -> void:
	model.stop()
	walk.text="走路"
	model.play(&"attack")

func show_gear(worn:Dictionary={},trying:=false,clear_skin:String="") -> void:
	previewing=trying
	if worn.is_empty():worn=inv.equipped()
	var p:=PROFILE.resolve_from_meta(MetaProgress)
	p.expedition=worn
	p.appearances=state.cosmetics[role].duplicate()
	if clear_skin!="":p.appearances.erase(clear_skin)
	p.hide_helm=MetaProgress.research.get("hide_helm",false) and clear_skin!="helm"
	doll.configure(role,MetaProgress.current_suit(),p)
	var slow:=roundi((1.0-GROW.speed(worn,role))*100.0)
	caption.text=("試穿" if trying else "負重")+" %d / %d"%[GROW.total(worn),GROW.limit(role)]+("　-%d%%"%slow if slow>0 else "")
	caption.add_theme_color_override("font_color",WARN if slow else GOLD)

func _style(label:Label,color:Color,px:int) -> void:
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE

func note(parent:Control,title:String,color:=INK,px:=14) -> Label:
	var label:=Label.new()
	label.text=title
	_style(label,color,px)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func row(parent:Control) -> HBoxContainer:
	var strip:=HBoxContainer.new()
	parent.add_child(strip)
	return strip

func button(parent:Control,title:String,action:Callable,hot:=false,icon_id:="",color:=INK) -> Button:
	var b:=Button.new()
	parent.add_child(b)
	b.text=title
	b.accessibility_name=title.replace("\n","，")
	b.clip_text=true
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if parent is VBoxContainer else TextServer.AUTOWRAP_OFF
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size=Vector2(0,46)
	b.add_theme_font_size_override("font_size",14)
	for kind in ["normal","hover","pressed","focus","disabled"]:
		var box:=StyleBoxFlat.new()
		box.bg_color=Color("19474d") if hot else Color("142a43")
		if kind in ["hover","pressed"]:box.bg_color=box.bg_color.lightened(.08)
		box.set_border_width_all(1)
		box.border_color=MINT if hot else Color("35516b")
		box.set_corner_radius_all(6)
		box.content_margin_left=3
		box.content_margin_right=3
		box.content_margin_top=4
		box.content_margin_bottom=4
		b.add_theme_stylebox_override(kind,box)
	b.add_theme_color_override("font_color",MINT if hot and color==INK else color)
	if icon_id!="" and CAT.item(icon_id).size()>0:
		b.icon=ART.icon(icon_id)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",35)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=54
	if action.is_valid():b.pressed.connect(action)
	else:b.disabled=true
	return b

func clear(node:Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func balance() -> String:
	return "金幣 %d　鍛砂 %d　核心 %d　背包 %d/%d"%[GameManager.wallet_gold,state.sand,MetaProgress.forge_cores,state.bag.size(),inv.capacity()]

func flash(text:String,ok:=true) -> void:
	status.text=text if text!="" else balance()
	status.add_theme_color_override("font_color",MINT if ok else WARN)
	status.tooltip_text=status.text

func go(index:int,section:=0) -> void:
	tab=index
	sub=section
	current=""
	scroller.scroll_vertical=0
	refresh()

func refresh(text:="",success:=true) -> void:
	state=inv.state
	confirm={}
	picking={}
	selected={}
	clear(list)
	clear(info)
	choices=[]
	for i in TITLES.size():
		var b:Button=nav.get_child(i)
		b.add_theme_color_override("font_color",GOLD if i==tab else INK)
		if i==1:
			b.text="背包" + ("+" if not state.bags.is_empty() or not state.boxes.is_empty() or not state.mail.is_empty() else "")
	flash(text,success)
	fill()
	var idx: int=0
	for i in choices.size():
		if choices[i].key==current:idx=i
	if not choices.is_empty():select(idx)
	else:
		show_gear()
		detail.scroll_vertical=0
		if info.get_child_count()==0:note(info,"目前沒有可用項目。",MUTED)

func fill() -> void:
	pass

func offer(key:String,title:String,fn:Callable,icon_id:="",color:=INK) -> void:
	var entry:=button(list,title,select.bind(choices.size()),false,icon_id,color)
	choices.append({"key":key,"fn":fn,"entry":entry,"color":color})

func select(index:int) -> void:
	if index<0 or index>=choices.size():return
	cancel(false)
	current=choices[index].key
	for i in choices.size():
		var b:Button=choices[i].entry
		b.get_theme_stylebox("normal").bg_color=Color("245563") if index==i else Color("142a43")
		b.get_theme_stylebox("normal").border_color=MINT if index==i else Color("35516b")
	choices[index].fn.call()
	detail.scroll_vertical=0

func cancel(reopen:=true) -> void:
	confirm={}
	picking={}
	selected={}
	clear(info)
	show_gear()
	if reopen:
		for i in choices.size():
			if choices[i].key==current:
				select(i)
				break

func segments(titles:Array,per_row:=2) -> void:
	var h:HBoxContainer
	for i in titles.size():
		if i%per_row==0:h=row(list)
		var b:=button(h,titles[i],go.bind(tab,i),sub==i)
		b.add_theme_font_size_override("font_size",13)
