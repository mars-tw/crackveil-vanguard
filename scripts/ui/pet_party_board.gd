extends CanvasLayer
## Formation editing never spends a summon, modifies collection counts, or
## enters online modes. The same view can be inspected during a locked run.
const PARTY:=preload("res://scripts/services/pet_party.gd")
const MOBILE:=preload("res://scripts/services/mobile_tuning.gd")
const GOLD:=Color("ffda91")
const AQUA:=Color("81e8d0")
const TEXT:=Color("dceafb")
const MUTED:=Color("abc3d9")
const WARN:=Color("ffa997")
const FILTERS:=["已得","SSR","SR","R","N"]
var bg:=ColorRect.new()
var box:=VBoxContainer.new()
var bar:=HBoxContainer.new()
var slots:=HBoxContainer.new()
var filters:=HBoxContainer.new()
var split:=HBoxContainer.new()
var list_scroll:=ScrollContainer.new()
var info_scroll:=ScrollContainer.new()
var list:=VBoxContainer.new()
var right:=VBoxContainer.new()
var info:=VBoxContainer.new()
var heading:Label
var message:Label
var primary:Button
var group:=""
var selected:=""
var replace_id:=""
var coins:Dictionary
var symbols:Dictionary={}
var active:Array=[]
var owned:Array=[]
var tier_index:=0
var cap:=1
var locked:=false

static func present(tree:SceneTree) -> CanvasLayer:
	var old:=tree.root.get_node_or_null("PetPartyBoard") as CanvasLayer
	if old:return old
	var board:CanvasLayer=load("res://scripts/ui/pet_party_board.gd").new()
	board.name="PetPartyBoard"
	tree.root.add_child(board)
	return board

func _ready() -> void:
	layer=68
	process_mode=Node.PROCESS_MODE_ALWAYS
	PARTY.prepare()
	bg.color=Color("081325")
	add_child(bg)
	bg.add_child(box)
	box.add_theme_constant_override("separation",3)
	box.add_child(bar)
	heading=label(bar,"",GOLD,17)
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	heading.clip_text=true
	var back:=button(bar,"Back","返回",queue_free)
	back.size_flags_horizontal=Control.SIZE_SHRINK_END
	back.custom_minimum_size.x=72
	box.add_child(slots)
	box.add_child(filters)
	for i in FILTERS.size():
		button(filters,"Filter"+str(i),FILTERS[i],_switch.bind(i))
	box.add_child(split)
	split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	split.add_child(list_scroll)
	split.add_child(right)
	list_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio=1.17
	right.add_child(info_scroll)
	info_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	primary=button(right,"Deploy","出戰",_confirm)
	list_scroll.add_child(list)
	info_scroll.add_child(info)
	for sc in [list_scroll,info_scroll]:
		sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		sc.scroll_deadzone=9
	for panel in [list,info]:
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.add_theme_constant_override("separation",6)
	message=label(box,"",AQUA,13)
	message.clip_text=true
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()
	_layout.call_deferred()

func _layout() -> void:
	var view:=MOBILE.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,bg)
	var safe:=MOBILE.safe_rect(view).grow_individual(-7,-5,-7,-5)
	var zoom:=minf(MOBILE.page_zoom(view),maxf(1.0,safe.size.x/775))
	bg.scale=Vector2.ONE*zoom
	bg.size=view/zoom
	box.position=safe.position/zoom
	box.size=safe.size/zoom
	heading.add_theme_font_size_override("font_size",12 if box.size.x<405 else 16)

func _input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()

func label(parent:Control,title:String,ink:=TEXT,size:=14) -> Label:
	var n:=Label.new()
	parent.add_child(n)
	n.text=title
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	n.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if parent==info else TextServer.AUTOWRAP_OFF
	n.add_theme_color_override("font_color",ink)
	n.add_theme_font_size_override("font_size",size)
	return n

func button(parent:Control,key:String,title:String,action:Callable,id:="") -> Button:
	var b:=Button.new()
	parent.add_child(b)
	b.name=key
	b.text=title
	b.accessibility_name=title.replace("\n","，")
	b.custom_minimum_size=Vector2(44,44)
	b.add_theme_constant_override("line_spacing",0)
	b.clip_text=true
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",13 if parent==slots else 14)
	b.add_theme_color_override("font_color",TEXT)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if id!="":
		var rarity:String=PARTY.pet(id).rarity
		b.icon=PARTY.icon(id)
		b.expand_icon=true
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y=48
		b.add_theme_constant_override("icon_max_width",32)
		b.add_theme_color_override("font_color",PARTY.TIER_COLOR[rarity])
	for state in ["normal","hover","pressed","disabled","focus"]:
		var style:=StyleBoxFlat.new()
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		style.bg_color=Color("214965") if state in ["hover","pressed"] else Color("132940")
		style.border_color=Color("355574")
		style.content_margin_left=3
		style.content_margin_right=3
		style.content_margin_top=1
		style.content_margin_bottom=1
		if state=="focus":
			style.draw_center=false
			style.border_color=AQUA
		b.add_theme_stylebox_override(state,style)
	if action.is_valid():b.pressed.connect(action)
	else:b.disabled=true
	return b

func _mark(b:Button,active_now:bool) -> void:
	var style:=b.get_theme_stylebox("normal") as StyleBoxFlat
	style.border_color=AQUA if active_now else Color("355574")
	style.bg_color=Color("20565b") if active_now else Color("132940")

func _clear(parent:Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _refresh(note:="") -> void:
	group=MetaProgress.captain_path
	coins=MetaProgress.owned_coin_pets()
	active=MetaProgress.pet_lineup()
	cap=MetaProgress.pet_capacity()
	locked=MetaProgress.gear_loadout_locked()
	owned.clear()
	symbols.clear()
	for id in PARTY.catalog:
		var rank:=PARTY.owned(MetaProgress,id,coins)
		if rank>0:
			owned.append(id)
			symbols[id]=rank
	heading.text="戰寵編隊 · %s　%d / %d"%[PARTY.ROLE_NAMES[PARTY.OATH.ROLES.find(group)],active.size(),cap]
	_clear(slots)
	for i in PARTY.MAX_SIZE:
		var key:="Slot"+str(i)
		if i>=cap:
			button(slots,key,"第 %d 關後開放"%(1 if i==1 else 4),Callable())
		elif i<active.size():
			var id:String=active[i]
			var pet:=PARTY.pet(id)
			var title:String=pet.name.get_slice("・",0)
			button(slots,key,"%s　出戰中\n%s"%[pet.rarity,title],_slot.bind(id),id)
		else:button(slots,key,"空位　＋",_slot.bind(""))
	filters.get_child(0).text="已得 %d"%owned.size()
	_list()
	_notice(note if note!="" else ("冒險中僅供查看，回大廳後可更換。" if locked else "每職業獨立編隊，最多 3 隻。同名限 1 隻，SSR 限 1 隻。"))

func _notice(note:String,ok:=true) -> void:
	message.text=note
	message.tooltip_text=note
	message.accessibility_name=note
	message.add_theme_color_override("font_color",AQUA if ok else WARN)

func _switch(i:int) -> void:
	tier_index=i
	selected=""
	list_scroll.scroll_vertical=0
	_list()

func _list() -> void:
	_clear(list)
	for i in FILTERS.size():_mark(filters.get_child(i),i==tier_index)
	var rows:=[]
	for key in PARTY.catalog:
		var pet:=PARTY.pet(key)
		if (tier_index==0 and key in owned) or pet.rarity==FILTERS[tier_index]:rows.append(key)
	rows.sort_custom(func(a,b):return symbols.has(a) and not symbols.has(b))
	for key in rows:
		var pet:=PARTY.pet(key)
		var status:="出戰中" if key in active else "%d 星"%symbols[key] if symbols.has(key) else "未取得"
		var title:String=pet.name
		var b:=button(list,"Pet_"+key,title+"\n"+pet.rarity+"　"+status,_select.bind(key),key)
		b.set_meta("pet_id",key)
	if not selected in rows:selected=rows[0] if not rows.is_empty() else ""
	if rows.is_empty():
		var n:=label(list,"還沒有戰寵。\n先到「造型」免費抽一隻星契戰寵，也能在戰場花金幣召喚。",MUTED)
		n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_select(selected)

func _slot(id:String) -> void:
	replace_id=id if id!=replace_id else ""
	if id!="":
		tier_index=0
		selected=id
		_list()
	else:_select(selected)
	_notice("請選要替換上場的戰寵。" if replace_id!="" else "選擇戰寵，再點出戰。")

func _select(id:String) -> void:
	selected=id
	for entry in list.get_children():
		if entry is Button:_mark(entry,entry.get_meta("pet_id","")==id)
	for i in active.size():_mark(slots.get_child(i),active[i]==replace_id)
	_clear(info)
	info_scroll.scroll_vertical=0
	primary.disabled=true
	primary.text="尚未取得"
	if id=="":
		label(info,"編隊規則",GOLD,16)
		label(info,"起始 1 隻，首次通過第 1、4 關各增加一席。各稀有度可混搭，最多 1 隻 SSR。")
		label(info,"收藏不占席位。只有出戰中的戰寵提供效果。",AQUA,13)
		return
	var p:=PARTY.pet(id)
	var rank:int=symbols.get(id,0)
	label(info,p.rarity+" · "+p.name,PARTY.TIER_COLOR[p.rarity],16)
	label(info,p.source+(" · 已出戰" if id in active else " · 已收藏" if rank>0 else " · 未取得"),MUTED,13)
	var reason:=""
	if locked:reason="完成目前的冒險後才能更換。"
	elif id in active:primary.text="換下戰寵"
	elif rank>0:
		var others:=active.duplicate()
		others.erase(replace_id)
		reason=PARTY.conflict(others,id,cap)
		primary.text="出戰" if replace_id=="" else "替換上場"
	if locked:primary.text="編隊已鎖定"
	if rank>0 and reason!="" and not locked:primary.text="請先選取出戰欄位"
	primary.disabled=locked or rank==0 or not reason.is_empty()
	_mark(primary,not primary.disabled)
	if not reason.is_empty():label(info,reason,WARN,13)
	if replace_id!="" and replace_id!=selected:label(info,"將換下　"+str(PARTY.pet(replace_id).name),GOLD,13)
	label(info,PARTY.modifier_text(id,rank),TEXT,14)
	var af:Variant=MetaProgress.relic_affixes.get(id,{})
	if af is Dictionary and PARTY.STATS.has(af.get("stat","")):
		var value:=float(af.get("value",0))
		var bonus:=str(value) if af.stat=="pickup" else str(snappedf(value*100,.01))+"%"
		label(info,"精煉　"+str(PARTY.STATS[af.stat])+" +"+bonus,AQUA,13)
	if p.kind=="support":label(info,"支援型，出戰才提供加成。任一職業帶著的戰寵都不會被融合。",MUTED,13)
	if p.kind=="limited":label(info,"會提供隊伍加成，隨從有空位時另召喚對應隊員。",MUTED,13)
	if p.kind=="coin":label(info,"召喚到新夥伴時，有空位才會自動出戰。重複召喚只升星。",MUTED,13)
	label(info,"第 1、4 關後各多一席。同名限 1 隻，SSR 限 1 隻。",AQUA,13)

func _confirm() -> void:
	if selected=="" or primary.disabled:return
	var removing:=selected in active
	var ok:=MetaProgress.deploy_pet("" if removing else selected,selected if removing else replace_id)
	if ok:
		replace_id=""
		_refresh(MetaProgress.pet_party_note)
	else:_notice(MetaProgress.pet_party_note,false)
