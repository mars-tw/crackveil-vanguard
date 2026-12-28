extends RefCounted
## 只讀新角色建立時寫入的進度。村外練習不執行正式關卡的設計、獎勵及首領流程。
const SWORD:="base37"
const TOTAL:=5
const PACK:=[Vector2(0,.18),Vector2(-1.85,2.2),Vector2(1.65,2.4),Vector2(-.8,3.35),Vector2(.66,3.6)]
var view:=preload("res://scripts/ui/r22_guide.gd").new()
var running:=false
var dirty:=false
var previous:=0
var walk:=0.0

func pending(g:Node2D) -> bool:
	if not g.first.active(g) or g.home_lamp>0 or g.keep.has("return21"):return false
	var q:Variant=g.keep.get("r22_intro")
	return q is Dictionary and q.get("stage","") in ["elder","hunt","reward","equip","ready"]

func _save(g:Node2D) -> bool:
	dirty=not g._save()
	if dirty:g.ui.tip("gem_on","進度還沒存好，請稍後再試。",g.mode=="village")
	return not dirty

func home(g:Node2D) -> void:
	if not running:return
	running=false
	view.clear(g.ui)
	g.growth.drop("lesson:")
	g.kills=0
	g.time_used=0.0
	g.fall_wait=0.0
	g.rise_pending=false
	g.ui.stick=Vector2.ZERO
	g.ui.stick_id=-99
	_save(g)

func goal(g:Node2D) -> Array:
	var q:Dictionary=g.keep.r22_intro
	match q.stage:
		"reward":return ["找長老領取舊堡衛劍",TOTAL,TOTAL]
		"equip":return ["請鐵匠幫你換上新劍",0,1]
		"ready":return ["新劍已裝備，前往蒼月空庭",1,1]
	return ["到村外打倒 5 隻石犬",clampi(int(q.kills),0,TOTAL),TOTAL]

func show_home(g:Node2D) -> void:
	view.village(g,g.keep.r22_intro,SWORD)

func press(g:Node2D,id:String) -> bool:
	if not id.begins_with("r22_"):
		return id in ["go","go_next","again","go_daily"] and pending(g)
	if not pending(g) or g.next.is_valid() or g.ad_on:return true
	var q:Dictionary=g.keep.r22_intro
	if id=="r22_return":
		if running and g.mode=="room" and g.ui.page=="" and q.stage=="reward":
			g.go(g.village.bind(false))
		return true
	if running or g.mode!="village" or g.ui.page!="home":return true
	if g.save_locked or g.cloud.busy:
		g.ui.tip("gem_on","進度處理中，請稍後再試。",true)
		return true
	if dirty and not _save(g):return true
	match id:
		"r22_accept":
			if q.stage!="elder":return true
			q.stage="hunt"
		"r22_hunt":
			if q.stage!="hunt":return true
			if int(q.kills)<TOTAL:
				running=true
				g.go(g._enter.bind(0))
				return true
			q.stage="reward"
		"r22_claim":
			if q.stage!="reward" or int(q.kills)!=TOTAL:return true
			if SWORD not in g.wardrobe.owned and g.wardrobe.gain(SWORD)!=SWORD:
				g.ui.tip("ic_gear","背包還沒準備好，請再試一次。",true)
				return true
			# 略過首分鐘自動升級，這次交任務就領到第 2 級。重進本頁不能再領。
			if g.points.level==1:g.points.trip(maxf(0.0,.366001-float(g.points.part)))
			g.keep.r20_first.level=true
			g.wardrobe.now_level=g.OLD.ilv(g.points.level)
			g.hero.hp=g.hero.hp_max
			g._refresh_skills()
			q.stage="equip"
			g.fx.reveal_pillar(g.hero.spot,Color(.98,.79,.34),1.35,.8)
			E.ui.emit("card_pick")
		"r22_equip":
			if q.stage!="equip" or SWORD not in g.wardrobe.owned or not g.wardrobe.can_wear(SWORD):return true
			g.wardrobe.wear(SWORD,g.hero.look)
			if g.wardrobe.worn.get("mainhand","")!=SWORD:return true
			E.worn.emit(SWORD)
			q.stage="ready"
		"r22_begin":
			if q.stage!="ready":return true
			q.stage="done"
			if not _save(g):
				q.stage="ready"
				return true
			g.start(false)
			return true
		_:return true
	g.ui.open("home")
	_save(g)
	return true

## 從 _enter(0) 進來。這裡不經過 start、camp.begin 或每日挑戰，也不會吃掉下場加成。
func enter(g:Node2D) -> void:
	var q:Dictionary=g.keep.r22_intro
	previous=clampi(int(q.kills),0,TOTAL)
	walk=0
	g._plan(1)
	g.daily_mode=false
	g.eclipse_ready=false
	g.boost_active=false
	g.step_i=0
	g.wave_n=0
	g.bell_hp=0
	g.waves=[]
	g.seals=0
	g.kills=0
	g.run_gold=0
	g.run_sand=0
	g.fallen=0
	g.paid_win=false
	g.fall_wait=0.0
	g.rise_pending=false
	g.ad_revived=false
	g.ad_doubled=false
	g.time_used=0.0
	g.time_full=240.0
	g.said.clear()
	g.fresh_tip.clear()
	g.outing.trip={}
	g.fervor.reset()
	g.perks.fresh()
	for prefix in ["card:","daily:","rift:","first:"]:g.growth.drop(prefix)
	if g.spells:g.spells.clear()
	g.hero.fresh()
	g._load("steps")
	g.mode="room"
	g.effects.enter_room()
	# 舊房間的入口在 (0,-4.9)。走進石犬視野才醒來，攻擊間隔加長，範本資料不變。
	for i in range(previous,TOTAL):
		g._spawn(["hound",g.room.keep_inside(PACK[i],.45),"home",0.0])
		var f:Node2D=g.foes.back()
		f.data=f.data.duplicate()
		f.data.speed=1.65
		f.data.power=1.0
		f.data.rest=4.0
		f.data.tell=1.0
		f.hp_max=22.0
		f.hp=f.hp_max
	E.place.emit("steps","explore")
	g._camera(0.0)

func hint(g:Node2D) -> String:
	if not running or g.ui.page!="" or g.mode!="room" or g.hero.dead() or g.done_room:return ""
	var lesson:=int(g.keep.r20_first.get("lesson",0))
	if lesson==0:return "推左邊搖桿往前走"
	if lesson==1:return "靠近石犬就會自動打"
	if lesson==2 and not g.skills.learned.has("leap"):return "按躍擊，掃掉一群怪"
	return "跟著箭頭，打倒石犬"

func tick(g:Node2D,dt:float) -> void:
	if not running or g.mode!="room" or g.hero.dead() or g.next.is_valid():return
	var q:Dictionary=g.keep.r22_intro
	var state:Dictionary=g.keep.r20_first
	if dt>0 and g.ui.page=="" and g.fade>.95 and not g.done_room:
		g.time_used+=dt
		var elapsed:=float(state.get("seconds",0))
		if elapsed<60.0:state.seconds=minf(60.0,elapsed+dt)
		if int(state.get("lesson",0))==0 and g.ui.stick.length()>.12:
			walk+=dt
			if walk>=.15:state.lesson=1
		if int(state.get("lesson",0))==2 and g.skills.learned.has("leap"):state.lesson=3
		# 防止第一個練習就被圍死。只影響自己的五隻石犬，不把保護帶進第一關。
		g.hero.hp=maxf(g.hero.hp,g.hero.hp_max*.35)
	var n:=mini(TOTAL,previous+int(g.kills))
	if n<=int(q.kills):return
	q.kills=n
	if n==TOTAL:
		q.stage="reward"
		g.done_room=true
		E.ui.emit("card_pick")
	_save(g)

func fail(g:Node2D) -> void:
	if g.next.is_valid():return
	g.ui.clear_page()
	g.fall_wait=0.0
	g.go(g.village.bind(false))

func draw(g:Node2D) -> void:
	if running and g.mode=="room":view.hud(g,int(g.keep.r22_intro.kills),TOTAL)
