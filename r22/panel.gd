extends Control
const INK:=Color("2b180c")
const WARM:=Color("ffe6a9")
const LIGHT:=Color("fffbec")
const AQUA:=Color("a2ffed")
const FONT:=preload("res://r22/text.ttf")
const UI:="res://art/ui/"
var host
var menu:=Control.new()
var overlay:=Control.new()
var tracker:TextureButton
var talk:TextureButton
var speed:TextureButton
var potion:TextureButton
var vitals:Label
var toast:Label
var saved:Label
var stick:TextureRect
var knob:TextureRect
var heading:Label
var banner:Label
var safe:=Vector2.ZERO
var tip_time:=0.0
var save_time:=0.0
var page:=""
var details:Dictionary={}
var film_t:=0.0

func pic(parent:Node,tex:Texture2D,box:Rect2) -> TextureRect:
	var item:=TextureRect.new()
	item.texture=tex
	item.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	item.mouse_filter=MOUSE_FILTER_IGNORE
	item.position=box.position
	item.size=box.size
	parent.add_child(item)
	return item

func label(parent:Node,txt:String,box:Rect2,px:int,col:=LIGHT,left:=false) -> Label:
	var l:=Label.new()
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",col)
	if col!=INK:
		l.add_theme_constant_override("outline_size",6)
		l.add_theme_color_override("font_outline_color",Color("0c0e19ec"))
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.position=box.position
	l.text=txt
	l.size=box.size
	parent.add_child(l)
	return l

func button(parent:Node,id:String,txt:String,box:Rect2,gold:=false,px:=28) -> TextureButton:
	var b:=TextureButton.new()
	b.name=id
	b.ignore_texture_size=true
	b.stretch_mode=TextureButton.STRETCH_SCALE
	b.focus_mode=FOCUS_NONE
	b.mouse_filter=MOUSE_FILTER_STOP
	var key:=UI+("btn_main" if gold else "btn_side")
	b.texture_normal=load(key+".png")
	b.texture_pressed=load(key+"_down.png")
	b.position=box.position
	b.size=box.size
	b.pressed.connect(func():host.action(id))
	parent.add_child(b)
	var l:=label(b,txt,Rect2(Vector2.ZERO,b.size),px,INK if gold else LIGHT)
	l.name="Text"
	l.clip_text=true
	return b

func setup(owner_haven) -> void:
	host=owner_haven
	mouse_filter=MOUSE_FILTER_IGNORE
	for c in [overlay,menu]:
		add_child(c)
		c.mouse_filter=MOUSE_FILTER_IGNORE
	close()
	tracker=button(overlay,"track","",Rect2(0,0,554,86),false,29)
	tracker.get_node("Text").add_theme_color_override("font_color",WARM)
	speed=button(overlay,"quick","快速前往",Rect2(0,0,216,88),false,27)
	talk=button(overlay,"use","",Rect2(0,0,280,101),true,32)
	potion=button(overlay,"potion","",Rect2(0,0,178,88),false,27)
	vitals=label(overlay,"",Rect2(0,0,290,60),25,LIGHT,true)
	toast=label(overlay,"",Rect2(0,0,750,54),29,WARM)
	saved=label(overlay,"已存檔",Rect2(0,0,163,52),23,AQUA)
	heading=label(overlay,"",Rect2(0,0,270,65),28,WARM)
	banner=label(overlay,"",Rect2(0,0,620,56),25,AQUA)
	stick=pic(overlay,load(UI+"stick_base.png"),Rect2(0,0,181,181))
	stick.modulate.a=.69
	knob=pic(stick,load(UI+"stick_knob.png"),Rect2(48,48,85,85))

func adjust(screen:Vector2,margin:Vector2) -> void:
	var rate:=minf(screen.x/1280.0,screen.y/720.0)
	scale=Vector2.ONE*rate
	size=screen/rate
	safe=margin/rate+Vector2(24,14)
	var corner:=size-safe
	tracker.position=safe
	vitals.position=safe+Vector2(15,82)
	speed.position=Vector2(corner.x-speed.size.x,safe.y)
	heading.position=Vector2(corner.x-271,safe.y+85)
	stick.position=Vector2(safe.x+26,corner.y-200)
	talk.position=corner-talk.size-Vector2(8,13)
	potion.position=Vector2(corner.x-190,corner.y-211)
	saved.position=Vector2(maxf(size.x*.5-82,safe.x+544),safe.y+14)
	toast.position=Vector2(size.x*.5-375,corner.y-96)
	banner.position=Vector2(size.x*.5-310,corner.y-135)
	menu.position=(size-Vector2(1280,720))*.5

func close() -> void:
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	menu.hide()
	overlay.show()
	page=""
	film_t=0
	if host:host.halt()

func open(key:String) -> void:
	close()
	page=key
	overlay.hide()
	menu.show()

func intro(frame:int) -> void:
	open("intro")
	var photo:=pic(menu,load("res://r14/art/story/opening_%02d.webp"%[1,3,5][frame]),Rect2(-menu.position,size))
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic(menu,load(UI+"panel.png"),Rect2(115,536,1050,142)).modulate.a=.93
	label(menu,["收攤那晚，橋那頭有人喊阿葵。","「姨，幫我留碗湯。我去一下就回來。」","你追到了橋上。雪地裡，腳印斷了。"][frame],Rect2(164,551,953,102),35,WARM)
	button(menu,"skip","跳過",Rect2(990,42,205,94))
	film_t=2.8
	details.frame=frame

func dialog(who:String,title:String,line:String,keys:Array,portrait:="",mood:=0,icon:="") -> void:
	open("dialog")
	pic(menu,load(UI+"panel.png"),Rect2(105,202,1070,481))
	var x:=175
	if portrait!="":
		var face:=AtlasTexture.new()
		face.atlas=load("res://r14/art/faces/"+portrait+".webp")
		face.region=Rect2(mood%2*352,floori(mood/2.0)*400,352,400)
		face.filter_clip=true
		pic(menu,face,Rect2(139,281,280,318))
		x=432
	elif icon!="":
		pic(menu,load(icon),Rect2(150,272,237,237))
		x=421
	label(menu,who,Rect2(x,241,690,52),30,AQUA,true)
	label(menu,title,Rect2(x,294,690,62),37,WARM,true)
	var body:=label(menu,line,Rect2(x,364,1118-x,147),30,LIGHT,true)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing",5)
	var width:float=(935.0-18*(keys.size()-1))/keys.size()
	for i in keys.size():
		button(menu,keys[i][0],keys[i][1],Rect2(173+i*(width+18),536,width,97),i==keys.size()-1,28)

func quick(ids:Array) -> void:
	open("quick")
	pic(menu,load(UI+"panel.png"),Rect2(123,28,1034,664))
	label(menu,"快速前往",Rect2(195,69,516,65),37,WARM,true)
	button(menu,"close","返回",Rect2(877,65,217,91))
	for i in ids.size():
		var id:String=ids[i]
		var txt:String={"bell":"聽鈴聲","iron":"超級地獄級","voyage":"裂隙遠征"}.get(id,host.nav.NAMES.get(id,"角色選單"))
		var cols:=5 if ids.size()>16 else 4
		var col:=i%cols
		var row:=floori(i/float(cols))
		var pitch:=960./cols
		button(menu,"go_"+id,txt,Rect2(166+pitch*col,171+119*row,pitch-12,99),id==host.goal() or id=="bell",25)

func update(dt:float) -> void:
	if page=="intro":
		film_t-=dt
		if film_t<=0:
			if details.frame==2:host.action("skip")
			else:intro(details.frame+1)
	if page!="":return
	save_time-=dt
	tip_time-=dt
	toast.visible=tip_time>0
	saved.visible=save_time>0
	knob.position=Vector2(48,48)+host.axis*58
	var s:Dictionary=host.state
	var field:bool=is_instance_valid(host.meadow)
	var tag:String=host.near
	var text:String=host.tracker()
	var track:Label=tracker.get_node("Text")
	if track.text!=text:
		track.text=text
		track.add_theme_font_size_override("font_size",mini(29,floori(29.0*490/maxf(1,FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,29).x))))
	vitals.text="生命 %d / %d   藥水 %d/3"%[ceili(s.hp),ceili(s.max_hp),s.potions]
	heading.text="村外草地" if field else "月牙村　"+str(host.options.get("title26","") if host.options.get("title26","")!="" else host.phase_name)
	speed.visible=not field
	speed.get_node("Text").text="快速前往" if s.step>=5 else "沿路指引"
	potion.visible=field or (s.hp<s.max_hp and s.potions>0)
	potion.get_node("Text").text="喝藥 × %d"%s.potions
	talk.visible=tag!="" or field
	banner.visible=not toast.visible
	banner.text=host.cue()
	banner.position.y=safe.y+146 if s.step<5 else size.y-safe.y-135
	if field and tag=="":
		talk.get_node("Text").text="旋斬" if host.meadow.cooldown<=0 else "旋斬　%.1f"%host.meadow.cooldown
		talk.visible=s.step==2
	elif tag!="":talk.get_node("Text").text=host.use_text(tag)
