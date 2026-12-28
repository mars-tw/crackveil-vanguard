extends RefCounted
## 戰鬥鍵與配招共用原畫。圖集按技能 ID 對應，換位置不會換圖。
const ATLAS:=preload("res://r15/atlas.gd")
const TILES:={
	"charge":17,"leap":12,"shout":19,"quake":15,"hook":13,"counter":7,"rampage":9,"cataclysm":23,
	"bone_spear":6,"summon":0,"corpse":9,"cage":22,"drain":18,"curse":15,"corrosion":16,"bone_wall":11,"legion":4,"requiem":17,
	"chain":0,"bolt":6,"orb":12,"blink":21,"thunder_wall":14,"static_field":3,"lance":2,"overload":11,"tempest":10,"judgement":9
}
const EXTRA:={"axe":"res://art/hero/icons/r12_w06.webp","whirlwind":"res://art/ui/icon_spin.png",
	"attack":"res://art/ui/icon_dash.png","dodge":"res://art/ui/icon_roll.png","":"res://art/ui/ic_lock.png"}
const DISC:="res://art/fx/disc.png"
const GLOW:="res://art/fx/glow.png"
const AMBER:=Color("ffe197")
const MINT:=Color("95f6d5")
const ICE:=Color("d8e9ff")
const IDS:=["skill","spell2","spell3","spell4","spell5","dodge","attack"]
# 720 / 320 × 52 = 117。命中方框不重疊，中心留給普攻，閃避和大招在下弧。
const OFFSETS:=[Vector2(-150,0),Vector2(-75,-134),Vector2(75,-134),Vector2(150,0),Vector2(75,134),Vector2(-75,134),Vector2.ZERO]
const LOCKS:=["","","過首關","5 級","8 級"]
var wheel:Control
var cue:Label
var crop:Shader
var clock:=0.0
var refresh:=0.0
var key_class:=""
var trial:=""
var equipped:Array=[]
var gear_call:TextureRect
var offered:=""

static func trial_id(g:Node2D) -> String:
	if not g.first.trial(g):return ""
	var book:Array=g.skill_book()
	return str(book[2].id) if book.size()>=3 else ""

static func art(cid:String,id:String) -> Texture2D:
	if EXTRA.has(id):return load(EXTRA[id])
	return ATLAS.tile(cid,int(TILES[id]))

func _face(u:CanvasLayer,host:Control,cid:String,id:String,diameter:float) -> TextureRect:
	var size:=Vector2.ONE*diameter
	u.put(u.pic(DISC,host,size),Vector2.ZERO)
	if id=="":return u.put(u.pic(EXTRA[id],host,Vector2.ONE*diameter*.66),Vector2(0,-6)) as TextureRect
	var icon:TextureRect=u.pic(DISC,host,size)
	# 冷卻盤的透明通道裁切原圖。在此對應原畫圖集的座標，避免每次開關讀回顯示記憶體。
	if not crop:
		crop=Shader.new()
		crop.code="""shader_type canvas_item;
uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform vec4 region = vec4(0.0,0.0,1.0,1.0);
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 face = texture(artwork, region.xy + UV * region.zw);
	COLOR = tint * face;
	COLOR.a *= texture(TEXTURE, UV).a;
}"""
	var mat:=ShaderMaterial.new()
	mat.shader=crop
	var tile:=art(cid,id)
	if tile is AtlasTexture:
		var src:=tile as AtlasTexture
		var start:=src.region.position/src.atlas.get_size()
		var span:=src.region.size/src.atlas.get_size()
		mat.set_shader_parameter("artwork",src.atlas)
		mat.set_shader_parameter("region",Vector4(start.x,start.y,span.x,span.y))
	else:
		mat.set_shader_parameter("artwork",tile)
	icon.material=mat
	u.put(icon,Vector2.ZERO)
	return icon

static func caption(u:CanvasLayer,host:Node,txt:String,px:int,col:Color,at:Vector2) -> Label:
	var label:Label=u.word(txt,host,px,u.sans,col)
	label.add_theme_color_override("font_outline_color",Color("100e18"))
	label.add_theme_constant_override("outline_size",6)
	u.put(label,at)
	return label

func arrange(u:CanvasLayer) -> void:
	var g:Node2D=u.game
	if wheel:
		wheel.hide()
		wheel.queue_free()
	gear_call=null
	offered=""
	u.class_keys.clear()
	if not g.spells or not g.hero.job.has("skills"):
		wheel=null
		return
	key_class=g.active_class
	trial=trial_id(g)
	equipped=g.hero.job.skills.duplicate()
	var book:Dictionary={}
	for item in g.skill_book():book[item.id]=item
	var center:=Vector2(u.view.x-u.pad.x-218,u.view.y-u.pad.y-218)
	wheel=Control.new()
	wheel.visible=g.mode in ["room","boss"] and u.page in ["","loot"]
	wheel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	u.hud.add_child(wheel)
	cue=caption(u,wheel,"",24,AMBER,Vector2.ZERO)
	refresh=0.0
	for i in 7:
		var slot:=i+1
		var id:String=equipped[i] if slot<=5 else IDS[i]
		var name_:String="普攻" if i==6 else "閃避" if i==5 else ""
		if slot<=5:
			name_=str(book[id].name) if id!="" else "技能" if g.skill_slot_open(slot) else LOCKS[i]
		var at:Vector2=center+OFFSETS[i]
		var width:=140.0 if i==6 else 120.0
		var size:=Vector2.ONE*width
		var node:=Control.new()
		node.mouse_filter=Control.MOUSE_FILTER_IGNORE
		node.position=at
		wheel.add_child(node)
		var glow:TextureRect=u.pic(GLOW,node,size*1.52)
		u.put(glow,Vector2.ZERO)
		glow.visible=false
		var special:bool=i==4 or i==6
		var face_w:=width*(.76 if special else .84)
		var icon:=_face(u,node,key_class,id,face_w)
		var mask:TextureRect=u.pic(DISC,node,Vector2.ONE*face_w)
		mask.material=ShaderMaterial.new()
		mask.material.shader=load("res://shaders/cooldown.gdshader")
		mask.self_modulate.a=.84
		u.put(mask,Vector2.ZERO)
		var ring:TextureRect=u.pic("ring_big" if special else "ring_small",node,size)
		u.put(ring,Vector2.ZERO)
		var tint:Color=AMBER if i==4 else u.CREAM if id!="" else ICE
		var label:=caption(u,node,name_,24 if name_.length()<=3 else 22,tint,Vector2(0,width*.307))
		var count:=caption(u,node,"",35,Color.WHITE,Vector2.ZERO)
		count.visible=false
		if i==4:caption(u,node,"大招",19,AMBER,Vector2(0,-44))
		elif trial!="" and id==trial:caption(u,node,"試用",22,MINT,Vector2(0,-43))
		u.buttons.append({"id":IDS[i],"rect":Rect2(at-size*.5,size),"node":node,"tex":"","page":false,"slot":slot})
		u.class_keys.append({"node":node,"icon":icon,"mask":mask,"ring":ring,"slot":slot,
			"title":label,"count":count,"glow":glow,"id":id,"alert":false})

func _refresh_cue(u:CanvasLayer) -> void:
	var msg:String=u.game.skill_prompt()
	if cue.text!=msg:
		cue.text=msg
		cue.reset_size()
		var room:float=u.view.x-u.pad.x*2-752
		cue.scale=Vector2.ONE*minf(1.0,room/maxf(1,cue.size.x))
		u.put(cue,Vector2(u.view.x*.5-66,u.view.y-u.pad.y-60))
	for k in u.class_keys:
		if k.slot<=5:k.alert=u.game.skill_alert(k.slot)

func tick(u:CanvasLayer,show_keys:bool,dt:float) -> void:
	var g:Node2D=u.game
	if wheel:wheel.visible=show_keys
	if not show_keys or not g.spells:return
	if not wheel or key_class!=g.active_class or equipped!=g.hero.job.skills or trial!=trial_id(g):
		u.layout()
		if not wheel:return
	_first_item(u)
	var h:Node2D=g.hero
	clock+=dt
	refresh-=dt
	if refresh<=0:
		refresh=.15
		_refresh_cue(u)
	cue.visible=u.page=="" and g.in_combat() and u.line_t<=0 and not (u.outing and u.outing.panel)
	for k in u.class_keys:
		var left:=0.0
		var full:=1.0
		var limit:=false
		if k.id=="dodge":
			if h.rolls<=0:left=h.cool.dodge
			if left>0:full=g.growth.val("dodge.cool",float(h.moves.dodge.cool))
		elif k.id=="attack":
			if h.act.begins_with("atk"):
				full=float(h.moves[h.act].free)
				left=maxf(0,full-h.act_t)
		elif k.id!="":
			left=float(g.spells.cooldown.get(k.slot,0.0))
			if left>0:full=g.spells.duration(k.slot)
			limit=k.id=="summon" and g.spells.army.size()>=g.spells.soldier_limit
		k.mask.material.set_shader_parameter("left",clampf(left/maxf(.01,full),0,1))
		k.icon.modulate=Color(.57,.62,.72) if left>0 or limit else Color.WHITE
		k.ring.modulate=Color(.62,.67,.75) if k.id=="" and not k.alert else Color.WHITE
		var num:String="已滿" if limit else str(ceili(left)) if left>0 and k.id!="attack" else ""
		if k.count.text!=num:
			k.count.text=num
			k.count.visible=num!=""
			k.count.reset_size()
			u.put(k.count,Vector2(0,-7))
		var guided:bool=cue.visible and k.id!="" and cue.text.contains(k.title.text)
		k.glow.visible=k.alert or guided or (k.slot==5 and k.id!="" and left<=0.0)
		if k.glow.visible:
			k.glow.modulate=MINT if k.alert else AMBER
			k.glow.modulate.a=.70+.22*sin(clock*4.5) if k.alert or guided else .42

# 第一次拿到發光的裝備，按一下直接穿。只在有物件的時候登記按鈕。
func _first_item(u:CanvasLayer) -> void:
	var g:Node2D=u.game
	var id:String=g.first.gear(g) if u.page=="" and not (u.outing and u.outing.panel) else ""
	if id==offered:return
	offered=id
	if gear_call:
		gear_call.hide()
		gear_call.queue_free()
		gear_call=null
		u.buttons=u.buttons.filter(func(b):return b.id!="first_wear")
	if id=="" or not g.wardrobe.items.has(id):return
	var width:=minf(460.0,u.view.x-u.pad.x*2.0-754.0)
	var at:=Vector2(u.view.x*.5-70,u.view.y-u.pad.y-154)
	gear_call=u.button("first_wear","btn_main",at,Vector2(width,92),wheel)
	u.buttons.back().page=false
	u.put(u.pic(g.wardrobe.icon(id),gear_call,Vector2.ONE*70),Vector2(65,46))
	var title:String="穿上「%s」"%str(g.wardrobe.items[id].name)
	u.front._line(u,gear_call,title,Vector2(width*.5+32,44),28,width-156,Color("30180c"),true)

# 拾物卡只縮到搖桿和右弧之間，讓卡上的兩個按鈕與畫面同位。
func fit_loot(u:CanvasLayer,at:Vector2) -> void:
	var x0:float=u.pad.x+294
	var x1:float=u.view.x-u.pad.x-436
	var zoom:=minf(1.0,(x1-x0)/660.0)
	u.sheet.scale=Vector2.ONE*zoom
	u.sheet.position=Vector2((x0+x1)*.5,at.y)-at*zoom
	for b in u.buttons:
		if not b.page:continue
		b.rect=Rect2(u.sheet.position+b.rect.position*zoom,b.rect.size*zoom)
