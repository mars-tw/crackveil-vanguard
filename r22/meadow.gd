extends Node2D
## 草地使用正式石犬的 tell、strike、hurt 和 death 幀。任一時刻最多兩隻追擊。
const HOME:=Vector2(835,203)
const SPAWN:=[Vector2(837,392),Vector2(519,480),Vector2(382,571),Vector2(1176,631),Vector2(1297,546)]
const DIR:="res://art/monsters/r9_m01_hound/"
var data:Dictionary
var dogs:Array[Dictionary]=[]
var host
var hero
var state:Dictionary
var cooldown:=0.0
var flash:=0.0
var paused:=false

func setup(owner_haven) -> void:
	host=owner_haven
	state=host.state
	hero=host.hero
	data=JSON.parse_string(FileAccess.get_file_as_string(DIR+"sheet.json"))
	for i in SPAWN.size():
		if i in state.down:continue
		var foot:=Node2D.new()
		add_child(foot)
		foot.position=SPAWN[i]
		var shade:=Sprite2D.new()
		shade.texture=load("res://art/fx/glow.png")
		shade.scale=Vector2(67,25)/shade.texture.get_size()
		shade.modulate=Color(.018,.02,.06,.89)
		foot.add_child(shade)
		var wolf:=Sprite2D.new()
		foot.add_child(wolf)
		wolf.texture=load(DIR+"side.webp")
		wolf.region_enabled=true
		wolf.region_filter_clip_enabled=true
		wolf.centered=false
		var spark:=Sprite2D.new()
		spark.texture=load("res://art/fx/hit.webp")
		spark.hframes=4
		spark.vframes=2
		spark.position.y=-21
		spark.scale=Vector2.ONE*68.0/(spark.texture.get_width()/4.0)
		spark.visible=false
		foot.add_child(spark)
		var dog:={"id":i,"foot":foot,"body":wolf,"spark":spark,"anim":"idle","time":i*.18,
			"hp":3,"hot":0.0,"side":1 if i<3 else -1,"rest":.0}
		dogs.append(dog)
		_pose(dog)

func _play(d:Dictionary,clip:String) -> void:
	if d.anim!=clip or clip=="hurt":
		d.anim=clip
		d.time=0.0

func _pose(d:Dictionary) -> void:
	var clip:Dictionary=data.clips[d.anim]
	var t:=fmod(float(d.time),float(clip.len)) if clip.loop else float(d.time)
	var n:=maxi(0,clip.at.bsearch(t,false)-1)
	var c:Array=data.cells[d.anim][0][n]
	d.body.region_rect=Rect2(c[1],c[2],c[3],c[4])
	d.body.offset=-Vector2(c[5],c[6])
	d.body.scale=Vector2(d.side,1)*.224
	d.spark.visible=d.hot>0
	if d.hot>0:d.spark.frame=clampi(int((.32-d.hot)*25),0,7)

func closest() -> Dictionary:
	var best:Dictionary={}
	var low:=INF
	for d in dogs:
		if d.hp<=0:continue
		var dist:float=hero.position.distance_to(d.foot.position)
		if dist<low:
			low=dist
			best=d
	return best

func _bite(d:Dictionary,dt:float,dist:float) -> void:
	if d.anim=="strike":
		if d.time-dt<.245 and d.time>=.245 and dist<53.0:
			state.hp=maxf(1.0,state.hp-3.0)
			flash=.17
		if d.time<data.clips.strike.len:return
		d.rest=2.6
	elif d.anim=="tell":
		if d.time>=data.clips.tell.len:_play(d,"strike")
		return
	elif d.anim=="hurt" and d.time<data.clips.hurt.len:return
	if dist<164.0 and dist>39.0:
		var dir:Vector2=d.foot.position.direction_to(hero.position)
		d.side=1 if dir.x>0 else -1
		var next:Vector2=d.foot.position+dir*36.0*dt
		for other in dogs:
			if other.id!=d.id and other.hp>0 and next.distance_to(other.foot.position)<34.0:
				next+=other.foot.position.direction_to(next)*dt*38.0
		if host.nav.walkable(next):d.foot.position=next
		_play(d,"walk")
	elif dist<=44 and d.rest<=0:_play(d,"tell")
	else:_play(d,"idle")

func _attack(d:Dictionary,spin:bool) -> void:
	hero.strike(d.foot.position-hero.position,spin)
	if spin:
		cooldown=4.0
		state.spun=true
	host.sound("skill" if spin else "swing")

func spin() -> void:
	if cooldown>0 or hero.busy>0:return
	var d:=closest()
	if d.is_empty() or hero.position.distance_to(d.foot.position)>96:
		host.notice("點左上任務，帶你找石犬" if state.kills<5 else "點左上任務，帶你回村")
		return
	_attack(d,true)

func _impact() -> void:
	for d in dogs:
		if d.hp<=0:continue
		var diff:Vector2=d.foot.position-hero.position
		if diff.length()>(106.0 if hero.skill else 64.0):continue
		if not hero.skill and diff.normalized().dot(hero.facing)<.05:continue
		d.hp-=3 if hero.skill else 1
		d.hot=.32
		host.sound("hit")
		if d.hp<=0:
			_play(d,"death")
			state.down.append(d.id)
			state.kills=state.down.size()
			if state.kills==5:state.step=3
			if not host.persist("kill"):return
			if state.kills==5:host.notice("五隻都倒了。回村找杜衡！")
			elif state.kills==1:host.notice("西邊還有兩隻。試試旋斬！")
			elif state.kills==3:host.notice("東邊的草叢在動。")
			else:host.notice("石犬　%d / 5"%state.kills)
		else:_play(d,"hurt")
		if not hero.skill:break

func advance(dt:float,velocity:Vector2) -> void:
	cooldown=maxf(cooldown-dt,0)
	flash=maxf(flash-dt,0)
	hero.sprite.modulate=Color(1,.54,.46) if flash>0 else Color.WHITE
	if hero.advance(dt,velocity):_impact()
	for d in dogs:
		d.time+=dt
		d.hot-=dt
		d.rest-=dt
		if d.hp<=0:
			if d.time>=data.clips.death.len:d.foot.hide()
		else:_bite(d,dt,hero.position.distance_to(d.foot.position))
		if d.foot.visible:_pose(d)
	if hero.busy>0 or velocity.length()>6:return
	var d:=closest()
	if not d.is_empty() and hero.position.distance_to(d.foot.position)<=55:_attack(d,false)
