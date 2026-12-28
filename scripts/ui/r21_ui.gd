extends RefCounted
## 藥水與營火使用主介面的按下、拖出取消、放開流程。
const BOTTLE:="res://art/hero/icons/jade_flask.png"
var held:=-99
var alt:TextureRect
var third26:TextureRect
var site26:TextureRect
var _site_text:=""
var action:TextureRect
var _drink:TextureRect
var _portal:TextureRect
var _timer:Label
var _spring:TextureRect
var _count:Label
var _stock:Label
var _saved:Label
var _mark:Label
var _last_layout:=Vector4.ZERO

# 由探索與副本共用。遠離機關即撤掉按鍵，已按住的手指也不會送到下一個機關。
func set_site(text:String) -> void:
	_site_text=text

func _remove(u:CanvasLayer,id:String,node:Control) -> void:
	for finger in u.hot.keys():
		if u.hot[finger].id==id:u._cancel_touch(finger)
	u.buttons=u.buttons.filter(func(b):return b.id!=id)
	if is_instance_valid(node):
		node.hide()
		node.queue_free()

func hide(u:CanvasLayer) -> void:
	if is_instance_valid(site26):_remove(u,"site26",site26)
	site26=null
	if is_instance_valid(_portal):_remove(u,"r23_portal",_portal)
	_portal=null
	if is_instance_valid(alt):_remove(u,"r23_alt",alt)
	alt=null
	if is_instance_valid(third26):_remove(u,"r23_third",third26)
	third26=null
	if is_instance_valid(action):_remove(u,"r21_camp",action)
	if is_instance_valid(_drink):_remove(u,"r21_drink",_drink)
	if is_instance_valid(_spring):_remove(u,"r21_spring",_spring)
	action=null
	_drink=null
	_spring=null
	if _mark:_mark.hide()
	if _saved:_saved.hide()
	held=-99

func _text(u:CanvasLayer,parent:Control,value:String,px:int,tone:Color) -> Label:
	var line:Label=u.word(value,parent,px,u.sans,tone)
	line.add_theme_color_override("font_outline_color",Color("120f16"))
	line.add_theme_constant_override("outline_size",6)
	return line

func _message(u:CanvasLayer) -> void:
	var left:float=u.game.fire.saved_left
	if left<=0 or u.page not in ["","home"] or u.return_active():
		if _saved:_saved.hide()
		return
	if not _saved:_saved=_text(u,u.root,"已存檔",23,Color("aeffe2"))
	_saved.show()
	_saved.modulate.a=minf(1.0,left*4)
	var p:=Vector2(u.pad.x+154,u.view.y-287) if u.page=="home" else Vector2(u.view.x-u.pad.x-189,197)
	u.put(_saved,p)

func _home(u:CanvasLayer) -> void:
	if not is_instance_valid(_spring) or not u.rect_of("r21_spring").has_area():
		_spring=u.button("r21_spring","btn_side",Vector2(u.pad.x+154,u.view.y-205),Vector2(246,108),u.sheet)
		u.put(u.pic("res://r13/art/well.webp",_spring,Vector2(78,78)),Vector2(53,53))
		u.put(_text(u,_spring,"噴泉補給",27,u.CREAM),Vector2(161,35))
		_stock=_text(u,_spring,"",22,Color("94efdc"))
	var bottles:int=u.game.fire.potions
	if u.game.keep.has("return21"):bottles=int(u.game.keep.return21.now.get("bottles",bottles))
	var line:="藥水 %d／3"%bottles
	if _stock.text!=line:
		_stock.text=line
		_stock.reset_size()
		u.put(_stock,Vector2(161,72))

func _potion(u:CanvasLayer) -> void:
	if not is_instance_valid(_drink) or not u.rect_of("r21_drink").has_area():
		if is_instance_valid(_drink):_remove(u,"r21_drink",_drink)
		var center:=Vector2(u.pad.x+103,u.view.y-360)
		_drink=u.button("r21_drink","ring_small",center,Vector2(120,120),u.hud)
		u.put(u.pic(BOTTLE,_drink,Vector2(81,81)),Vector2(60,51))
		_count=_text(u,_drink,"",24,Color("d5ffed"))
	var n:int=u.game.fire.potions
	var line:="藥水 %d"%n
	if _count.text!=line:
		_count.text=line
		_count.reset_size()
		u.put(_count,Vector2(60,96))
	_drink.modulate.a=.55 if n==0 else 1.0

func _return_gate(u:CanvasLayer) -> void:
	var gate:RefCounted=u.game.fire.portal
	# 平常從暫停選單回城，施法中保留隨時取消。
	if gate.left<=0 or not gate.available(u.game):
		if is_instance_valid(_portal):_remove(u,"r23_portal",_portal)
		_portal=null
		return
	if not is_instance_valid(_portal) or not u.rect_of("r23_portal").has_area():
		if is_instance_valid(_portal):_remove(u,"r23_portal",_portal)
		_portal=u.button("r23_portal","ring_small",Vector2(u.pad.x+235,u.view.y-360),Vector2(120,120),u.hud)
		u.put(u.pic(gate.GATE,_portal,Vector2(79,85)),Vector2(60,49))
		_timer=_text(u,_portal,"",24,Color("adebff"))
	var line:="取消 %d"%ceili(gate.left)
	if _timer.text!=line:
		_timer.text=line
		_timer.reset_size()
		u.put(_timer,Vector2(60,96))

func _choice(u:CanvasLayer,node:TextureRect,id:String,txt:String,at:Vector2,extent:Vector2,main:=false) -> TextureRect:
	if is_instance_valid(node):
		if txt!="" and node.get_meta("caption","")==txt and u.rect_of(id)==Rect2(at-extent*.5,extent):return node
		_remove(u,id,node)
	if txt=="":return null
	node=u.button(id,"btn_main" if main else "btn_side",at,extent,u.hud)
	var label:=_text(u,node,txt,26,Color("281302") if main else u.CREAM)
	if main:
		label.add_theme_constant_override("outline_size",0)
		label.add_theme_color_override("font_shadow_color",Color(1,.9,.6,.45))
	label.scale=Vector2.ONE*minf(1.0,(extent.x-25.0)/maxf(1,label.size.x))
	u.put(label,extent*.5-Vector2(0,2))
	node.set_meta("caption",txt)
	return node

func _camp(u:CanvasLayer) -> void:
	var g:Node2D=u.game
	var fire:RefCounted=g.fire
	var at:Vector2=fire.spot
	if not _mark:_mark=_text(u,u.hud,"營火",24,Color("ffd287"))
	_mark.hide()
	var inside:bool=g.journey.inside()
	var can_look:bool=g.mode=="room" and fire.portal.left<=0 and not g.trail.expanded and not g.next.is_valid()
	site26=_choice(u,site26,"site26",_site_text if can_look else "",Vector2(u.pad.x+246,u.view.y-360),Vector2(144,100),true)
	if not inside and at.is_finite():
		var p:Vector2=g.to_screen(g.room.to_px(at))-Vector2(0,112)
		if p.y>202 and p.x>u.pad.x+48 and p.x<u.view.x-u.pad.x-48 and p.y<u.view.y-42 \
				and (p.x>u.pad.x+340 or p.y<u.view.y-u.pad.y-544) \
				and (p.x<u.view.x-u.pad.x-450 or p.y<u.view.y-u.pad.y-504):
			_mark.show()
			u.put(_mark,p)
	var field:=not inside and is_instance_valid(g.trail.field)
	var ask:String=g.room.hint() if field else ""
	var other:=""
	var last26:=""
	if field and ask!="" and g.room.tasks.has(g.room.map.here):
		var options:Array=g.room.tasks[g.room.map.here].view().options
		if options.size()>1:other=options[1].label
		if options.size()>2:last26=options[2].label
	if not field and not inside and fire.near_fire:
		ask="營火傳送回村" if fire.ready_to_travel else "重試存檔並回村"
	# 事件選項同列且同色，保留環境線索和完整代價，避開中央人物與招式輪。
	var count:=3 if last26!="" else 2 if other!="" else 1
	var available:float=u.view.x-u.pad.x*2-776
	var width:=minf(304,floorf((available-8*(count-1))/count))
	var bottom:float=57 if u.rect_of("first_wear").has_area() else 136
	var origin:=Vector2(u.view.x*.5-61-(count-1)*(width+8)*.5,u.view.y-u.pad.y-bottom)
	var gap:=Vector2(width+8,0)
	var extent:=Vector2(width,88)
	action=_choice(u,action,"r21_camp",ask,origin,extent,count==1)
	alt=_choice(u,alt,"r23_alt",other,origin+gap,extent)
	third26=_choice(u,third26,"r23_third",last26,origin+2*gap,extent)

func tick(u:CanvasLayer) -> void:
	var g:Node2D=u.game
	var layout:=Vector4(u.view.x,u.view.y,u.pad.x,u.pad.y)
	if layout!=_last_layout:
		hide(u)
		_last_layout=layout
	if not g.fire.unlocked(g) or u.return_active() or g.ad_on or g.trail.expanded:
		hide(u)
		return
	if g.mode=="village" and u.page=="home":
		if not g.keep.has("r22"):_home(u)
	elif u.page=="" and g.mode in ["room","boss"] and u.hud.visible and not g.hero.dead() and not g.won and not (u.outing and u.outing.panel):
		_potion(u)
		_return_gate(u)
		_camp(u)
	else:
		hide(u)
		return
	_message(u)

# 原 UI 仍先詢問地圖手勢。房間模式讓事件直接交回原本的觸控程式。
func rect_of(_id:String) -> Rect2:return Rect2()
func press(_p:Vector2,_id:int) -> bool:return false
func move(_p:Vector2,_id:int) -> void:pass
func release(_p:Vector2,_id:int) -> bool:return false
func close_map() -> void:held=-99

func confirm(u:CanvasLayer) -> void:
	var c:Vector2=u.view*.5
	u.put(u.plate("panel",u.sheet,Vector2(752,404)),c)
	u.put(u.word("放棄這趟冒險？",u.sheet,38,u.serif,u.GOLD),c+Vector2(0,-124))
	u.put(u.word("另開新局後，就不能回到這次的進度。",u.sheet,26,u.sans),c+Vector2(0,-30))
	u.button("r21_cancel","btn_main",c+Vector2(-155,97),Vector2(272,86),u.sheet,"保留進度",29)
	u.button("r21_abandon","btn_side",c+Vector2(155,97),Vector2(272,86),u.sheet,"確定放棄",27)
