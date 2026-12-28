extends RefCounted
## 僅空白建檔者有 r20_first。時鐘和領取標記與角色、背包、戰寵一併寫入同一份存檔。
const FOX:="fire_fox"
const BLADE:="base37"
const GLOVES:="base49"
const HINTS:=["推左邊搖桿往前走","靠近怪物就會自動打","按躍擊，掃掉一群怪"]
var _trial:=false

func elapsed(g:Node2D,dt:float) -> void:
	if not active(g) or g.save_locked or g.hero.dead() or g.ad_on:return
	var s:=_state(g)
	if not s.has("pet"):
		s.play=float(s.get("play",s.get("seconds",0)))+dt
		if s.play>=450.0 and g.mode in ["village","room","boss"] and not g.intro.pending(g):
			_adopt(g,s)
			if s.has("pet"):
				if g.mode=="village":g.ui.tip("gem_on","焰尾靈狐已加入，會幫你撿東西。",true)
				_save(g)

var _walk:=0.0
var _last_kills:=0
var _beam:Node2D
var _beam_t:=0.0
var _delay:=0.0

func active(g:Node2D) -> bool:
	return g.keep.get("r20_first") is Dictionary and not g.keep.has("from_old") and bool(g.keep.get("guided_start",false))

func _state(g:Node2D) -> Dictionary:
	return g.keep.r20_first

func trial(g:Node2D) -> bool:
	return _trial and active(g) and not g.daily_mode and g.home_lamp==0

func quiet(g:Node2D) -> bool:
	if not active(g) or g.daily_mode or g.home_lamp>0 or g.mode not in ["room","boss"]:return false
	var s:=_state(g)
	return float(s.get("seconds",0))<60.0 or int(s.get("lesson",0))<HINTS.size()

func hint(g:Node2D) -> String:
	if not quiet(g):return ""
	var i:=clampi(int(_state(g).get("lesson",0)),0,HINTS.size())
	if i>=HINTS.size():return ""
	if i==2:
		# 若已換職或調整排列，提示一定要指向目前帶著的招。
		var ids:Array=g.hero.job.skills
		for id in ["leap","bolt","bone_spear","charge","chain"]:
			if id in ids:return "按%s，掃掉一群怪"%g.skills.index[id].name
	return HINTS[i]

func hit(g:Node2D) -> void:
	if not quiet(g):return
	var s:=_state(g)
	if int(s.get("lesson",0))==1:s.lesson=3 if g.skills.learned.has("leap") else 2

func cast(g:Node2D) -> void:
	if not quiet(g) or g.demo14:return
	var s:=_state(g)
	if int(s.get("lesson",0))==2 and g.hero.job.skills[g._last_cast_slot-1] in ["leap","bolt","bone_spear","charge","chain"]:s.lesson=3

func _clear_beam() -> void:
	if is_instance_valid(_beam) and not _beam.is_queued_for_deletion():_beam.queue_free()
	_beam=null
	_beam_t=0.0

func begin(g:Node2D) -> void:
	_clear_beam()
	_walk=0.0
	_last_kills=0
	_delay=0.0
	g.growth.drop("first:")
	if not active(g):return
	# 只在新檔第一次通關之前生效。回村和每日挑戰不帶出保護。
	if g.home_lamp==0 and not g.daily_mode:
		g.growth.put("first:guard",{"take":["x",.46]})
	var was:=_trial
	_trial=bool(_state(g).get("preview",false)) and g.home_lamp==0 and not g.daily_mode
	if _trial!=was:g._refresh_skills()

func home(g:Node2D) -> void:
	g.growth.drop("first:")
	_clear_beam()
	if _trial:
		_trial=false
		g._refresh_skills()

func pet_progress(g:Node2D) -> float:
	if not g.mates.own.is_empty():return 1.0
	if not active(g):return 0.0
	var s:=_state(g)
	return clampf(float(s.get("seconds",0))/450.0,0,1)

func _celebrate(g:Node2D,text:String,tone:Color) -> void:
	g.fx.reveal_pillar(g.hero.spot,tone,1.4,.82)
	g.fx.burst(g.hero.spot,Vector2.ZERO,"bronze",8,1.1,.85)
	g.fervor.message(text,2.5)
	E.ui.emit("card_pick")
	_delay=3.0

func _save(g:Node2D) -> void:
	if not g._save():g.ui.tip("gem_on","進度還沒存好，請確認儲存空間。")

func _level(g:Node2D,s:Dictionary) -> void:
	s.level=true
	if g.points.level>1:return
	# 精準補到第 2 級，不讓重試或中途升級再拿一次經驗。
	g.points.trip(maxf(0.0,.366001-float(g.points.part)))
	g.wardrobe.now_level=g.OLD.ilv(g.points.level)
	g.hero.hp=minf(g.hero.hp_max,g.hero.hp+g.hero.hp_max*.18)
	_celebrate(g,"升到 2 級　攻擊和生命提升",Color(.34,.84,1))

func _gift(g:Node2D,s:Dictionary) -> void:
	var id:=BLADE if g.active_class=="vanguard" and BLADE not in g.wardrobe.owned else GLOVES
	if not g.wardrobe.can_wear(id):return
	# 背包先入帳，讓畫面上的光柱只負責演出。切房、死亡或關閉遊戲不會掉裝或再發。
	s.gear=id
	s.offer=18.0
	if id not in g.wardrobe.owned:g.wardrobe.gain(id)
	var at:Vector2=g.room.keep_inside(g.hero.spot+g.hero.facing*1.15,.3)
	var tier:int=g.wardrobe.tier_of(id)
	_clear_beam()
	_beam=g.fx.beam(at,false,g.wardrobe.icon(id),tier,g.wardrobe.ability_of(id))
	_beam_t=2.0
	E.loot_dropped.emit(at,false,tier)
	_celebrate(g,"撿到%s　可以穿上了"%g.wardrobe.items[id].name,Color(.9,.68,.28))

func gear(g:Node2D) -> String:
	if not active(g) or g.daily_mode or g.ui.page!="" or g.hero.dead() or not g.in_combat():return ""
	var s:=_state(g)
	var id:=str(s.get("gear",""))
	if float(s.get("offer",0))<=0 or id not in [BLADE,GLOVES]:return ""
	if id not in g.wardrobe.owned or id in g.wardrobe.worn.values() or not g.wardrobe.can_wear(id):return ""
	return id

func wear(g:Node2D) -> void:
	var id:=gear(g)
	if id=="" or g.save_locked or g.cloud.busy:return
	var s:=_state(g)
	g.wardrobe.wear(id,g.hero.look)
	if id not in g.wardrobe.worn.values():return
	s.offer=0.0
	_clear_beam()
	E.worn.emit(id)
	_celebrate(g,"穿上%s　普攻更強"%g.wardrobe.items[id].name,Color(1,.7,.24))
	_save(g)

func _adopt(g:Node2D,s:Dictionary) -> void:
	if not g.mates.own.is_empty():
		s.pet=true
		return
	if not g.mates.ready(FOX) or not g.mates.book.pets.has(FOX):return
	s.pet=true
	g.mates.own.append(FOX)
	g.mates.out=FOX
	g._call_pet()
	if is_instance_valid(g.pet):g.pet.cheer=true
	_celebrate(g,"焰尾靈狐加入　會幫你撿東西",Color(1,.42,.18))

func win(g:Node2D) -> void:
	if not active(g) or g.daily_mode or g.save_locked:return
	var s:=_state(g)
	# 極快的首勝和第二次通關也能拿到同一份獎勵。由結算連同進度存檔。
	_trial=false
	s.lesson=3
	if not s.has("gear"):_gift(g,s)
	if float(s.get("seconds",0))>=450 and not s.has("pet"):_adopt(g,s)

func tick(g:Node2D,dt:float) -> void:
	if dt<=0 or not active(g) or g.daily_mode or g.hero.dead() or g.save_locked:return
	if g.mode not in ["room","boss"] or g.ui.page!="" or g.won:return
	if _beam_t>0:
		_beam_t-=dt
		if _beam_t<=0:_clear_beam()
	if not g.in_combat() or g.fade<.98 or g.fade_to<1.0:return
	var s:=_state(g)
	if float(s.get("offer",0))>0:s.offer=maxf(0.0,float(s.offer)-dt)
	if s.has("pet") and s.has("gear"):return
	if g.kills>_last_kills:s.kills=int(s.get("kills",0))+g.kills-_last_kills
	_last_kills=g.kills
	s.seconds=float(s.get("seconds",0))+dt
	if int(s.get("lesson",0))==0 and g.ui.stick.length()>.12:
		_walk+=dt
		if _walk>=.22:s.lesson=1
	_delay=maxf(0,_delay-dt)
	if _delay>0:return
	var kills:=int(s.get("kills",0))
	var elapsed:=float(s.seconds)
	if not s.has("level") and ((kills>=8 and elapsed>=18.0) or elapsed>=45.0):
		_level(g,s)
	elif g.home_lamp==0 and not s.has("preview") and ((kills>=28 and elapsed>=61.0) or elapsed>=100.0):
		_trial=true
		s.preview=true
		g._refresh_skills()
		g.ui.layout()
		_celebrate(g,"試用%s　過關後就能保留"%g.skills.book[2].name,Color(.52,.88,1))
	elif not s.has("gear") and ((kills>=50 and elapsed>=121.0) or elapsed>=160.0 or g.mode=="boss"):
		_gift(g,s)
	elif not s.has("pet") and elapsed>=450.0:
		_adopt(g,s)
	else:return
	_save(g)
