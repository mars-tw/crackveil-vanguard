extends RefCounted
## 村口沿用村民四種表情的原畫。每頁只有一個任務動作，設定隨時可開。
const FACES:="res://r14/art/faces/"
const GOLD:=Color("ffe6ae")
const JADE:=Color("a5f2dd")
var tracker:TextureRect
var count:Label
var arrow:TextureRect
var back:TextureRect

func _portrait(u:CanvasLayer,panel:Control,id:String,pose:int) -> void:
	var rect:TextureRect=u.pic(FACES+id+".webp",panel,Vector2(256,291))
	var tile:=AtlasTexture.new()
	tile.atlas=rect.texture
	tile.region=Rect2((pose%2)*352,int(pose/2)*400,352,400)
	tile.filter_clip=true
	rect.texture=tile
	rect.position=Vector2(13,panel.size.y-307)

func village(g:Node2D,q:Dictionary,reward:String) -> void:
	var u:CanvasLayer=g.ui
	var edge:float=u.pad.x+24
	u.front._goal_panel(u,edge,u.view.x-edge,"村口　先鋒隊長 %d 級"%g.points.level)
	u.front._key(u,"set","設定",Vector2(u.view.x-edge-68,56),Vector2(136,76),26)
	var who:="長老　蒲伯"
	var id:="collector"
	var pose:=0
	var action:="r22_accept"
	var title:="接下任務"
	var line1:="你醒啦！村外的裂隙又開了。"
	var line2:="五隻石犬堵著橋，能幫忙嗎？"
	match str(q.stage):
		"hunt":
			action="r22_hunt"
			title="出村練習" if int(q.kills)==0 else "繼續練習"
			line1="石犬在村外的石階上。" if int(q.kills)==0 else "還剩 %d 隻石犬。"%(5-int(q.kills))
			line2="清完就回來，我有把劍要給你。"
		"reward":
			pose=1
			action="r22_claim"
			title="領取獎勵"
			line1="路通了！大夥兒能回家啦。"
			line2="這把舊堡衛劍就交給你了。"
		"equip":
			who="鐵匠　剛鐵"
			id="smith"
			pose=1
			action="r22_equip"
			title="換上新劍"
			line1="升到 %d 級了啊。來，手伸過來。"%g.points.level
			line2="按「換上新劍」，普攻會更痛。"
		"ready":
			pose=1
			action="r22_begin"
			title="進入第 1 關"
			line1="傳送門開了，前面就是月下廢城。"
			line2="打怪集能量，打倒守鑰者拿王門碎片。"
	var width:=minf(1160.0,u.view.x-2*edge)
	var panel:Control=u.plate("panel",u.sheet,Vector2(width,212),36)
	u.put(panel,Vector2(u.view.x*.5,u.view.y-u.pad.y-130))
	_portrait(u,panel,id,pose)
	var cx:float=(width-28)*.5
	var span:=width-594
	u.front._line(u,panel,who,Vector2(cx,44),28,span,GOLD,true)
	u.front._line(u,panel,line1,Vector2(cx,100),28,span,u.CREAM)
	u.front._line(u,panel,line2,Vector2(cx,151),28,span,u.CREAM)
	var show_item:bool=q.stage in ["reward","equip"]
	var x:float=width-171
	if show_item:
		u.put(u.pic("slot_pick",panel,Vector2.ONE*84),Vector2(x,59))
		u.put(u.pic(g.wardrobe.icon(reward),panel,Vector2.ONE*73),Vector2(x,59))
	var at:Vector2=panel.position+Vector2(x,148 if show_item else 108)
	u.button(action,"btn_main",at,Vector2(268,84 if show_item else 110),u.sheet,title,32)

func clear(u:CanvasLayer) -> void:
	u.buttons=u.buttons.filter(func(b):return b.id!="r22_return")
	for n in [tracker,arrow,back]:
		if is_instance_valid(n):
			n.hide()
			n.queue_free()
	tracker=null
	count=null
	arrow=null
	back=null

func hud(g:Node2D,n:int,total:int) -> void:
	var u:CanvasLayer=g.ui
	if not tracker:
		tracker=u.pic("ribbon",u.hud,Vector2(470,74))
		count=u.word("",tracker,29,u.serif,GOLD)
		arrow=u.pic("ic_up",u.hud,Vector2(44,52))
		arrow.self_modulate=Color(3.2,2,.84)
	var show:bool=u.page=="" and not g.hero.dead() and not g.next.is_valid()
	tracker.visible=show
	arrow.visible=false
	if back:back.visible=show and n>=total
	if not show:return
	u.put(tracker,Vector2(u.view.x*.5,55))
	var text:="村外石犬　%d／%d"%[n,total] if n<total else "石犬已清光，回村領獎"
	if count.text!=text:
		count.text=text
		count.reset_size()
		u.put(count,tracker.size*.5-Vector2(0,2))
	if n>=total:
		if not u.rect_of("r22_return").has_area():
			if back:back.queue_free()
			var at:=Vector2(u.view.x*.5-68,u.view.y-u.pad.y-95)
			back=u.button("r22_return","btn_main",at,Vector2(328,108),u.hud,"回村領獎",33)
		return
	var dist:=INF
	var target:=Vector2.ZERO
	for f in g.foes:
		if not f.alive:continue
		var d:float=f.spot.distance_to(g.hero.spot)
		if d<dist:
			dist=d
			target=f.spot
	if dist==INF or dist<2.25:return
	var hero:Vector2=g.to_screen(g.room.to_px(g.hero.spot,.9))
	var to:Vector2=g.to_screen(g.room.to_px(target,.9))-hero
	var direction:=to.normalized()
	arrow.visible=true
	arrow.rotation=direction.angle()+PI*.5
	var at:Vector2=hero+direction*minf(106.0,to.length()*.52)
	at=at.clamp(u.pad+Vector2(34,138),u.view-u.pad-Vector2(34,98))
	if at.y>u.view.y-u.pad.y-426:at.x=minf(at.x,u.view.x-u.pad.x-456)
	if at.y>u.view.y-316:at.x=maxf(at.x,u.pad.x+316)
	u.put(arrow,at)
