extends RefCounted
const GOLD:=Color("ffdb91")
const JADE:=Color("a1efce")
const MIST:=Color("e8dfd4")
const NAMES:=["獵犬夜行","碎甲","餘火","疾風","寒潮","輕裝"]
const RULES:=["怪群逼近得更快，翻滾回得更快","雙方近身攻擊都更痛","怪物更耐打，技能回得更快","移動更快，遠程攻擊更痛","翻滾等得久，無敵時間更長","生命少一成，跑得更快"]
const MODS:=[{"dodge.cool":["x",.72]},{"take.near":["x",1.32],"atk.power":["x",1.24]},{"cool.rate":["x",1.24]},{"run":["x",1.16],"take.far":["x",1.36]},{"dodge.cool":["x",1.42],"dodge.safe":["+",.18]},{"hp":["x",.90],"run":["x",1.22]}]
var run:Dictionary={}
var offer:Dictionary={}
var notice:=""

static func week(day:int) -> int:
	return floori(float(day+3)/7.)
static func span(when:int) -> int:
	return floori(float(when)/4.)
static func _state(g:Node2D) -> Dictionary:
	if not g.keep.get("u1_voyage") is Dictionary:g.keep.u1_voyage={}
	var s:Dictionary=g.keep.u1_voyage
	s.merge({"last":-1,"last_rule":-1,"weekly":-1,"cycle":-1,"count":0,"maps":[],"claimed":{},"scores":[],"total":0,"last_result":""})
	var cycle:=span(week(g._today_id()))
	if cycle>int(s.cycle):
		s.cycle=cycle
		s.count=0
		s.maps=[]
		s.claimed={}
	return s

static func _pick(g:Node2D,fixed:bool) -> Dictionary:
	var s:=_state(g)
	var n:=week(g._today_id())
	var draw:=RandomNumberGenerator.new()
	draw.randomize()
	var seed_value:int=110351+n*5209 if fixed else draw.randi()
	var dice:=RandomNumberGenerator.new()
	dice.seed=seed_value
	var level:=1+(n%5) if fixed else dice.randi_range(1,clampi(maxi(int(g.home_lamp)+1,g.tale14.cleared+1),2,10))
	if not fixed and int(s.last)==level:level=1 if level!=1 else 2
	var curse:=dice.randi_range(0,NAMES.size()-1)
	if not fixed and curse==int(s.last_rule):curse=(curse+1)%NAMES.size()
	return {"stage":level,"rule":curse,"seed":seed_value,"weekly":fixed,"week":n,"sec":0.,"downs":0,"paid":false}

func begin(g:Node2D) -> void:
	if run.is_empty():return
	var s:=_state(g)
	if not run.weekly:
		s.last=int(run.stage)
		s.last_rule=int(run.rule)
	offer.clear()
	apply(g)

func apply(g:Node2D) -> void:
	g.growth.drop("voyage:")
	if run.is_empty():return
	g.growth.put("voyage:wind",MODS[int(run.rule)])

func resume(g:Node2D,s:Dictionary) -> void:
	run={}
	var rec:Variant=s.get("voyage")
	if rec is Dictionary and not g.iron.active and int(rec.get("stage",-1))==g.run_n and int(rec.get("rule",-1)) in range(NAMES.size()) and rec.has_all(["week","sec","seed","downs","weekly","paid"]) and not rec.paid:
		run=rec.duplicate(true)
	apply(g)

func leave(g:Node2D) -> void:
	run={}
	g.growth.drop("voyage:")

func configure(f:Node2D) -> void:
	if run.is_empty():return
	match int(run.rule):
		0:f.shrine_speed=1.28
		2:f.scale_hp*=1.32

func tick(g:Node2D,dt:float) -> void:
	if run.is_empty() or run.paid or g.mode not in ["room","boss"] or g.won or g.hero.dead() or g.ui.page!="":return
	run.sec+=dt

func checkpoint_death() -> void:
	if run.is_empty() or run.paid:return
	run.downs+=1
	run.sec+=30.

static func clock(s:float) -> String:
	var tenths:=roundi(s*10.)
	return "%02d:%02d.%d"%[tenths/600,(tenths/10)%60,tenths%10]

func caption() -> String:
	if run.is_empty():return ""
	return "%s　%s"%[NAMES[int(run.rule)],clock(run.sec)]

func finish(g:Node2D) -> String:
	if run.is_empty() or run.paid or g.run_n!=int(run.stage):return ""
	run.paid=true
	var s:=_state(g)
	var n:=week(g._today_id())
	var row:Dictionary=run.duplicate(true)
	row.erase("gates")
	row.job=str(g.hero.job.name)
	row.date=Time.get_date_string_from_system()
	row.tier=g.rift_tier
	s.total+=1
	row.id=s.total
	s.scores.push_front(row)
	s.scores.sort_custom(func(a,b):return float(a.sec)<float(b.sec))
	var times:=[]
	var weekly:=0
	for q in s.scores:
		if q.weekly:
			if int(q.week)!=n or weekly>=5:continue
			weekly+=1
		elif times.size()-weekly>=10:continue
		times.append(q)
	s.scores=times
	var sand:=0
	if span(int(run.week))==int(s.cycle):
		s.count+=1
		if not int(row.stage) in s.maps:s.maps.append(int(row.stage))
		if s.count>=3 and not s.claimed.has("wins"):
			s.claimed.wins=true
			sand+=12
		if s.maps.size()>=3 and not s.claimed.has("maps"):
			s.claimed.maps=true
			sand+=18
	if row.weekly and int(row.week)==n and int(s.weekly)<n:
		s.weekly=n
		sand+=15
	g.wardrobe.purse.sand+=sand
	var result:="週挑戰" if run.weekly else "遠征"
	result+=" %s"%clock(row.sec)
	if sand>0:result+="　鍛砂 +%d"%sand
	s.last_result=result
	return result

func press(g:Node2D,id:String) -> bool:
	if not id.begins_with("voyage_"):return false
	if g.iron.active or g.mode!="village" or g.next.is_valid():return true
	if (g.save_locked or g.cloud.busy) and id!="voyage_back":
		g.ui.tip("gem_on","存檔還沒準備好，請稍後再試。",true)
		return true
	if id=="voyage_open":
		if g.ui.page in ["stage","home"]:open(g)
		return true
	if g.ui.page!="voyage":return true
	match id:
		"voyage_back":
			offer={}
			if g.keep.has("return21"):g.ui.open("home")
			else:g._open_stage()
		"voyage_legacy":
			if g.keep.has("return21"):
				g.ui.tip("gem_on","這趟還沒結束，請先續戰。",true)
				return true
			offer={}
			g._open_stage()
			g._open_expeditions()
		"voyage_chart":open(g,1)
		"voyage_week":open(g,2)
		"voyage_go","voyage_trial":
			if g.keep.has("return21"):
				notice="先回到原來的戰場，或在角色選單選「另開新局」。"
				open(g,0)
				return true
			if offer.is_empty() or int(offer.week)!=week(g._today_id()):
				offer={}
				open(g)
				return true
			run=_pick(g,true) if id=="voyage_trial" else offer.duplicate()
			g.start()
		"voyage_rules":open(g)
	return true

func open(g:Node2D,tab:=0) -> void:
	if g.iron.active or not g.feature_open(5):return
	var s:=_state(g)
	var n:=week(g._today_id())
	if offer.is_empty() or int(offer.week)!=n:offer=_pick(g,false)
	var w:=_pick(g,true)
	var u:CanvasLayer=g.ui
	u.open("voyage")
	var o:Vector2=u.view*.5
	var f:RefCounted=u.front
	f._plate(u,o,Vector2(1100,660),40)
	u.put(u.pic("ribbon",u.sheet,Vector2(652,84)),o+Vector2(0,-268))
	f._line(u,u.sheet,["裂隙遠征","遠征紀錄","本週紀錄"][tab],o+Vector2(0,-270),36,560,GOLD,true)
	f._key(u,"voyage_back","返回",o+Vector2(434,-260),Vector2(148,76),26)
	if tab!=0:
		var rows:Array=s.scores.filter(func(a):return (a.weekly and int(a.week)==n) if tab==2 else not a.weekly)
		f._line(u,u.sheet,"本機最快五趟　倒下一次加 30 秒，暫停和回村不計時",o+Vector2(0,-172),25,951,MIST)
		if rows.is_empty():f._line(u,u.sheet,"過關就會在這裡留下成績。",o,30,900,JADE)
		for i in mini(5,rows.size()):
			var a:Dictionary=rows[i]
			var y:float=-97+i*57.
			var cols:=[str(i+1),clock(a.sec),"第 %d 關"%a.stage,NAMES[int(a.rule)],str(a.job),"裂度 %d"%a.tier,"倒下 %d 次"%a.downs]
			for j in cols.size():f._line(u,u.sheet,cols[j],o+Vector2([-446,-338,-190,-35,116,257,405][j],y),23,140,GOLD if i==0 else MIST)
		f._key(u,"voyage_rules","回到遠征",o+Vector2(-155,231),Vector2(260,88),27,true)
		f._key(u,"voyage_week" if tab==1 else "voyage_chart","看本週" if tab==1 else "看遠征",o+Vector2(155,231),Vector2(260,88),27)
		return
	for i in 2:
		var a:Dictionary=[offer,w][i]
		var x:float=-258 if i==0 else 258
		var stage:String=g.stage_catalog()[int(a.stage)-1].name
		var badge:="隨機路線" if i==0 else "本週已領" if int(s.weekly)==n else "本週首勝送 15 鍛砂"
		u.put(u.pic("res://r13/art/"+("s03" if i==0 else "s04")+".webp",u.sheet,Vector2.ONE*74),o+Vector2(x-177,-161))
		f._line(u,u.sheet,badge,o+Vector2(x+28,-188),22,350,JADE)
		f._line(u,u.sheet,"第 %d 關　%s"%[a.stage,stage],o+Vector2(x+28,-144),29,365,GOLD,true)
		f._line(u,u.sheet,NAMES[int(a.rule)]+"　"+RULES[int(a.rule)],o+Vector2(x,-84),22,492,MIST)
		f._key(u,["voyage_go","voyage_trial"][i],["出發","挑戰本週"][i],o+Vector2(x-83,-13),Vector2(282,82),29,true)
		f._key(u,["voyage_chart","voyage_week"][i],"紀錄",o+Vector2(x+145,-13),Vector2(145,82),25)
	var left:int=28-posmod(g._today_id()+3,28)
	f._line(u,u.sheet,"本季還有 %d 天　達標直接領鍛砂"%left,o+Vector2(0,79),26,920,GOLD,true)
	f._line(u,u.sheet,"過關 %d／3 次可得 12　　不同地圖 %d／3 張可得 18"%[mini(s.count,3),mini(s.maps.size(),3)],o+Vector2(0,128),25,950,MIST)
	f._line(u,u.sheet,notice if notice!="" else "打倒首領就記錄時間。倒下一次加 30 秒。",o+Vector2(0,180),23,956,JADE)
	f._key(u,"voyage_legacy","其他遠征與協力",o+Vector2(0,254),Vector2(378,82),27)
	notice=""
