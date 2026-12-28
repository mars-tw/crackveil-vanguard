extends RefCounted
## 裝備效果的共用零件：「什麼時候＋條件＋做什麼＋冷卻」。每件寫在 data/gear_rules.json，這裡只有零件，不認得任何一件裝備。
## on：hit1 hit2 hit3 hit skillhit crit land3 landskill skill kill killlead dodge dodgeland near(閃過攻擊) hurt seal room boss loot still run every
var game:Node2D
var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/gear_rules.json"))
var rules:Array=[]
var _r12_worn:=false
var held:Dictionary={}          # 這條規則數到幾、冷卻剩多少：換裝備不重算
var buffs:Array=[]              # {id, t, until}
var patches:Array=[]            # 地上的東西：{p,r,t,dmg,slow,vuln,stun,heal,once}
var ward:=0                     # 擋幾次
var solid:=0.0                  # 幾秒打不死
var chip:=false                 # 下一下只掉 1 點
var imbue:=0.0                  # 普攻帶火
var gone:=0.0                   # 怪看不到你
var store:=0.0
var stored:=0.0
var shield_end:=0.0
var sharp:=0                    # 下幾刀必暴
var wave_next:=0.0
var recast:=false
var still:=0.0
var ran:=0.0
var calm:=0.0
var combo:=0
var combo_t:=0.0
var dodges:Array=[]
var clock:=0.0
var lamp:=Color(1.55,.70,.24)      # 腰燈的顏色，燈芯會換
var pad:=0.0                    # 王第一下少受幾點
var regen:=[0.0,0.0,0.0]
var last_dodge:=-9.0
var log:Dictionary={}           # 觸發過幾次，測試看這個
var poisoned:Dictionary={}      # foe -> 剩餘毒蝕秒數
var _poison_t:=0.0

## 身上這一套有哪些規則。套裝照件數給
func load_worn(w:RefCounted) -> void:
	rules=[]
	_r12_worn=false
	game.growth.drop("rule:")
	game.growth.drop("while:")
	var count:={}
	var list:=[]
	for s in w.worn:
		var id:String=w.items[w.worn[s]].id
		list.append(w.r15_forge.effect_row(w.r15_state,w,w.worn[s],book.items) if w.r15_forge else [id,book.items.get(id,{})])
		for k in book.sets:
			if id in book.sets[k].members:count[k]=count.get(k,0)+1
	for k in count:
		if book.sets[k].has("need") and not list.any(func(q):return q[0]==book.sets[k].need):continue
		for n in book.sets[k].steps:
			if count[k]>=int(n):list.append(["%s/%s"%[k,n],book.sets[k].steps[n]])
	lamp=Color(1.55,.70,.24)
	if game.hero.look and game.hero.look.core_tone!=Color.BLACK:lamp=game.hero.look.core_tone*1.45
	for q in list:
		var d:Dictionary=q[1]
		if d.has("lamp"):lamp=Color(d.lamp[0],d.lamp[1],d.lamp[2])
		if d.has("mods"):game.growth.put("rule:"+q[0],d.mods)
		var i:=0
		var active:Array=d.get("rules",[])
		if d.has("hidden_rules"):
			_r12_worn=true
			if w.hidden_done.has(d.hidden_id):active=active+d.hidden_rules
		for r in active:
			var key:="%s:%d"%[q[0],i]
			if not held.has(key):held[key]={"n":0,"wait":0.0,"used":false}
			rules.append({"key":key,"r":r,"h":held[key]})
			i+=1

func fresh() -> void:
	held.clear()
	for b in buffs:game.growth.drop("fx:"+b.id)
	buffs.clear()
	patches.clear()
	poisoned.clear()
	ward=0
	solid=0
	chip=false
	imbue=0
	gone=0
	store=0
	stored=0
	sharp=0
	wave_next=0
	recast=false
	shield_end=0
	pad=0
	regen=[0.0,0.0,0.0]
	load_worn(game.wardrobe)

func _ok(c:Dictionary,x:Dictionary) -> bool:
	var h:Node2D=game.hero
	for k in c:
		var v:Variant=c[k]
		match k:
			"n":if int(x.get("n",0))<int(v):return false
			"kills":if int(x.get("kills",0))<int(v):return false
			"lead":if not (x.has("foe") and is_instance_valid(x.foe) and (x.foe==game.boss or x.foe.kind in ["puppet","bearer","heap"])):return false
			"weak":if not (x.has("foe") and x.foe.hp<x.foe.hp_max*float(v)):return false
			"slowed":if not (x.has("foe") and x.foe.slow_t>0):return false
			"near":if x.get("far",false):return false
			"below":if h.hp>=h.hp_max*float(v):return false
			"above":if h.hp<h.hp_max*float(v):return false
			"seals":if game.seals<int(v):return false
			"seal":if (game.mode=="room" and game.room.meta.seal and h.spot.distance_to(game.seal_spot())<2.5)!=bool(v):return false
			"boss":if not (game.boss and game.boss.alive and game.boss.state!="wait"):return false
			"last":if game.alive()>0:return false
			"twice":if dodges.size()<2:return false
			"still":if still<float(v):return false
			"dodged":if clock-last_dodge>float(v):return false
			"buffed":if not buffs.any(func(b):return b.id==v):return false
			"borrow":if not game.keep.has("borrow"):return false
			"late":if game.time_full-game.time_used>float(v):return false
			"onfire":if not (x.has("foe") and patches.any(func(p):return p.has("dmg") and p.p.distance_to(x.foe.spot)<float(p.r)+.6)):return false
	return true


var _r12_deaths:Dictionary={}

func r12_bind(spells:RefCounted) -> void:
	_r12_deaths.clear()
	if spells.soldier.is_connected(_r12_soldier):return
	spells.soldier.connect(_r12_soldier)
	spells.cue.connect(_r12_cue)
	spells.landed.connect(_r12_spell_hit)

func _r12_soldier(uid:int,clip:String,at:Vector2,_face:Vector2) -> void:
	if clip=="":
		_r12_deaths.erase(uid)
		return
	if clip=="death" and not _r12_deaths.has(uid):
		_r12_deaths[uid]=true
		fire("r12_fall",{"end":at})

func _r12_cue(id:String,origin:Vector2,end:Vector2,duration:float) -> void:
	if id in ["summon","blink","orb"]:
		fire("r12_cast_"+id,{"origin":origin,"end":end,"duration":duration})

func _r12_spell_hit(id:String,foe:Node2D,origin:Vector2,_amount:float,_level:int) -> void:
	fire("r12_hit_"+id,{"foe":foe,"origin":origin,"end":foe.spot})

func _r12_center(place:String,x:Dictionary,at:Vector2) -> Vector2:
	if place=="here":return game.hero.spot
	if place=="origin":return x.origin
	if place=="end":return x.end
	return at

func _r12_ring(center:Vector2,a:Array) -> void:
	game.fx.ability_hit(center,str(a[6]),1.25)
	game.fx.slam(center,float(a[3])*.75)
	for f in _near(center,float(a[3])):
		if float(a[4])>0:_hurt(f,float(a[4]),2)
		if f!=game.boss and float(a[5])>0:f.stun=maxf(f.stun,float(a[5]))

func _r12_chase(target:Node2D,origin:Vector2,a:Array) -> void:
	if not is_instance_valid(target) or not target.alive:
		if float(a[4])<=0:return
		var choices:=_near(origin,float(a[4]))
		if choices.is_empty():return
		choices.sort_custom(func(l,r):return l.spot.distance_squared_to(origin)<r.spot.distance_squared_to(origin))
		target=choices[0]
	if a[5]=="electric":game.fx.bolt(target.spot)
	else:game.fx.wave_at(target.spot)
	_hurt(target,float(a[3]),2)

func _r12_tether(center:Vector2,r:float,speed:float) -> void:
	for f in _near(center,r):
		if f==game.boss or f.spot.distance_to(center)<=.8:continue
		game.fx.arc(f.spot,center,Color(.82,.63,.29))
		f.push=(center-f.spot).normalized()*speed

func _r12_line(start:Vector2,to_point:Variant,a:Array) -> void:
	var finish:Vector2=game.hero.spot if to_point==null else to_point
	if start.distance_squared_to(finish)<.0001:return
	var count:=0
	game.fx.arc(start,finish,Color(.75,.34,.92) if float(a[4])>0 else Color(1,.88,.26))
	for f in _near(start,start.distance_to(finish)+float(a[2])):
		var p:=Geometry2D.get_closest_point_to_segment(f.spot,start,finish)
		if f.spot.distance_to(p)>float(a[2])+f.radius:continue
		_hurt(f,float(a[3]),2)
		if f!=game.boss and float(a[6])>0:f.stun=maxf(f.stun,float(a[6]))
		count+=1
	if count>0 and float(a[4])>0:_act(["heal",minf(float(a[5]),count*float(a[4]))],{},"r12_line")

func _r12_eye(at:Vector2,reach:float,share:float) -> void:
	var targets:=_near(at,reach)
	if targets.is_empty():return
	targets.sort_custom(func(l,r):return l.spot.distance_squared_to(at)<r.spot.distance_squared_to(at))
	game.fx.arc(at,targets[0].spot,Color(1,.86,.22))
	_hurt(targets[0],share,2)

func fire(on:String,x:={}) -> void:
	if "camp" in game:game.camp.fire(game,on,x)
	for q in rules:
		if q.r.on!=on or not _ok(q.r.get("if",{}),x):continue
		var h:Dictionary=q.h
		if h.wait>0 or q.r.has("once") and h.used or q.r.has("max") and h.get("all",0)>=int(q.r.max):continue
		h.n+=1
		if h.n<int(q.r.get("every",1)):continue
		h.n=0
		h.used=true
		h.all=h.get("all",0)+1
		h.wait=float(q.r.get("cd",0))
		log[q.key]=log.get(q.key,0)+1
		for a in q.r.do:_act(a,x,q.key)
	if _r12_worn and on in ["dodge","near","hurt","dodgeland","kill","killlead","critkill","pickup","room","seal","boss"]:game.wardrobe.r12_event(on)

## 追加傷害（月刃、落雷、火、衝擊）共用一個倍率 extra
func power() -> float:
	return 52.0*game.growth.val("atk.power",1.0)*game.growth.val("extra",1.0)

func _near(at:Vector2,r:float) -> Array:
	return game.foes.filter(func(f):return f.alive and f.spot.distance_to(at)<r+f.radius and (f!=game.boss or not f.state in ["wait","rise"]))

func _hurt(f:Node2D,share:float,level:=1) -> void:
	if is_instance_valid(f) and f.alive and f.hurt(int(power()*share),game.hero.spot,level):
		E.hit.emit(f.spot,game.hero.spot,f.data.stuff,level,1)

func _act(a:Array,x:Dictionary,key:String) -> void:
	var h:Node2D=game.hero
	var at:Vector2=x.foe.spot if x.has("foe") and is_instance_valid(x.foe) else h.spot
	match a[0]:
		"r12_fork": # 分岔角、射程、傷害係數
			for side in [-1,1]:
				var dir:Vector2=h.act_dir.rotated(deg_to_rad(float(a[1])*side))
				game.fx.wave(h.spot,dir)
				for f in _near(h.spot,float(a[2])):
					var off:Vector2=f.spot-h.spot
					if off.dot(dir)>0 and absf(off.cross(dir))<.55+f.radius:
						game.after(off.length()/11.0,_hurt.bind(f,float(a[3])))
		"r12_ring": # 中心、延遲、半徑、傷害係數、暈眩秒數、特效
			var center:Vector2=_r12_center(str(a[1]),x,at)
			if float(a[2])>0:
				game.fx.pool(center,float(a[2]),Color(.75,.45,.12),float(a[3])/1.15)
				game.after(float(a[2]),_r12_ring.bind(center,a))
			else:_r12_ring(center,a)
		"r12_chase": # 每隔幾秒、次數、傷害係數、原目標死亡後的轉移半徑、特效
			for i in int(a[2]):game.after(float(a[1])*(i+1),_r12_chase.bind(x.get("foe"),at,a))
		"r12_tether": # 中心、半徑、拉力、次數、間隔
			var center:Vector2=_r12_center(str(a[1]),x,at)
			_r12_tether(center,float(a[2]),float(a[3]))
			for i in range(1,int(a[4])):game.after(float(a[5])*i,_r12_tether.bind(center,float(a[2]),float(a[3])))
		"r12_line": # 施放起迄點連線或目標至人物、半寬、傷害係數、回復比例、回復上限、暈眩
			var start:Vector2=x.get("origin",at) if a[1]=="path" else at
			var end:Vector2=x.get("end",h.spot) if a[1]=="path" else h.spot
			_r12_line(start,end,a)
		"r12_return": # 電球到達終點後才鎖定玩家位置
			game.after(float(x.duration),_r12_line.bind(x.end,null,a))
		"r12_muster": # 集結存活骨兵，保留個別壽命與攻擊時鐘
			if not game.spells:return
			for s in game.spells.army:
				if float(s.life)<=0.0:continue
				var dir:Vector2=Vector2.from_angle(TAU*(int(s.uid)%3)/3.0)
				var dest:Vector2=game.room.keep_inside(at+dir*float(a[1]),.3)
				game.fx.arc(s.p,dest,Color(.5,1.0,.69))
				s.p=dest
				s.face=(at-dest).normalized()
		"r12_extend":
			if not game.spells:return
			for s in game.spells.army:
				if float(s.life)>0:
					s.life=minf(float(a[2]),float(s.life)+float(a[1]))
					game.fx.ability_hit(s.p,"holy",.6)
		"r12_refund":
			if game.spells and game.spells.cooldown.has(int(a[1])):
				var slot:=int(a[1])
				game.spells.cooldown[slot]=maxf(0.0,float(game.spells.cooldown[slot])-float(a[2]))
		"r12_eye": # 生成定點雷眼，每次重找距離最近的敵人
			var center:Vector2=_r12_center(str(a[1]),x,at)
			game.fx.pool(center,float(a[2])*int(a[3]),Color(1,.76,.16),.75)
			for i in int(a[3]):game.after(float(a[2])*(i+1),_r12_eye.bind(center,float(a[4]),float(a[5])))
		"r12_swarm": # 命中致死才擴散
			if x.foe.alive:return
			var targets:=_near(at,float(a[1]))
			targets.sort_custom(func(l,r):return l.spot.distance_squared_to(at)<r.spot.distance_squared_to(at))
			for f in targets.slice(0,int(a[2])):
				game.fx.arc(at,f.spot,Color(.65,.9,.22))
				_act(["poison",0,a[3]],{"foe":f},key)
		"r12_grave": # 骨矛收尾才在屍體旁留下魂火
			if x.foe.alive:return
			_act(["patch","foe",a[1]],x,key)
		"shield":
			var v:float=(h.hp_max*float(a[1]) if float(a[1])<1.0 else float(a[1]))*game.growth.val("shield.power",1.0)
			game.perks.shield=maxf(game.perks.shield,v)
			shield_end=clock+float(a[2])+game.growth.val("shield.time",0)
			game.fx.puff(h.spot,Vector2.ZERO,3,.8)
		"heal":
			var v:float=(h.hp_max*float(a[1]) if float(a[1])<1.0 else float(a[1]))*game.growth.val("heal.power",1.0)
			var over:float=h.hp+v-h.hp_max
			h.hp=minf(h.hp_max,h.hp+v)
			if over>0 and game.growth.val("overheal",0)>0:      # 多出來的變護盾
				game.perks.shield=minf(h.hp_max*game.growth.val("overheal",0),game.perks.shield+over)
				shield_end=clock+6.0
			if v>=h.hp_max*.02:game.fx.mend(h.spot)
		"buff":      # ["buff",{mods},幾秒或 "skill" "swing" "dodge"]
			var until:=str(a[2]) if a[2] is String else ""
			buffs=buffs.filter(func(b):return b.id!=key)
			buffs.append({"id":key,"t":float(a[3]) if until!="" and a.size()>3 else 12.0 if until!="" else float(a[2]),"until":until})
			game.growth.put("fx:"+key,a[1])
		"healn":_act(["heal",minf(float(a[2]),float(a[1])*int(x.get("n",0)))],{},key)
		"regen":regen=[float(a[1]),float(a[2]),0.0]
		"pad":pad=float(a[1])
		"echo":      # 剛剛砍到的那幾隻，晚一點同一道傷口再裂一次
			for f in x.get("hits",[]):
				game.after(float(a[2]),func():
					if is_instance_valid(f) and f.alive:
						game.fx.wave_at(f.spot)
						_hurt(f,float(a[1])))
		"blade":_blade(float(a[1]))
		"drag":
			if x.has("foe") and x.foe!=game.boss:x.foe.push=(h.spot-x.foe.spot).normalized()*10.0
		"quake":      # 前面一排
			game.fx.crack(h.spot+h.act_dir*3.0,1.5,.02)
			for f in _near(h.spot,5.0):
				var g:Vector2=f.spot-h.spot
				if g.length()>2.2 and g.normalized().dot(h.act_dir)>.55:_hurt(f,float(a[1]),2)
		"crit":sharp=maxi(sharp,int(a[1]))
		"cool":
			if h.cool.has(a[1]):h.cool[a[1]]=maxf(0,h.cool[a[1]]-float(a[2]))
		"push":
			for f in _near(h.spot,float(a[1])):
				if f!=game.boss:f.push=(f.spot-h.spot).normalized()*float(a[2])
			game.fx.puff(h.spot,Vector2.ZERO,7,1.1)
		"shove":
			if x.has("foe") and x.foe!=game.boss:x.foe.push=(x.foe.spot-h.spot).normalized()*float(a[1])
		"stun":
			for f in (_near(h.spot,float(a[1])) if float(a[1])>0 else [x.foe] if x.has("foe") else []):f.stun=maxf(f.stun,float(a[2]))
			if float(a[1])>0:game.fx.puff(h.spot,Vector2.ZERO,4,.9)
		"slow":
			for f in (_near(at,float(a[1])) if float(a[1])>0 else [x.foe] if x.has("foe") else []):
				if f!=game.boss:f.chill(float(a[2]),float(a[3]))
		"mark":
			if x.has("foe"):x.foe.set_meta("vuln",[float(a[1]),clock+float(a[2])])
		"burn":
			for f in (_near(at,float(a[1])) if float(a[1])>0 else [x.foe] if x.has("foe") else []):
				if f!=game.boss or true:game.perks.burn[f]=float(a[2])+game.growth.val("burn.time",0)
		"blast":      # 一圈衝擊：半徑、幾成傷害
			game.fx.slam(at if a.size()>3 else h.spot,float(a[1])*.75)
			for f in _near(at if a.size()>3 else h.spot,float(a[1])):
				if not (a.size()>3 and x.has("foe") and f==x.foe):_hurt(f,float(a[2]),2)
		"patch":      # 地上留東西：["patch",在哪 here/foe/front,{r,t,dmg,slow,vuln,stun,heal,once}]
			var p:Vector2=h.spot if a[1]=="here" else at if a[1]=="foe" else game.room.keep_inside(h.spot+h.facing*2.2,.3)
			var d:Dictionary=a[2].duplicate()
			d.p=p
			d.beat=0.0
			if d.has("dmg") and not d.has("tint"):d.t=float(d.t)+game.growth.val("fire.time",0)
			patches.append(d)
			game.fx.pool(p,float(d.t),Color(d.tint[0],d.tint[1],d.tint[2]) if d.has("tint") else Color(1,.36,.10),float(d.r)/1.15)
		"again":      # 同一隻再挨一下
			var f:Node2D=x.get("foe")
			var share:=float(a[1])
			game.after(float(a[2]) if a.size()>2 else .12,func():
				if is_instance_valid(f) and f.alive:
					game.fx.wave_at(f.spot)
					_hurt(f,share))
		"chain":      # 旁邊幾隻各挨一下
			var n:=int(a[2])
			for f in _near(at,3.0):
				if n<=0:break
				if x.has("foe") and f==x.foe:continue
				_hurt(f,float(a[1]))
				game.fx.wave_at(f.spot)
				n-=1
		"bolt":      # 落雷：幾成、打幾隻
			var list:=_near(h.spot,6.0)
			list.sort_custom(func(m,n_):return m.spot.distance_to(at)<n_.spot.distance_to(at))
			for f in list.slice(0,int(a[2])):
				game.fx.bolt(f.spot)
				_hurt(f,float(a[1]),2)
		"pull":
			for f in _near(h.spot,float(a[1])):
				if f!=game.boss and f.spot.distance_to(h.spot)>1.3:f.push=(h.spot-f.spot).normalized()*float(a[2])
		"ward":ward=mini(int(a[2]) if a.size()>2 else 1,ward+int(a[1]))
		"solid":solid=float(a[1])
		"chip":chip=true
		"imbue":imbue=maxf(imbue,float(a[1]))
		"vanish":gone=maxf(gone,float(a[1]))
		"store":
			store=float(a[1])
			stored=0
		"wave":wave_next=float(a[1])
		"recast":recast=true
		"spike":      # 打你的那隻挨一下，照你的最大生命
			if x.has("foe"):
				x.foe.hurt(int(h.hp_max*float(a[1])),h.spot,1)
				E.hit.emit(x.foe.spot,h.spot,x.foe.data.stuff,1,1)
		"magnet":
			for d in game.drops:d.t=9.0
			game.set_meta("pull_all",clock+1.5)
		"gold":for i in int(a[1]):game._scatter(at)
		"crack":game.fx.crack(h.spot,float(a[1]),.02)
		"poison":      # 紫色毒霧侵蝕：半徑（0=單體）、持續秒數
			for f in (_near(at,float(a[1])) if float(a[1])>0 else [x.foe] if x.has("foe") else []):
				poisoned[f]=maxf(float(poisoned.get(f,0.0)),float(a[2]))
				game.fx.ability_hit(f.spot,"poison",0.85)
		"poison_nova":      # 殺敵爆開紫色毒爆波（荊棘毒藤 6 件套）
			game.fx.pool(at,2.2,Color(.74,.22,1.0),float(a[1])/1.2)
			game.fx.ability_hit(at,"poison",1.25)
			game.wardrobe.track_hidden("set6_triggers",1)
			for f in _near(at,float(a[1])):
				poisoned[f]=maxf(float(poisoned.get(f,0.0)),3.5)
				_hurt(f,float(a[2]),2)
		"chain_arc":      # 黃色連鎖閃電跳躍 N 隻目標（九霄雷羽／時輪審判 6 件套）
			var first:Node2D=x.get("foe")
			if not x.get("hits",[]).is_empty():first=x.hits[0]
			# 定時放電沒有起手命中，仍從角色出發。揮空的第三刀不放電。
			if x.has("hits") and not is_instance_valid(first):return
			var last_p:Vector2=first.spot if is_instance_valid(first) else at
			var seen:=[first]
			for hop in int(a[2]):
				var target:Node2D
				var best:=INF
				for foe in _near(last_p,5.6):
					if foe in seen:continue
					var dist:=last_p.distance_squared_to(foe.spot)
					if dist<best:
						target=foe
						best=dist
				if target==null:break
				seen.append(target)
				game.fx.arc(last_p,target.spot,game.fx.AB_COL.electric,hop*.085)
				last_p=target.spot
				_hurt(target,float(a[1]),2)
				game.wardrobe.track_hidden("chain_hits",1)
			game.wardrobe.track_hidden("set6_triggers",1)
		"holy_pillar":      # 白金審判光柱（日冕聖誓 6 件套）
			game.fx.reveal_pillar(h.spot,Color(1.0,.95,.76),1.6,1.0)
			game.fx.ability_hit(h.spot,"holy",1.3)
			game.wardrobe.track_hidden("set6_triggers",1)
			for f in _near(h.spot,float(a[1])):
				game.fx.ability_hit(f.spot,"holy",1.0)
				_hurt(f,float(a[2]),2)
		"bone_spears":      # 八方爆出骨火矛（赤曜餘燼 6 件套）
			var cnt:=int(a[1])
			game.wardrobe.track_hidden("set6_triggers",1)
			for i in cnt:
				var d:=Vector2.from_angle(TAU*i/float(cnt))
				game.fx.bone_spear(h.spot,d)
				for f in _near(h.spot,6.0):
					var g:Vector2=f.spot-h.spot
					if g.dot(d)>0 and absf(g.cross(d))<.75+f.radius:
						game.after(g.length()/12.0,_hurt.bind(f,float(a[2]),2))
		"revive_cinder":      # 倒下鳳凰浴火重生（赤曜餘燼 6 件套每場一次）
			h.hp=maxf(h.hp,h.hp_max*float(a[1]))
			game.perks.shield=maxf(game.perks.shield,h.hp_max*.22)
			shield_end=clock+6.0
			solid=2.0
			game.fx.reveal_pillar(h.spot,Color(1.0,.42,.12),1.9,1.3)
			game.fx.ability_hit(h.spot,"fire",1.4)
			game.wardrobe.track_hidden("set6_triggers",1)

# ---- 主流程在這些時候叫 ----
func swung(move:String) -> void:
	if move=="dodge":
		dodges.append(clock)
		while dodges.size() and clock-dodges[0]>2.5:dodges.pop_front()
		fire("dodge")
		if game.foes.any(func(f):return f.alive and f.state in ["tell","strike"] and f.spot.distance_to(game.hero.spot)<4.0):fire("near")
		last_dodge=clock
		game.after(.45,func():
			fire("dodgeland")
			_drop("dodge"))
	elif move=="skill":
		fire("skill")
		if stored>0:
			game.growth.put("fx:stored",{"skill.power":["+",stored*2.0]})
			stored=0
		if game.points.level>=90:game.after(.72,game._finale)
		game.after(.8,func():
			_drop("skill")
			game.growth.drop("fx:stored")
			if recast:
				recast=false
				var m:Dictionary=game.hero.cooked("skill")
				game.fx.slam(game.hero.spot,float(m.range)*.8)
				game._strike(game.hero.spot,game.hero.facing,m,"skill"))
	else:game.after(.45,func():_drop("swing"))

func _drop(until:String) -> void:
	for b in buffs.duplicate():
		if b.until==until:
			game.growth.drop("fx:"+b.id)
			buffs.erase(b)

func hit(move:String,f:Node2D,crit:bool,_amount:int) -> void:
	var x:={"foe":f,"move":move}
	combo=combo+1 if combo_t>0 else 1
	combo_t=2.0
	x.n=combo
	fire("skillhit" if move=="skill" else "hit",x)
	if move!="skill":
		fire("hit"+move.right(1),x)
		if imbue>0:_act(["burn",0,2.0],x,"")
	if crit:fire("crit",x)
	if combo>=15:
		fire("combo",x)
		combo=0
	if not f.alive:
		fire("kill",x)
		if _ok({"lead":1},x):fire("killlead",x)
		if crit:fire("critkill",x)

func landed(move:String,n:int,kills:int,hits:=[]) -> void:
	fire("landskill" if move=="skill" else "land"+move.right(1),{"n":n,"kills":kills,"hits":hits})
	if wave_next>0 and move!="skill":
		var share:=wave_next
		wave_next=0
		_blade(share)

## 月刃：往前飛，路上的都挨一下
func _blade(share:float) -> void:
	game.fx.wave(game.hero.spot,game.hero.act_dir)
	for f in _near(game.hero.spot,8.5):
		var g:Vector2=f.spot-game.hero.spot
		if g.dot(game.hero.act_dir)>0 and absf(g.cross(game.hero.act_dir))<.8+f.radius:game.after(g.length()/11.0,_hurt.bind(f,share))

## 這一刀要不要必暴
func take_crit() -> bool:
	if sharp<=0:return false
	sharp-=1
	return true

func vuln(f:Node2D) -> float:
	var k:=1.0
	if f.has_meta("vuln"):
		var m:Array=f.get_meta("vuln")
		if m[1]>clock:k*=m[0]
	for p in patches:
		if p.has("vuln") and f.spot.distance_to(p.p)<float(p.r)+f.radius:k*=float(p.vuln)
	if f.slow_t>0:k*=game.growth.val("vs.slow",1.0)
	if poisoned.has(f):k*=game.growth.val("vs.poison",1.0)
	if f.hp<f.hp_max*.3:k*=game.growth.val("vs.weak",1.0)
	return k

## 致命傷攔截（例如赤曜餘燼 6 件套瀕死爆骨火矛重生）
func try_fatal() -> bool:
	var before:float=float(game.hero.hp)
	fire("fatal")
	return float(game.hero.hp)>before and float(game.hero.hp)>0.0

## 挨打之前。回傳真的要扣多少
func soak(amount:float) -> float:
	if solid>0:return minf(amount,maxf(0,game.hero.hp-1))
	if pad>0 and game.boss and game.boss.alive:
		amount=maxf(1.0,amount-pad)
		pad=0
	if ward>0:
		ward-=1
		E.blocked.emit(game.hero.spot)
		game.fx.puff(game.hero.spot,Vector2.ZERO,3,.8)
		return 0.0
	if chip:
		chip=false
		return minf(1.0,amount)
	if store>0:stored+=amount
	return amount

func was_hurt(f:Node2D,far:bool) -> void:
	calm=0
	fire("hurt",{"foe":f,"far":far} if f else {"far":far})

## 進新的一間：一間一次的重新算
func enter_room() -> void:
	patches.clear()
	for q in rules:
		if str(q.r.get("once",""))=="room":q.h.used=false
	fire("room")

func tick(dt:float) -> void:
	clock+=dt
	var h:Node2D=game.hero
	for q in rules:q.h.wait=maxf(0,q.h.wait-dt)
	for k in ["solid","imbue","gone","store","combo_t"]:set(k,maxf(0,float(get(k))-dt))
	if shield_end>0 and clock>shield_end:
		shield_end=0
		game.perks.shield=0
	for b in buffs.duplicate():
		b.t-=dt
		if b.t<=0:
			game.growth.drop("fx:"+b.id)
			buffs.erase(b)
	still=0.0 if h.moving or h.act in ["dodge"] else still+dt
	ran=ran+dt if h.moving else 0.0
	calm+=dt
	if regen[1]>0:
		regen[1]-=dt
		regen[2]+=dt
		if regen[2]>=1.0:
			regen[2]=0.0
			_act(["heal",regen[0]],{},"")
	for q in rules:
		var r:Dictionary=q.r
		match r.on:
			"still","run","calm":      # 停、跑、沒受傷滿幾秒；repeat 是之後每幾秒再來一次
				var v:float={"still":still,"run":ran,"calm":calm}[r.on]
				if v<float(r.s):q.h.erase("next")
				elif v>=float(q.h.get("next",r.s)):
					q.h.next=v+float(r.get("repeat",9999))
					fire_one(q)
			"time":
				q.h.t=float(q.h.get("t",0))+dt
				if q.h.t>=float(r.s) and _ok(r.get("if",{}),{}) and (game.mode!="village"):
					q.h.t=0.0
					fire_one(q)
			"while":      # 條件成立才有的數值；scale 是照生命或時間慢慢加
				var on:=_ok(r.get("if",{}),{})
				var k:=1.0
				if r.has("scale"):k=clampf(1.0-h.hp/h.hp_max,0,1) if r.scale=="lowhp" else clampf(game.time_used/game.time_full,0,1)
				var was:float=q.h.get("k",0.0)
				var now:=k if on else 0.0
				if absf(now-was)>.04 or (now==0.0)!=(was==0.0):
					q.h.k=now
					var m:={}
					for key in r.mods:m[key]=["x",1.0+(float(r.mods[key][1])-1.0)*now] if r.mods[key][0]=="x" else [r.mods[key][0],float(r.mods[key][1])*now]
					game.growth.put("while:"+q.key,m if now>0 else {})
					if now>0:log[q.key]=log.get(q.key,0)+1
	_ground(dt)
	_poison_tick(dt)

func _poison_tick(dt:float) -> void:
	if poisoned.is_empty():return
	_poison_t+=dt
	if _poison_t<.45:return
	_poison_t=0.0
	for f in poisoned.keys():
		if not is_instance_valid(f) or not f.alive:
			poisoned.erase(f)
			continue
		poisoned[f]=float(poisoned[f])-.45
		game.fx.ability_hit(f.spot,"poison",0.55)
		var was_alive:bool=f.alive
		_soft(f,0.18)
		if was_alive and not f.alive:game.wardrobe.track_hidden("kills_poison",1)
		if float(poisoned[f])<=0.0:poisoned.erase(f)

func fire_one(q:Dictionary) -> void:
	if q.h.wait>0 or q.r.has("once") and q.h.used or q.r.has("max") and q.h.get("all",0)>=int(q.r.max) or not _ok(q.r.get("if",{}),{}):return
	q.h.used=true
	q.h.all=q.h.get("all",0)+1
	q.h.wait=float(q.r.get("cd",0))
	log[q.key]=log.get(q.key,0)+1
	for a in q.r.do:_act(a,{},q.key)

func _ground(dt:float) -> void:
	for i in range(patches.size()-1,-1,-1):
		var p:Dictionary=patches[i]
		p.t-=dt
		p.beat-=dt
		if p.beat<=0:
			p.beat=.3
			if p.has("dmg"):game.fx.lick(p.p+Vector2.from_angle(game.dice.randf()*TAU)*sqrt(game.dice.randf())*float(p.r)*.8,1.4)
			for f in _near(p.p,float(p.r)):
				if p.has("dmg"):_soft(f,float(p.dmg)*.3)
				if p.has("slow") and f!=game.boss:f.chill(float(p.slow),.6)
				if p.has("stun"):f.stun=maxf(f.stun,float(p.stun))
			if p.has("heal") and game.hero.spot.distance_to(p.p)<float(p.r):
				_act(["heal",p.heal],{},"")
				if p.get("once",false):p.t=0
		if p.t<=0:patches.remove_at(i)

## 地上的火：慢慢扣，不打斷動作
func _soft(f:Node2D,share:float) -> void:
	f.hp-=power()*share
	if f.hp<=0:
		f.hp=1
		f.hurt(5,game.hero.spot,2)
