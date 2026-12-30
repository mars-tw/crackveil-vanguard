extends Node2D
const ROOM:=preload("res://scripts/room/room.gd")
const HERO:=preload("res://scripts/actors/hero.gd")
const FOE:=preload("res://scripts/actors/foe.gd")
const BOSS:=preload("res://scripts/actors/boss.gd")
const FX:=preload("res://scripts/fx/fx.gd")
const UI:=preload("res://scripts/ui/ui.gd")
const GROWTH:=preload("res://scripts/run/growth.gd")
const WARDROBE:=preload("res://scripts/run/wardrobe.gd")
const BOT:=preload("res://scripts/run/bot.gd")
const SAVE:="user://v2_first.json"
const PPM:=95.6             # 戰鬥時一公尺在 720 高的畫布上幾像素（比樣張推近兩成）
var room:Node2D
var hero:=HERO.new()
var fx:=FX.new()
var ui:=UI.new()
var r25:=preload("res://r25/bridge.gd").new()
var outing:=preload("res://scripts/run/r16_field.gd").new()
var growth:=GROWTH.new()
var points:RefCounted
var perks:RefCounted=preload("res://scripts/run/perks.gd").new()
var effects:RefCounted=preload("res://scripts/run/effects.gd").new()
var wardrobe:=WARDROBE.new(growth)
var cam:=Camera2D.new()
var world:=Node2D.new()
var plan:Dictionary
var lines:Dictionary
var cards:Dictionary
var drops_book:Dictionary:
	get:
		if drops_book.is_empty():drops_book=JSON.parse_string(FileAccess.get_file_as_string("res://data/drops.json"))
		return drops_book
var mode:=""
var step_i:=-1
var packs24:=preload("res://r24/packs.gd").new()
var marks24:=preload("res://r24/marks.gd").new()
var foes:Array=[]
var boss:Node2D
var waves:Array=[]
var wave_n:=0
var seal_on:=false
var seal_t:=0.0
var guard_t:=0.0
var bell_hp:=0
var eclipse_ready:=false
var bell_shake:=0.0
var done_room:=false
var seals:=0
var time_used:=0.0
var time_full:=240.0
var hold:=0.0
var kick:=Vector2.ZERO
var push_in:=0.0            # 換裝、出場的鏡頭推近
var slow:=0.0
var r24:=preload("res://r24/treasure.gd").new()
var loot:Dictionary={}
var drops:Array=[]
var later:Array=[]          # [幾秒後, 做什麼]
var fade:=1.0
var fade_to:=1.0
var next:Callable
var said:Dictionary={}
var kills:=0
var fervor:=preload("res://scripts/run/fervor.gd").new()
var told:={}                # 每種掉落物說明過幾次
var fresh_tip:=[]
var owed:=false              # 這間的獎勵還沒拿完，門先不開
var won:=false
var rubble:=0.0
var leap_gap:=0.0
var dim:=1.0
var breath:=0.0             # 兩波之間的喘息
var home_lamp:=0
var clock:=0.0
var dice:=RandomNumberGenerator.new()
var bot:RefCounted
var stepped:=false
var done:=0
var fixed:=1.0/30.0
var fallen:=0
var fall_wait:=0.0
var rise_pending:=false
var paid_win:=false
var cost:=0
var primary_invalid:=false
var save_locked:=false
var book14:=preload("res://r14/journal.gd").new()
var tale14:=preload("res://r14/chronicle.gd").new()
var village14:CanvasLayer
var journey:=preload("res://r26/journey.gd").new()
var haven22:=preload("res://r22/port.gd").new()
var demo14:=false
var expeditions:CanvasLayer
const HALL:="res://r8/hall.gd"
const RECORDS:="res://r8/records.gd"

func _read_progress(path:String) -> Dictionary:
	if not FileAccess.file_exists(path):return {}
	var parser:=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK:return {}
	var data:Variant=parser.data
	if not data is Dictionary or not data.get("worn") is Dictionary or not data.get("owned") is Array:return {}
	for part in ["keep","points","purse","inst","told"]:
		if not data.get(part,{}) is Dictionary:return {}
	return data

func _ready() -> void:
	E.boot_mark("M10")
	preload("res://scripts/room/art.gd").forced=_query("noastc")!=""
	RenderingServer.set_default_clear_color(Color(.012,.018,.05))
	if _query("run")!="" or _query("start")!="" or _query("step")!="":
		_plan(maxi(1,int(_query("run"))))
	E.boot_mark("M11")
	lines=JSON.parse_string(FileAccess.get_file_as_string("res://data/lines.json"))
	var seed_:=_query("seed")
	dice.seed=int(seed_) if seed_!="" else 20261224
	seed(dice.seed)
	add_child(world)
	hero.power=growth
	hero.fatal_handler=try_fatal_revive
	ui.game=self
	E.boot_mark("M12")
	add_child(ui)
	add_child(cam)
	cam.make_current()
	room=ROOM.new()
	world.add_child(room)
	var st_q:=_query("start")
	var init_rm:="village"
	if st_q!="":
		var si:=int(st_q)
		init_rm=plan.final.room if si>=plan.rooms.size() else plan.rooms[clampi(si,0,plan.rooms.size()-1)].room
	E.boot_mark("M18" if RenderingServer.has_os_feature("astc") else "M19")
	E.boot_mark("M20")
	room.setup(init_rm)
	E.boot_mark("M21")
	room.stage.add_child(hero)
	hero.setup(room,Vector2(room.meta.enter[0],room.meta.enter[1]))
	E.boot_mark("M22")
	hero.strike.connect(_strike)
	world.add_child(fx)
	fx.hero=hero
	points=preload("res://scripts/run/points.gd").new(growth)
	perks.game=self
	points.changed.connect(_aura)
	effects.game=self
	wardrobe.changed.connect(func():
		hero.wield(str(wardrobe.worn.get("mainhand","")))
		_spell_rank()
		effects.load_worn(wardrobe)
		_sync_ability_visuals())
	wardrobe.hidden_unlocked.connect(func(h:Dictionary):
		_queue_reveal("隱藏能力解開！【%s】%s"%[str(h.name),str(h.effect)],fx.AB_COL.get(str(h.get("ability","holy")),Color(1,.9,.5))))
	wardrobe.tier_reveal.connect(func(tn:int,iid:String):
		var tname:String=wardrobe.TIER_NUM_NAME.get(tn,"高階")
		_queue_reveal("首次裝備【%s】%s！"%[tname,str(wardrobe.items[iid].name)],wardrobe.TIER_COL.get(tn,Color(1,.85,.4)),tn))
	wardrobe.set_completed.connect(func(_skey:String,sinfo:Dictionary):
		ui.prizes.complete(ui,sinfo))
	effects.load_worn(wardrobe)
	hero.perks=perks
	E.hero_hurt.connect(func(_a):_scorch())
	E.swing.connect(func(m,_a):perks.swung(m))
	E.boot_mark("M30")
	var old:Dictionary=iron.read()
	if not iron.active and _query("fresh")=="":
		save_locked=not CLOUD.Vault.recover()
		old=_read_progress(SAVE)
		if old.is_empty():
			primary_invalid=FileAccess.file_exists(SAVE)
			if primary_invalid or FileAccess.file_exists(SAVE+".new") or not OLD.here():
				old=_read_progress(SAVE+".bak")
	E.boot_mark("M31")
	home_lamp=int(old.get("lamps",0))
	keep=old.get("keep",{})
	if keep.has("return21"):
		var last:Variant=keep.return21
		if not last is Dictionary or not last.get("now") is Dictionary or not last.get("map") is Dictionary or str(last.map.get("stage",0)).to_int() not in range(1,11) or not last.map.has("energy"):
			keep["unreadable_trip"]=last
			keep.erase("return21")
	var zoom_pref:Variant=keep.get("camera",1)
	camera_step=clampi(int(zoom_pref),0,2) if typeof(zoom_pref) in [TYPE_INT,TYPE_FLOAT] else 1
	if old.is_empty() and not iron.active:
		keep.guided_start=true
		keep.r20_first={}
		keep.r22={"step":0}
	if iron.active and old.is_empty():keep.r22={"step":6,"veteran":true}
	if keep.has("from_old") and not keep.has("stage_imported"):
		home_lamp=maxi(home_lamp,mini(RUNS.size(),keep.get("clears",[]).size()))
		keep.stage_imported=true
	mates.restore(keep.get("mates",{}))
	told=old.get("told",{})
	points.load_from(old.get("points",{"level":int(_query("level")) if _query("level")!="" else 1}))
	if _query("spend")!="":
		var pay:={}
		for q in _query("spend").split(","):pay[q.get_slice(":",0)]=int(q.get_slice(":",1))
		points.load_from({"level":points.level,"spent":pay})
	var folder:=_query("old")
	if not iron.active and old.is_empty() and (folder!="" or _query("fresh")=="" and OLD.here()):_welcome(folder)
	else:
		if old.has("worn"):
			wardrobe.restore(old,hero.look)
		else:
			var starter_worn:={"mainhand":"junk_weapon","offhand":"junk_offhand","helm":"junk_helm","guard":"junk_guard","belt":"junk_belt","gloves":"junk_gloves","boots":"junk_boots","cloak":"junk_cloak"}
			wardrobe.restore({"worn":starter_worn,"owned":starter_worn.values(),"purse":{"gold":0,"sand":0,"ticket":0,"moon":0,"scroll":3,"set_shard":0}},hero.look)
		OLD.apply_base(growth,keep.get("base",{}))
	iron.apply(self)
	wardrobe.now_level=OLD.ilv(points.level)
	E.boot_mark("M32")
	_load_jobs()
	var want_cls:=str(keep.get("job_class","vanguard"))
	if keep.has("from_old") and not keep.has("class_imported") and jobs.size()>1:
		want_cls=str(keep.get("path",want_cls))
		keep.class_imported=true
	switch_class(want_cls,false)
	E.boot_mark("M33")
	r25.restore(self)
	camp.restore(self)
	_dress()
	summon=SUMMON.new(wardrobe)
	summon.load_from(keep.get("summon",{}))
	book14.setup(keep.get("r14",{}),0)
	keep.r14=book14.state
	tale14.bind(book14)
	for code in keep.get("clears",[]):
		if code in ["garden","ember"]:tale14.encounter(str(code))
	E.swing.connect(_swing14)
	if news.size():
		summon.from_old(news.pity)
		_save()
	elif keep.has("pity") and not keep.get("summon",{}).has("pity"):
		summon.from_old(keep.pity)
	if _query("seed")!="":summon.rng.seed=int(_query("seed"))
	E.boot_mark("M40")
	cloud=CLOUD.new()
	cloud.offline_slot=iron.active
	add_child(cloud)
	cloud.idle=func() -> bool:return not iron.active and mode=="village" and is_inside_tree() and not is_instance_valid(expeditions) and not is_instance_valid(village14) and not camp.active() and not r25.is_open() and not save_locked
	cloud.changed.connect(func():
		if ui.page=="set":_set_page())
	cloud.replaced.connect(func():get_tree().change_scene_to_file.call_deferred("res://scenes/Main.tscn"))      # 進度整份換掉：整個重開
	E.boot_mark("M41")
	ads.suppressed=iron.active
	ads.node=ADMOB.new()
	ads.node.may_watch=func() -> bool:return not iron.active and (home_lamp>=3 or _summon_open())      # 過前三趟或召喚開了才有廣告
	ads.node.mute.connect(func(on:bool):
		if on:AudioDirector.ad_begin()
		else:AudioDirector.ad_end())
	ads.node.hold.connect(func(on:bool):ad_on=on)
	ads.node.waiting.connect(func(on:bool,text:String):
		if on:ui.open("adwait",{"text":text}))
	ads.node.notice.connect(func(t:String):
		if ad_context!="":return
		if ui.page in ["summon","adwait"]:_altar(t)
		elif ui.page=="result":ui.open("result",shelf.merged({"note":t},true)))
	add_child(ads.node)
	E.boot_mark("M42")
	ads.fake=not iron.active and _query("ads")=="fake" and OS.is_debug_build()
	chosen_run=clampi(int(keep.get("pick_run",0)),0,RUNS.size())
	_daily_sync()
	ui.pressed.connect(_press)
	_loud()
	E.say.connect(say)
	E.boot_mark("M50")
	ui.layout()
	stepped=_query("step")!=""
	if stepped:AudioDirector.tape_t=0.0
	if _query("bot")!="":
		bot=BOT.new()
		bot.game=self
		ui.fake=true
	journey.bind(self)
	haven22.bind(self)
	if _query("start")!="":
		for id in _query("wear").split(",",false):wardrobe.wear(id,hero.look)
		step_i=int(_query("start"))
		_enter(step_i)
	else:
		E.boot_mark("M60")
		ui.prepare_return(old,news)
		village(false,true)
		E.boot_mark("M61")
		if iron.active:
			if old.is_empty():_save()
		elif not save_locked:_gift()
		else:ui.tip("gem_on","存檔尚未復原，請先保留原檔並重新開啟。")
		if not news.is_empty():
			shelf={"news":news,"wardrobe":wardrobe,"leaf":0}
			ui.open("welcome",shelf)
	if camp.save_initial and not save_locked and _query("fresh")=="":_save()
	if _query("stock")!="":      # 錄影用：背包先放一批有圖示的裝備，好示範一鍵配裝和清理
		for id in wardrobe.items:
			if ResourceLoader.exists("res://art/hero/icons/%s.png"%id):wardrobe.gain(id)
	if _query("show")!="":      # 拍頁面用：背包塞滿有圖示的裝備，直接開到那一頁
		for id in wardrobe.items:
			if ResourceLoader.exists("res://art/hero/icons/%s.png"%id):wardrobe.gain(id)
		if _query("pets")!="":
			for pid in mates.book.pets:
				if not pid in mates.own:mates.own.append(pid)
		if _query("wear")!="":
			for id in _query("wear").split(",",false):wardrobe.wear(id,hero.look)
		after(.6,func():
			var sw:String=_query("show")
			if sw in ["stage","mates","growth","summon","set"]:_press(sw)
			else:
				_press("gear")
				if sw!="gear":_press(sw))
	cam.position=_eye()
	E.boot_mark("M70")
	cam.force_update_scroll()

static var force:Dictionary={}
var lab_skills:=0

func _lab() -> void:
	hero.hp=hero.hp_max
	guard_t=0
	seal_t=0
	if mode=="room" and alive()<=int(force.crowd)-10:
		waves=[{"hound":int(force.crowd)-alive()-int(force.puppets),"puppet":int(force.puppets),"at":"rush"}]
		wave_n=0
		_wave()
	if boss:boss.hp=maxf(boss.hp,boss.hp_max*.28)

const SIDE:=["mates","gear","growth","welcome","summon","got","falling","stage","codex","ritual","reid"]      # 面板在右邊、隊長站左邊的頁
const OLD:=preload("res://scripts/run/old_save.gd")
var keep:Dictionary={}      # 從舊版帶來、還沒有頁面用到的東西，原樣留著
var news:Dictionary={}
var rift_tier:=1             # 裂度由鍛堂與選關共用
var camp:=preload("res://scripts/run/r16_camp.gd").new()
var chosen_run:=0            # 0＝自動照進度；1～10＝指定第幾關
var active_class:="vanguard" # vanguard / necromancer / storm
var jobs:Dictionary={}
var camera_step:=1
var voyage:=preload("res://scripts/run/u1_voyage.gd").new()
var iron:=preload("res://scripts/run/iron.gd").new()
var trail:=preload("res://scripts/run/camp_save.gd").new()
var fire:=preload("res://scripts/run/r21_fire.gd").new()
var intro:=preload("res://scripts/run/r22_intro.gd").new()
var energy:=preload("res://scripts/run/r20_energy.gd").new()
var energy_hud:=preload("res://scripts/ui/r20_energy_hud.gd").new()
var first:=preload("res://scripts/run/r20_first.gd").new()
var skills:=preload("res://scripts/run/r20_loadout.gd").new()
var loadout_from:=""
var spells:RefCounted
var spell_fx:RefCounted
var soldiers:RefCounted
const R3_ROOT:="res://art/r3/"
var _cast_hits:={}
var _cast_kills:=0
var _last_cast_slot:=1
var _buffered_slot:=0
var _buffered_aim:=Vector2.ZERO
var haz_t:=0.0               # 關卡環境／首領機制計時
var boss_summoned:=[false,false]
var stage_list_cache:Array=[]
var daily_mode:=false        # 今日挑戰
var run_gold:=0              # 本趟獲得的金幣
var run_sand:=0              # 本趟獲得的鍛砂
var ad_revived:=false        # 本趟是否已看廣告復活
var ad_doubled:=false        # 本趟是否已看廣告領雙倍金幣
var ad_context:=""
var boost_active:=false

func offer_ready() -> bool:
	return not iron.active and ad_context=="" and ads.ready() and (home_lamp>=3 or _summon_open())

func _offer_next_boost() -> void:
	if ui.page!="stage" or not offer_ready() or keep.get("next_boost",false):return
	ad_context="boost"
	ads.show("next_boost",func():
		if ad_context!="boost" or keep.get("next_boost",false):return
		keep.next_boost=true
		_save(),
	func():
		ad_context=""
		_open_stage("下一場一般關卡已加強" if keep.get("next_boost",false) else "這次沒看完，可以直接出擊"))

func _show_reroll() -> void:
	var options:Dictionary=wardrobe.reidentify_options()
	if options.is_empty():return
	shelf=options.merged({"wardrobe":wardrobe,"pick":options.key},true)
	ui.open("reid",shelf)

func _request_reroll(key:String,by_scroll:bool) -> void:
	if ui.page!="gear" or not wardrobe.can_reroll(key):return
	if by_scroll:
		var res:Dictionary=wardrobe.reidentify_roll(key,true)
		if res.ok:
			_save()
			_show_reroll()
		else:_shelf({"note":res.why,"card":""})
		return
	if not offer_ready() or wardrobe.reidentify_left()<=0:return
	ad_context="reidentify"
	ads.show("reidentify",func():
		if ad_context=="reidentify" and wardrobe.reidentify_roll(key).ok:_save(),
	func():
		ad_context=""
		if not wardrobe.reid_pending.is_empty():_show_reroll()
		else:_shelf({"note":"這次沒看完，次數沒有扣","card":""}))

const DAILY_RULES:=[
	{"name":"週日・疾風","text":"跑得更快，怪比較耐打","mods":{"run":["x",1.25],"foe.hp":["x",1.35]},"room":"steps","boss":"terrace"},
	{"name":"週一・快刀","text":"普攻更痛，怪更兇","mods":{"atk.power":["x",1.25],"foe.hp":["x",1.20]},"room":"court","boss":"terrace"},
	{"name":"週二・星旋","text":"旋斬冷卻縮短，王更耐打","mods":{"skill.cool":["x",0.70],"foe.hp":["x",1.25]},"room":"bells","boss":"ruin","who":"warden"},
	{"name":"週三・鐵壁","text":"受擊減傷，怪群更多","mods":{"take.near":["x",0.80],"foe.hp":["x",1.30]},"room":"arbor","boss":"terrace"},
	{"name":"週四・輕身","text":"閃避冷卻縮短，怪更硬","mods":{"dodge.cool":["x",0.65],"foe.hp":["x",1.40]},"room":"watch","boss":"ruin","who":"warden"},
	{"name":"週五・烈燈","text":"燈照更遠，火盆更亮","mods":{"lamp":["x",1.40],"foe.hp":["x",1.25]},"room":"fallen","boss":"terrace"},
	{"name":"週六・血月","text":"雙方傷害提高，鍛砂翻倍","mods":{"atk.power":["x",1.30],"skill.power":["x",1.30],"foe.hp":["x",1.30]},"room":"court2","boss":"terrace","dark":true}
]

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and journey and journey.blocked():
		journey.screen.close()
		return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(ui) and ui.page=="loadout":
		_loadout_close()
		return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and r25.is_open():
		r25.close()
		return
	if what==NOTIFICATION_EXIT_TREE and is_inside_tree():r25.close(true)
	if what==NOTIFICATION_EXIT_TREE and is_instance_valid(hero):hero.fatal_handler=Callable()
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED] and not book14.state.is_empty():
		if is_instance_valid(village14):village14.refresh_day()
		else:book14.refresh(tale14.cleared)
		camp.resume(self)
	if what==NOTIFICATION_EXIT_TREE and camp and camp.active() and is_inside_tree():
		get_tree().quit_on_go_back=bool(camp.panel.get_parent().get_meta("quit_before",true))
	if what==NOTIFICATION_EXIT_TREE and is_instance_valid(expeditions) and is_inside_tree():
		get_tree().quit_on_go_back=bool(expeditions.get_meta("quit_before",true))
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST]:
		r25.cancel()
		if is_node_ready():
			if journey.inside():journey.checkpoint()
			else:trail.interrupt(self)
		if mode in ["room","boss"] and ui.page=="" and not ad_on and not bot and not outing.vault:
			_open_pause()

static func _today_id() -> int:
	return int((Time.get_unix_time_from_system()+Time.get_time_zone_from_system().bias*60)/86400.0)

static func _today_wd() -> int:
	var dt:=Time.get_datetime_dict_from_system()
	return clampi(int(dt.get("weekday",0)),0,6)

func _daily_sync() -> void:
	var day:=_today_id()
	var g:Dictionary=keep.get("dgoals",{})
	if int(g.get("day",-1))!=day:
		keep.dgoals={"day":day,"daily":0,"boss":0,"kills":0,"done":[],"ad_double":0,"daily_paid":0}

func _daily_progress(kind:String,delta:int=1) -> String:
	_daily_sync()
	var g:Dictionary=keep.dgoals
	g[kind]=int(g.get(kind,0))+delta
	var done:Array=g.done
	var got:=[]
	for q in [["daily",1,"今日挑戰",400,4,0],["boss",1,"打倒一隻王",500,5,1],["kills",30,"打倒 30 隻怪",300,3,0]]:
		if not q[0] in done and int(g.get(q[0],0))>=int(q[1]):
			done.append(q[0])
			wardrobe.purse.gold+=int(q[3])
			wardrobe.purse.sand+=int(q[4])
			wardrobe.purse.ticket+=int(q[5])
			got.append(q[2])
	g.done=done
	keep.dgoals=g
	return "" if got.is_empty() else "完成戰鬥目標：%s"%("、".join(got))

func daily_done_count() -> int:
	_daily_sync()
	return (keep.dgoals.get("done",[]) as Array).size()

func _open_pause(confirm_leave:=false) -> void:
	shelf={"confirm":confirm_leave,"loud":keep.get("loud",{"music":8,"sound":8}),"time":int(time_used),"kills":kills,"gold":run_gold,"sand":run_sand}
	ui.open("pause",shelf)

func _open_town() -> void:
	if haven22.show_town():return
	if not feature_open(1) or mode!="village" or ui.page!="home" or is_instance_valid(village14):return
	if is_instance_valid(expeditions) or ad_on or ad_context!="" or next.is_valid():return
	if save_locked or cloud.busy:
		ui.tip("gem_on","進度正在處理，請稍後再進村。")
		return
	village14=load("res://scripts/run/village_port.gd").new()
	add_child(village14)
	village14.enter(self)

func _record14(metric:String) -> void:
	if mode in ["room","boss"]:
		haven22.record(metric)
		book14.record(metric,0 if daily_mode else run_n)
		wardrobe.record_total(metric,daily_mode)

func _swing14(action:String,_at:Vector2) -> void:
	if action=="skill" and demo14:
		demo14=false
		return
	if action in ["skill","dodge"]:_record14(action)
	if in_combat():fervor.move_fx(self,action)

func _open_expeditions() -> void:
	if is_instance_valid(expeditions) or mode!="village" or ui.page!="stage" or hero.busy() or ad_on or ad_context!="" or fade_to<1 or next.is_valid():return
	if not feature_open(5) or not ResourceLoader.exists(HALL):return
	if save_locked or cloud.busy:
		_open_stage("進度正在處理，請稍後再試。")
		return
	var hall:CanvasLayer=load(HALL).new()
	expeditions=hall
	hall.set_meta("quit_before",get_tree().quit_on_go_back)
	get_tree().quit_on_go_back=false
	ui.hot.clear()
	ui.stick_id=-99
	ui.stick=Vector2.ZERO
	ui.set_process_input(false)
	ui.hide()
	set_process(false)
	growth.drop("daily:")
	growth.drop("card:")
	_spell_rank()
	growth.drop("rift:")
	add_child(hall)
	hall.growth=growth
	hall.class_selected.connect(func(id:String):switch_class(id))
	hall.world_met.connect(func(id:String):
		Ears.prepare_boss(id)
		Ears.extra.play("boss",id,"phase")
		tale14.encounter(id)
		_save())
	hall.feedback.connect(func(event:String):
		if event=="tap":E.ui.emit("ui_tap")
		elif event in ["tell","struck"]:Ears.extra.play("boss",hall.duel.kind,event)
		elif event=="hit":E.ui.emit("card_pick")
		elif event=="win":E.ui.emit("coin")
		elif event in ["down","time"]:E.ui.emit("ui_no"))
	hall.closed.connect(func():
		Ears.enter_room(active_class,false)
		get_tree().quit_on_go_back=bool(hall.get_meta("quit_before"))
		hall.queue_free()
		expeditions=null
		set_process(true)
		ui.set_process_input(true)
		ui.show()
		_open_stage())
	var legacy:RefCounted
	if keep.has("from_old") and keep.get("r8",{}).get("legacy",{}).is_empty() and OLD.here():
		legacy=OLD.new()
		var files:={}
		for k in OLD.FILES:files[k]="user://"+OLD.FILES[k]
		if not legacy.read(files):legacy=null
	hall.open(keep,wardrobe.purse,_save,active_class,cloud,legacy)

func _after_ten(action:String) -> void:
	village(false)
	if action=="next_tier":
		if rift_tier<10:camp.adjust(self,1)
		else:_open_stage("裂度已達最高階，可改選其他關卡。")
	else:
		ui.open("hunt",{"wardrobe":wardrobe})

func _open_stage(note:="") -> void:
	_daily_sync()
	var wd:=_today_wd()
	var best:Dictionary=keep.get("daily_best",{})
	var leaf:=int(shelf.get("leaf",0)) if ui.page=="stage" else int((next_stage()-1)/5)
	shelf={"run":chosen_run,"rift":rift_tier,"lamp":home_lamp,"daily":DAILY_RULES[wd],"best":int(best.get(str(wd),0)),"goals":keep.dgoals,"note":note,"stages":stage_catalog(),"leaf":leaf}
	ui.open("stage",shelf)

func stage_catalog() -> Array:
	if stage_list_cache.is_empty():
		var index:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/stage_index.json"))
		for i in RUNS.size():
			var j:Dictionary=index[i]
			var stage_path:="res://r21/stages/%02d.json"%(i+1)
			if FileAccess.file_exists(stage_path):
				var region:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(stage_path)).routes[0]
				j.name=region.title
				j.desc="打怪引出守鑰者，集滿碎片開王門。地下階梯通往精英巢。"
			stage_list_cache.append({"id":i+1,"name":str(j.get("name","第 %d 關"%(i+1))),"boss":str(j.get("boss","")),"desc":str(j.get("desc","")),"sets_hint":wardrobe.stage_sets_hint(i+1)})
	return stage_list_cache

func _refresh_skills() -> void:
	skills.restore(active_class,points.level,home_lamp>0 or first.trial(self),keep)
	hero.job.skills=skills.slots

func skill_book() -> Array:
	return skills.book

func skill_prompt() -> String:
	if intro.running:return intro.hint(self)
	if not in_combat() or ui.page!="" or hero.dead() or demo14:return ""
	return first.hint(self) if first.quiet(self) else skills.prompt()

func skill_slot_open(slot:int) -> bool:
	return skills.slot_open(slot)

func skill_alert(slot:int) -> bool:
	return skills.alert(slot)

func _loadout_open() -> void:
	if ui.page not in ["","home","pause"] or next.is_valid() or ad_on or hero.dead():return
	loadout_from=ui.page
	skills.reviewed=skills.available
	keep.skill_sets[active_class].reviewed=skills.reviewed
	ui.open("loadout",{})

func _loadout_close() -> void:
	if ui.page!="loadout":return
	ui.clear_page()
	ui.layout()
	if loadout_from=="home":ui.open("home")
	elif loadout_from=="pause":_open_pause()
	loadout_from=""

func _equip_skill(slot:int,id:String) -> void:
	if ui.page!="loadout" or not skills.can_equip(slot,id):return
	if save_locked or cloud.busy:
		ui.tip("gem_on","存檔處理中，請稍後再換招。")
		return
	if spells and (not spells._pending.is_empty() or hero.spell_buffered):
		ui.tip("gem_on","請先回戰場，等這招放完再換。")
		return
	if not skills.equip(slot,id,spells.cooldown if spells else {}):return
	ui.layout()
	ui.open("loadout",{})
	if not _save():ui.tip("gem_on","技能還沒存好，請確認儲存空間。")

func _load_jobs() -> void:
	var all_jobs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	jobs={"vanguard":all_jobs.vanguard}
	for cid in ["necromancer","storm"]:
		var job:Dictionary=all_jobs.get(cid,{})
		if job.get("view","")!=R3_ROOT+"adapter/class_view.gd" or job.get("skills",[]).size()!=4:continue
		if not ResourceLoader.exists(job.body) or not FileAccess.file_exists(job.anims):continue
		if not ResourceLoader.exists(job.view) or not ResourceLoader.exists(R3_ROOT+"combat/class_skills.gd") or not ResourceLoader.exists(R3_ROOT+"combat/skill_fx.gd"):continue
		if cid=="necromancer" and not ResourceLoader.exists(R3_ROOT+"models/skeleton.glb"):continue
		if job.skills.all(func(id):return ResourceLoader.exists(R3_ROOT+"icons/"+str(id)+".png")):jobs[cid]=job

func switch_class(cid:String,save_now:=true) -> void:
	if save_now and (mode!="village" or hero.busy() or not jobs.has(cid)):return
	if not jobs.has(cid):cid="vanguard"
	if save_now and active_class==cid:return
	var loadouts:Dictionary=keep.get("class_hands",{})
	if save_now:
		loadouts[active_class]={"mainhand":wardrobe.worn.get("mainhand",""),"offhand":wardrobe.worn.get("offhand","")}
		keep.class_hands=loadouts
	wardrobe.reserved_hands.clear()
	for job_data in jobs.values():
		for starter in job_data.get("start",[]):wardrobe.reserved_hands[starter]=true
	for other in loadouts:
		if other==cid or not loadouts[other] is Dictionary:continue
		for item in loadouts[other].values():
			if item in wardrobe.owned:wardrobe.reserved_hands[item]=true
	_clear_magic(true)
	active_class=cid
	cards=JSON.parse_string(FileAccess.get_file_as_string("res://data/cards.json"))
	if cid!="vanguard":
		var necro:=cid=="necromancer"
		cards.stride={"move":"atk","name":"追擊","text":"第三擊的距離\n增加 30%","mods":{"atk3.range":["x",1.3]}}
		cards.twice={"move":"atk","name":"重擊","text":"第三擊的傷害\n增加 50%","mods":{"atk3.power":["x",1.5]}}
		cards.wide={"move":"skill","name":"白骨軍勢" if necro else "奔雷",
			"text":"骨兵傷害 +30%\n上限 +1，最多 3 名" if necro else "連鎖可打 6 隻\n距離增加 25%",
			"icon":"summon" if necro else "chain",
			"mods":{"army.extra":["+",1],"army.power":["x",1.3]} if necro else {"chain.extra":["+",2],"chain.range":["x",1.25]}}
		cards.runspin={"move":"skill","name":"魂火" if necro else "雷湧","text":"法術傷害 +25%\n冷卻縮短 20%",
			"icon":"bone_spear" if necro else "bolt","mods":{"skill.power":["x",1.25],"skill.cool":["x",.8]}}
	Ears.job_id=cid
	keep.job_class=cid
	hero.set_class(cid)
	r25.sync()
	_refresh_skills()
	wardrobe.switch_job(str(hero.job.get("job_tag","拾燈人")),hero.job.get("start",["base01"]),hero.look,save_now and not loadouts.has(cid))
	if cid!="vanguard" and not loadouts.has(cid):
		for starter in hero.job.start:
			var slot:String=wardrobe.items[starter].slot
			if wardrobe.worn.get(slot,"") in ["junk_weapon","junk_offhand"] and wardrobe.can_wear(starter):
				wardrobe.wear(starter,hero.look,slot)
	if save_now:
		for slot in ["mainhand","offhand"]:
			var item:String=loadouts.get(cid,{}).get(slot,"")
			if item in wardrobe.owned and wardrobe.items[item].slot==slot and wardrobe.can_wear(item) and not wardrobe.is_unid(item):
				wardrobe.wear(item,hero.look)
	hero.wield(str(wardrobe.worn.get("mainhand","")))
	_dress()
	if save_now:
		ui.layout()
		_save()

func _prepare_magic() -> void:
	if spells:return
	spells=load(R3_ROOT+"combat/class_skills.gd").new(hero)
	spells.game=self
	spells.direct_calc=direct_damage
	spell_fx=load(R3_ROOT+"combat/skill_fx.gd").new(hero,spells)
	if active_class=="necromancer":soldiers=load(R3_ROOT+"adapter/soldier_views.gd").new(hero,spells)
	spells.landed.connect(_spell_hit)
	spells.combo.connect(func(label:String,_at:Vector2):fervor.message(label,1.25))
	effects.r12_bind(spells)
	spells.cue.connect(outing.cue)
	_spell_rank()

func _spell_rank() -> void:
	if not spells:return
	var key:String=wardrobe.worn.get("mainhand","")
	var rank:=int(wardrobe.items.get(key,{}).get("rank",0))
	spells.soldier_limit=clampi(rank+1+int(growth.val("army.extra",0)),1,3)
	spells.chain_limit=mini(6,(6 if rank>=2 else 4)+int(growth.val("chain.extra",0)))

func _clear_magic(reset:=false) -> void:
	demo14=false
	hero.spell_buffered=false
	_buffered_slot=0
	if spells:spells.clear(reset)
	if spell_fx:spell_fx.clear()
	if soldiers:soldiers.clear()
	_cast_hits.clear()
	_cast_kills=0
	if reset:
		soldiers=null
		spell_fx=null
		spells=null

func cast_skill(slot:int,dir:Vector2) -> bool:
	if not spells or not skill_slot_open(slot) or hero.job.skills[slot-1]=="":return false
	if mode not in ["room","boss"] or hero.dead() or won:return false
	if dir.length()<.12:
		dir=hero.aim(Vector2.ZERO)
		if dir==Vector2.ZERO:dir=hero.facing
	if hero.act.begins_with("atk") and hero.busy() and float(spells.cooldown.get(slot,0.0))<=0.0:
		_buffered_slot=slot
		_buffered_aim=dir
		hero.spell_buffered=true
		hero.queued=false
		return true
	if not spells.cast(slot,dir):return false
	_last_cast_slot=slot
	return true

func _spell_hit(id:String,foe:Node2D,origin:Vector2,damage:float,level:int) -> void:
	E.hit.emit(foe.spot,origin,foe.data.stuff,level,1)
	if is_instance_valid(trail.field):trail.field.map.land.splash(foe.spot,1.6)
	if level>1:fx.number(foe.spot,int(damage),false)
	if id=="chain":wardrobe.track_hidden("chain_hits",1)
	if id=="corrosion" and not foe.alive:wardrobe.track_hidden("kills_poison",1)
	if id!="summon" and not _cast_hits.has(foe):
		_cast_hits[foe]=true
		if not foe.alive:_cast_kills+=1
		effects.hit("skill",foe,false,int(damage))

func _tick_magic(dt:float) -> void:
	if not spells or dt<=0 or not mode in ["room","boss"]:return
	if hero.spell_buffered:
		if hero.act in ["hurt","dodge","fall","victory"]:
			hero.spell_buffered=false
		elif not hero.busy():
			hero.spell_buffered=false
			if not cast_skill(_buffered_slot,_buffered_aim):E.ui.emit("ui_no")
	skills.tick(dt*growth.val("cool.rate",1.0))
	spell_fx.tick(dt,fx.vfx_bright)
	var before:=float(spells.cooldown.get(_last_cast_slot,0.0))
	_cast_hits.clear()
	_cast_kills=0
	spells.tick(dt)
	if demo14 and not hero.spell_buffered and spells._pending.is_empty() and float(spells.cooldown.get(_last_cast_slot,0.0))<=0:
		demo14=false
	if soldiers:soldiers.tick(dt)
	if before<=0 and float(spells.cooldown.get(_last_cast_slot,0.0))>0:
		Ears.cast_action=str(hero.job.skills[_last_cast_slot-1])
		if not demo14:
			skills.learned[Ears.cast_action]=true
			first.cast(self)
		E.swing.emit("skill",hero.spot)
		wardrobe.track_hidden("skills_cast",1)
		effects.landed("skill",_cast_hits.size(),_cast_kills,_cast_hits.keys())
		if _cast_hits.size()>=5:wardrobe.track_hidden("skill_multi5",1)
		if not _cast_hits.is_empty():hold=maxf(hold,.035)

func _open_help(from_page:String,leaf:=0) -> void:
	shelf={"from":from_page,"leaf":leaf%2}
	ui.open("help",shelf)
func _welcome(folder:String) -> void:
	var o:RefCounted=OLD.new()
	var paths:={}
	for k in OLD.FILES:paths[k]=("user://"+OLD.FILES[k]) if folder=="" else folder.path_join({"meta":"old120_meta.cfg","campaign":"old120_campaign.cfg","ach":"old120_ach.cfg"}.get(k,"沒有"))
	if folder=="qa":paths={"meta":"res://data/qa_meta.json","campaign":"res://data/qa_campaign.json","ach":""}      # 拍圖用，平常沒有這兩個檔
	if not o.read(paths):
		wardrobe.restore({"worn":{"mainhand":hero.job.start[0]}},hero.look)
		return
	news=o.move(wardrobe,points,growth,int(Time.get_unix_time_from_system()) if folder=="" else o.num("r77.afk_last_claim_unix"))
	if not wardrobe.worn.has("mainhand"):wardrobe.wear(hero.job.start[0],null)
	for s in wardrobe.worn:wardrobe.wear(wardrobe.worn[s],hero.look,s)
	mates.adopt(o)
	_dress()
	keep=o.make_keep(news)
	home_lamp=clampi(maxi(int(news.lamps),news.clears.size()),0,RUNS.size())
	wardrobe.restore_totals(o.num("r63.total_lifetime_kills"),home_lamp)
	keep.stage_imported=true
	keep.unmatched=news.lost
	if ResourceLoader.exists(RECORDS):
		load(RECORDS).new(keep,wardrobe.purse).import_legacy(o)
	reveals.clear()

const STYLE_TONE:={"str":Color(1.10,.84,.46),"agi":Color(.62,1.05,.88),"vit":Color(1.10,.62,.50),"foc":Color(.74,.68,1.25),"lit":Color(1.25,.60,.28)}
func _aura() -> void:
	var top:="str"
	for k in points.spent:
		if int(points.spent[k])>int(points.spent.get(top,0)):top=k
	var rc:Array=hero.job.get("ribbon_col",[.86,.93,1.0])
	var tone:Color=STYLE_TONE[top] if points.level>=50 else Color(rc[0],rc[1],rc[2])
	fx.style_tone=tone
	fx.refresh_ribbon()
	hero.look.dye(mates.cloth())
	hero.look.halo(mates.glow() if mates.coat!="skin_default" else tone if points.level>=100 else Color.BLACK)

var mates:RefCounted=preload("res://scripts/run/mates.gd").new()
const PET:=preload("res://scripts/actors/pet.gd")
var pet:Node2D
func _dress() -> void:
	hero.look.style(mates.part("head"),mates.part("back"),mates.part("suit"))
	_aura()
	_sync_ability_visuals()
	set_meta("title26",preload("res://r26/cosmetics.gd").apply(self))

func show_damage() -> bool:
	return keep.get("damage61",false)==true

func _vfx_bright() -> float:
	return clampf(float(keep.get("vfx_bright",0.85)),0.30,1.25)

func _sync_ability_visuals() -> void:
	if hero==null or hero.look==null or wardrobe==null:return
	var dom:Dictionary=wardrobe.dominant_abilities()
	var br:=_vfx_bright()
	hero.look.set_ability_visual(str(dom.primary),str(dom.accent),float(dom.power),br)
	if fx:fx.set_ability(str(dom.primary),str(dom.accent),float(dom.power),br)
	camp.outfit(self)
	wardrobe.u1_regalia(hero.look,br)

func try_fatal_revive() -> bool:
	if iron.active:
		iron.finish(self)
		return false
	return effects!=null and effects.try_fatal()

func _call_pet() -> void:
	if pet and is_instance_valid(pet):pet.queue_free()
	pet=null
	if room==null or not mates.ready(mates.out):return
	pet=PET.new()
	room.stage.add_child(pet)
	pet.setup(room,room.keep_inside(hero.spot+Vector2(-1.0,-.4),.25),"res://art/pets/"+mates.out,mates.book.pets[mates.out])

func _mates(tab:="") -> void:
	shelf={"m":mates,"tab":tab if tab!="" else shelf.get("tab","pet")}
	ui.open("mates",shelf)

func _finale(share:=.6) -> void:
	if hero.dead():return
	fx.slam(hero.spot,3.2)
	fx.crack(hero.spot,3.0,.02)
	kick=Vector2(0,15)
	hold=.05
	Input.vibrate_handheld(45)
	E.pillar_broken.emit(hero.spot)
	for i in 6:fx.wave(hero.spot,Vector2.from_angle(TAU*i/6.0+.3))
	for f in effects._near(hero.spot,4.4):effects._hurt(f,share,2)

const ADMOB:=preload("res://scripts/net/admob.gd")
var moon_out:=-14.1
var ad_on:=false      # 廣告蓋著：遊戲停住
const CLOUD:=preload("res://scripts/net/cloud.gd")
var cloud:Node
func _set_page() -> void:
	ui.open("set",{"cloud":cloud,"loud":keep.get("loud",{"music":8,"sound":8}),"vfx_bright":_vfx_bright(),"sure":shelf.get("sure",""),"typing":shelf.get("typing",false),"privacy":ads.node!=null and ads.node.is_privacy_options_required()})

func _loud() -> void:
	var v:Dictionary=keep.get("loud",{"music":8,"sound":8})
	for b in ["Music","Ambience"]:AudioDirector.set_volume(b,float(v.music)/10.0)
	for b in ["SFX","UI"]:AudioDirector.set_volume(b,float(v.sound)/10.0)

const SUMMON:=preload("res://scripts/run/summon.gd")
var summon:RefCounted
var ads:RefCounted=preload("res://scripts/run/ads.gd").new()
var falling:Array=[]      # 正在從天上掉下來的

func feature_open(trips:int) -> bool:
	return not keep.get("guided_start",false) or keep.has("from_old") or points.level>=100 or home_lamp>=trips

func next_goal() -> String:
	if feature_open(5):return ""
	return ["先出擊，帶一件裝備回村","再過一關，開放職業和選關","再過一關，就能用召喚券","再過一關，開放今日挑戰","再過一關，開放遠征"][clampi(home_lamp,0,4)]

func summon_open() -> bool:
	return feature_open(3) and (keep.get("gift",{}).get("days",0)>0 or _summon_open())

var gift_now:Array=[]
func _gift() -> void:
	var q:Dictionary=keep.get("gift",{"days":0,"last":-1})
	var today_:=int((Time.get_unix_time_from_system()+Time.get_time_zone_from_system().bias*60)/86400.0)
	var list:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/gift.json")).days
	if bot or _query("show")!="" or int(q.days)>=list.size() or today_<=int(q.last):return
	var r:Array=list[int(q.days)]
	q={"days":int(q.days)+1,"last":today_}
	keep.gift=q
	wardrobe.purse.ticket+=int(r[0])
	wardrobe.purse.gold+=int(r[1])
	wardrobe.purse.sand+=int(r[2])
	_save()
	if not feature_open(1):
		ui.open("home")
		ui.tip("gem_on","登入禮已放進背包",true)
		return
	gift_now=[q.days,r]
	if news.is_empty():after(4.4 if ui.return_active() else .6,_show_gift)

func _show_gift() -> void:
	if gift_now.is_empty() or mode!="village" or ui.page!="home":return
	shelf={"day":gift_now[0],"r":gift_now[1]}
	gift_now=[]
	ui.open("gift",shelf)
	E.ui.emit("card_pick")

func _summon_open() -> bool:
	return feature_open(3) and (home_lamp>=9 or wardrobe.purse.ticket>0 or wardrobe.purse.moon>0 or keep.has("from_old"))

func _altar(note:="") -> void:
	summon.today(int((Time.get_unix_time_from_system()+Time.get_time_zone_from_system().bias*60)/86400.0))
	ui.open("summon",{"s":summon,"w":wardrobe,"ads":not iron.active and ads.ready(),"note":note,"view":shelf.get("rates","")})

func _draw_from(altar:String,n:int) -> void:
	var got:Array=summon.draw(altar,n)
	if got.is_empty():
		_altar("暫時抽不了，次數還在。" if summon.can(altar,n) else "券不夠")
		return
	_save()      # 先存再演，中途關掉東西也在
	got.sort_custom(func(a,b):return a.rank>b.rank)
	shelf={"got":got,"altar":altar}
	ui.open("falling")
	var at:Vector2=hero.spot+Vector2(1.5,-.7)
	hero.facing=(at-hero.spot).normalized()
	var altar_tier:int=wardrobe.tier_of(got[0].id)
	E.loot_dropped.emit(at,false,altar_tier)
	falling=[fx.beam(at,false,wardrobe.icon(got[0].id),altar_tier)]
	after(2.4,_landed)

func _landed() -> void:
	if falling.is_empty():return
	for q in falling:
		if is_instance_valid(q):q.queue_free()
	falling=[]
	E.ui.emit("card_pick")
	ui.open("got",{"got":shelf.got,"w":wardrobe,"altar":shelf.altar,"more":summon.can(shelf.altar,shelf.got.size())})

func _query(key:String) -> String:
	if force.has(key):return str(force[key])
	if not OS.has_feature("web"):
		for a in OS.get_cmdline_user_args():
			if a.begins_with(key+"="):return a.substr(key.length()+1)
		return ""
	return str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')||''"%key,true))

func say(id:String,once:=true) -> void:
	if first.quiet(self) and mode=="room":return
	if once and said.has(id) or run_n>1 and id in ["move","hound","skill","seal"]:return      # 第二趟起不再教操作
	said[id]=true
	ui.say(lines[id][0],lines[id][1])

var reveals:Array[Dictionary]=[]
func _queue_reveal(message:String,col:Color,tier:=0) -> void:
	reveals.append({"text":message,"color":col,"tier":tier})

func in_combat() -> bool:
	return (mode=="room" and not done_room) or (mode=="boss" and not won)

func _play_reveal() -> void:
	if ui.return_active() or intro.pending(self) or first.quiet(self):return
	if reveals.is_empty() or in_combat() or fade<.98 or fade_to<1.0 or hero.dead():return
	if not ui.tips.is_empty() or ui.page!="home":return
	var r:Dictionary=reveals.pop_front()
	ui.tip("gem_on",r.text,true)
	fx.reveal_pillar(hero.spot,r.color,1.8 if r.tier>=7 else 1.4,1.25)
	E.ui.emit("card_pick")
	if r.tier>0:
		push_in=1.55
		hero.facing=Vector2(-.25,-1).normalized()
		hero.attack(hero.facing)

func after(s:float,f:Callable) -> void:
	later.append([s,f])

func go(f:Callable) -> void:
	next=f
	fade_to=0.0

const WARDEN:=preload("res://scripts/actors/warden.gd")
const RUNS:=[
	"res://data/run_01.json","res://data/run_02.json","res://data/run_03.json",
	"res://data/run_04.json","res://data/run_05.json","res://data/run_06.json",
	"res://data/run_07.json","res://data/run_08.json","res://data/run_09.json",
	"res://data/run_10.json"
]
var r11:=preload("res://scripts/r11_roster/roster.gd").new()
var run_n:=1
func next_stage() -> int:
	if iron.active:return mini(10,int(iron.run.clears)+1)
	if chosen_run>0:return chosen_run
	if keep.has("from_old") and home_lamp==RUNS.size() and points.level>=100:return RUNS.size()
	return home_lamp%RUNS.size()+1

func _plan(n:int) -> void:
	run_n=(maxi(n,1)-1)%RUNS.size()+1
	plan=JSON.parse_string(FileAccess.get_file_as_string(RUNS[run_n-1]))

func _load(name_:String,back:=false,room_look:Dictionary={},initial:=false) -> void:
	r25.clear_field()
	r24.pickup.flush(self)
	slow=0.0
	outing.release_room()
	Ears.enter_room(active_class,name_!="village")
	marks24.reset()
	r11.reset()
	if name_=="r23":preload("res://r24/packs.gd").register(FOE.book)
	hold=0
	kick=Vector2.ZERO
	punch=0.0
	ui.clear_tips()
	for f in foes:f.queue_free()
	foes.clear()
	if boss:boss.queue_free()
	boss=null
	drops.clear()
	oil.clear()
	bones.clear()
	coming.clear()
	loot={}
	later.clear()
	if has_meta("down"):remove_meta("down")
	haz_t=0.0
	boss_summoned=[false,false]
	var r:Node2D=room
	if not initial:
		if is_instance_valid(trail.field):
			trail.field.atlas.hide()
			trail.field=null
			trail.expanded=false
		if name_=="r23":
			r=preload("res://r23/field.gd").new()
			world.add_child(r)
			world.move_child(r,0)
			trail.field=r
			r.open_field(self,room_look)
		else:
			r=ROOM.new()
			world.add_child(r)
			world.move_child(r,0)
			var merged_look:Dictionary={}
			if name_!="village":
				merged_look=plan.get("look",{}).duplicate(true)
				if name_==plan.final.room:merged_look.merge(plan.final.get("look",{}),true)
				merged_look.merge(room_look,true)
			r.over=merged_look
			r.take_warmup(room,name_)
			r.setup(name_,back)
		hero.reparent(r.stage,false)
		room.queue_free()
		room=r
	if hero.has_meta("after_win"):hero.remove_meta("after_win")
	trail.took_loot=false
	hero.enter(r,r.keep_inside(Vector2(r.meta.enter[0],r.meta.enter[1]),.36),Vector2(0,-1) if back else Vector2(0,1))
	_call_pet()
	_clear_magic(false)
	hero.things=[]
	hero.boss_hit=1.0
	carrying=0
	fx.enter(r)
	ui.clear_page()
	if name_!="village":ui.layout()
	seal_on=false
	seal_t=0
	guard_t=0
	done_room=false
	owed=false
	won=false
	push_in=0
	hero.foes=foes

func village(back:bool,initial:=false) -> void:
	voyage.leave(self)
	trail.active=false
	intro.home(self)
	if initial or daily_mode:fire.potions=3
	_load("village",false,{},initial)
	mode="village"
	first.home(self)
	fervor.reset()
	hero.facing=Vector2(-.2,-1)
	hero.look.yaw=atan2(hero.facing.x,-hero.facing.y)
	if initial or daily_mode or hero.hp<=0:hero.hp=hero.hp_max
	E.place.emit("village","village")
	ui.open("home")
	if back and home_lamp==1 and not book14.state.story.read.get("opening",false):
		after(1.0,func():if not book14.state.story.read.get("opening",false):say("home1",false))
		after(5.0,func():if not book14.state.story.read.get("opening",false):say("home2",false))
		after(8.0,func():if not book14.state.story.read.get("opening",false):say("home3",false))

func start(as_daily:=false) -> void:
	if iron.active and (as_daily or not iron.profile.alive or keep.has("return21")):return
	if as_daily and keep.has("return21"):
		ui.tip("gem_on","這趟還沒結束。先續戰，或回角色選單另開新局。",true)
		return
	if mode=="village" and keep.has("return21") and not as_daily and not intro.running:
		trail.press(self,"r21_return")
		return
	if as_daily or mode!="village":fire.potions=3
	ui.front.start_trip(self)
	_refresh_skills()
	if spells:spells.clear()
	daily_mode=as_daily
	eclipse_ready=false
	boost_active=not iron.active and not as_daily and voyage.run.is_empty() and bool(keep.get("next_boost",false))
	if boost_active:
		keep.erase("next_boost")
		_save()
	growth.drop("daily:")
	growth.drop("rift:")
	if daily_mode:
		var rule:Dictionary=DAILY_RULES[_today_wd()]
		growth.put("daily:rule",rule.mods)
		run_n=1
		plan={"name":"今日挑戰","boss":"持燈長" if rule.get("who","")=="warden" else "蒼月石鬼","rooms":[{"room":rule.room,"open":"clear","waves":[{"hound":8,"at":"home"},{"puppet":1,"hound":10,"at":"rush"},{"puppet":1,"crow":2,"at":"lead"}],"cards":true}],"final":{"room":rule.boss,"loot":"leg_01","who":rule.get("who","oni"),"dark":rule.get("dark",false)}}
		time_full=240.0
	else:
		if not voyage.run.is_empty():
			_plan(int(voyage.run.stage))
			voyage.begin(self)
		elif iron.active or _query("run")=="":_plan(next_stage())
		elif _query("run")=="3":_plan(3)
		time_full=240.0
	r25.resume()
	trail.start(self)
	camp.begin(self)
	if daily_mode:outing.prepare(self)
	else:outing.trip={}
	hero.fresh()
	perks.fresh()
	seals=0
	fresh_tip.clear()
	time_used=0
	first.begin(self)
	kills=0
	fervor.reset()
	fallen=0
	paid_win=false
	fall_wait=0
	rise_pending=false
	run_gold=0
	run_sand=0
	ad_revived=false
	ad_doubled=false
	said.clear()
	growth.drop("card:")
	_spell_rank()
	step_i=0
	if not daily_mode and not intro.running and FileAccess.file_exists("res://r21/stages/%02d.json"%run_n):
		go(_enter_field.bind({}))
		return
	if room.warmup.target!=str(plan.rooms[0].room) or daily_mode:
		room.prefetch(plan,0,FOE.book,not daily_mode and (run_n>3 or home_lamp>=run_n or points.level>=100 or keep.has("from_old")))
	go(_enter.bind(0))

func _enter(i:int) -> void:
	_prepare_magic()
	hero.auto=true
	if intro.running:
		intro.enter(self)
		return
	trail.depart(self,i)
	if i==0 or mode=="":energy.begin(self)
	step_i=i
	if i<plan.rooms.size():
		var d:Dictionary=plan.rooms[i]
		_load(d.room,d.get("back",false),d.get("look",{}))
		mode="room"
		var first_visit:bool=run_n<=3 and home_lamp<run_n and points.level<100 and not keep.has("from_old")
		waves=d.waves if daily_mode or first_visit else r11.enter(run_n,int(d.get("source_index",i)),d,FOE.book)
		outing.mount(self,i)
		if outing.field:waves=outing.mix(i,waves)
		wave_n=0
		bell_hp=6 if d.open=="bell" else 0
		_wave()
		effects.enter_room()
		room.prefetch(plan,i+1,FOE.book,r11.active)
		if d.open=="guard":_light_seal()
		if d.open=="bell":hero.things=[Vector2(room.meta.bell[0],room.meta.bell[1])]
		if d.open=="cold":
			for k in room.fires.size():room.set_fire(k,"cold")
			hero.things=room.fires.duplicate()
		if d.open=="flame":room.set_fire(int(d.to),"out")
		E.place.emit(d.room,"explore")
		if i==0:
			if run_n<=3:
				if run_n!=1 or not book14.state.story.read.get("opening",false):say(["open","open2","open3"][run_n-1])
			else:ui.say(str(plan.name),str(plan.get("desc","踏入裂隙，淨化前方的封印石。")),4.2)
		if i==0 and keep.has("from_old") and not keep.has("back"):      # 老隊長回來的第一戰：進場先放一次
			keep.back=1
			after(1.0,func():
				say("back",false)
				hero.cool.skill=0.0
				demo14=true
				if not cast_skill(1,Vector2(0,1)) or not spells:demo14=false)
	else:
		_load(plan.final.room)
		_spawn_boss()
	energy.enter(self)
	trail.arrive(self)
	if trail.active and not trail.restoring:trail.timer=2.8

func _enter_field(s:Dictionary) -> void:
	_prepare_magic()
	hero.auto=true
	step_i=0
	mode="room"
	_load("r23",false,s)
	journey.field()
	waves=[]
	wave_n=1
	bell_hp=0
	energy.begin(self)
	energy.goal=room.goal
	if s.is_empty() and not trail.restoring:
		_stage_gate_guards()
	energy.enter(self)
	effects.enter_room()
	E.place.emit(room.id,"explore")
	_camera(0)
	cam.position=_eye()
	if trail.active and not trail.restoring:trail.timer=2.8

func _stage_gate_guards() -> void:
	if not is_instance_valid(trail.field) or plan.final.get("mechanic","") not in ["veil_lance","clockwork_all","summon_guards"]:return
	var map:Node2D=room.map
	var center:Vector2=room.door_at()
	var threshold:Vector2=Vector2(map.route.boss_gate[0],map.route.boss_gate[1])
	var retreat:=threshold.direction_to(center)
	var occupied:=PackedVector2Array([center])
	for side in 2:
		for i in 3:
			var unit:String=["hound","r9_m06_scorpion","r9_m07_moth"][i]
			var rank:Vector2=retreat.orthogonal()*(1. if side==0 else -1.)
			var slot:=Vector2.INF
			for span in [6.,4.2,8.,2.4]:
				var at:Vector2=center+rank*span+retreat*(1.+float(i)*2.1)
				if map._slot_free(at,occupied) and map.nav._hit(center,at-center,.5).x>=1.:
					slot=at
					break
			if not slot.is_finite():continue
			occupied.append(slot)
			var spec:={"unit":unit,"rank":"normal","group":6300+side,"title":"","ids":[],"guard63":side}
			coming.append([unit,slot,"home",clock,-1,spec])

func _call_gate_guards() -> void:
	if not boss or not boss.alive:return
	for idx in 2:
		var fraction:=.65 if idx==0 else .35
		if boss_summoned[idx] or boss.hp>=boss.hp_max*fraction:continue
		boss_summoned[idx]=true
		for f in foes:
			if f.alive and int(f.get_meta("guard63",-1))==idx:
				f.set_meta("awake",true)
				f.set_meta("wait",clock+.4)
				f.rest=maxf(f.rest,.5)
				fx.slam(f.spot,1.2)

func _field_boss() -> void:
	if boss or not is_instance_valid(trail.field):return
	_spawn_boss()
	trail.restore_boss(self)
	energy.boss_at=boss.spot

func _spawn_boss() -> void:
	if eclipse_ready and not daily_mode and run_n==3 and plan.final.has("eclipse"):
		plan=plan.duplicate(true)
		plan.final.merge(plan.final.eclipse,true)
		plan.boss=plan.final.boss_name
	mode="boss"
	moon_out=-14.1
	var body:String=plan.final.get("who","oni")
	var guardian:Dictionary=plan.final.get("guardian",{})
	Ears.prepare_boss(str(guardian.folder).get_file() if not guardian.is_empty() else body)
	if not guardian.is_empty():
		boss=preload("res://scripts/actors/guardian.gd").new()
		boss.kind=body
		boss.profile=guardian
		boss.iron_mode=iron.active
		boss.extra_tell=maxf(0.0,growth.val("boss.early",0))
		boss.cancel_warning.connect(fx.cancel_boss_warning)
		boss.impact_only.connect(fx.slam)
	elif body in ["oni","warden"]:
		boss=(WARDEN if body=="warden" else BOSS).new()
	else:
		boss=preload("res://scripts/actors/sanctum_boss.gd").new()
		boss.style=body
	if body=="warden":
		# 只接目前守燈首領的熄燈事件，打碎場景銅鐘不算。
		boss.lamp_snuffed.connect(wardrobe.track_hidden.bind("lamps_snuffed",1))
	room.stage.add_child(boss)
	var legacy_warden:bool=boss.kind=="warden" and room.id!="throne_boss"
	boss.setup(room,Vector2(0,.9) if legacy_warden and not is_instance_valid(trail.field) else Vector2(room.meta.boss[0],room.meta.boss[1]))
	var rt_hp:=float(plan.final.get("hp_mult",1.0)) if not daily_mode else 1.25
	boss.hp_max*=(1.4 if iron.active else 1.0)*maxf(1.0,growth.val("atk1.power",1.0)*.45)*rt_hp
	boss.hp=boss.hp_max
	var bt:Array=plan.final.get("tint",[])
	if guardian.is_empty() and bt.size()==3 and boss.look and boss.look.body:boss.look.body.self_modulate=Color(bt[0],bt[1],bt[2])
	hero.boss_hit=(maxf(1.0,growth.val("hp",100.0)/100.0*.35))*(1.0 if not daily_mode else 1.15)
	boss.crack.connect(fx.crack if guardian.is_empty() else fx.boss_warning)
	boss.smash.connect(_smash)
	boss.stomp.connect(func(at:Vector2):
		fx.puff(at,Vector2.ZERO,4,1.3)
		kick=Vector2(0,5)
		AudioDirector.play("oni_slam",-13.0))
	boss.ram.connect(_ram)
	foes.append(boss)
	tale14.encounter(str(guardian.folder).get_file() if not guardian.is_empty() else body)
	E.place.emit(plan.final.room,"explore")
	if not guardian.is_empty():
		ui.say(plan.final.boss_name,plan.final.get("hint","避開地上的裂紋。"),2.0)
	elif body in ["oni","warden"]:say("boss" if body=="oni" else "warden")
	else:ui.say(plan.final.boss_name,plan.final.hint,3.2)

func _wave() -> void:
	var w:Dictionary=waves[wave_n]
	if not daily_mode and not force.has("crowd") and not outing.field:
		w=fervor.reinforce(w,run_n==1 and step_i==0 and wave_n==0 and home_lamp==0)
	wave_n+=1
	var hush:bool=fade<.05 or w.at=="home"      # 換場時一次放好；打到一半進來的，一格只生一隻，手機才不會卡一下
	var at:Array=room.meta.spawns[w.at].duplicate()
	if w.at!="home" or room.back:at=at.filter(func(p):return Vector2(p[0],p[1]).distance_to(hero.spot)>3.6)
	if at.is_empty():at=room.meta.spawns[w.at]
	var line:Array=[]
	for k in ["heap","bearer","puppet","crab","crow","hound","r9_m06_scorpion","r9_m07_moth","r9_m08_lizard","r9_m09_ballista","r9_m10_viper","r9_m11_owl","r9_e01_mantis","r9_e02_rhino","r9_e03_monk"] + r11.extra_ids:
		for q in int(w.get(k,0))*(int(_query("many")) if k=="hound" and _query("many")!="" else 1):
			line.append(k)
	var n:=0
	for k in fervor.formation(line,run_n):
		var p:Array=at[n%at.size()]
		var one:=[k,room.keep_inside(Vector2(p[0],p[1])+Vector2.from_angle(n*2.4)*(.0 if n<at.size() else .9),.4),w.at,clock+.14*n if w.at!="home" else 0.0]
		n+=1
		if hush and (w.at!="home" or n<=1):_spawn(one)
		else:coming.append(one)
	if w.at!="home":E.place.emit(room.id,"battle")

var coming:Array=[]
const ELITE_MARKS:={
	"r9_e01_mantis":"blink","r9_e02_rhino":"rage","r9_e03_monk":"storm",
	"r11_m01":"shield","r11_m03":"split","r11_m04":"leech","r11_m07":"rage",
	"r11_m08":"blink","r11_m09":"link","r11_m12":"lava","r11_m13":"frost",
	"r11_m14":"storm","r11_m19":"veil","r11_m22":"mirror","r11_m25":"poison"
}

func _spawn(q:Array) -> void:
	var spawn_begin:=Time.get_ticks_usec()
	var k:String=q[0]
	var f:=FOE.new()
	room.stage.add_child(f)
	f.scale_hp=(float(_query("hound_hp"))/float(_foe("hound").hp) if k=="hound" and _query("hound_hp")!="" else 1.0)*(1.0+maxi(0,run_n-3)*.14 if not daily_mode else 1.0)
	if r11.active and q[2]!="field":f.roster_patch=r11.configure
	if not daily_mode and camp.serial>0:f.tier_patch=camp.enemy
	if iron.active:
		f.scale_hp*=1.4
		f.shrine_speed=1.12+minf(.18,(run_n-1)*.02)
	voyage.configure(f)
	if is_instance_valid(trail.field):
		f.roster_patch=packs24.configure.bind(q[5] if q.size()>5 and q[5] is Dictionary else {})
	f.setup(room,q[1],k)
	if is_instance_valid(trail.field):
		f.look.size_k*=1.08
		f.look.tone*=1.13
	if q.size()>4 and q[4]>=0:
		f.set_meta("point23",q[4])
		var n:Dictionary=room.map.route.nodes[q[4]]
		if n.kind=="mini" and f.get_meta("r24_rank","rare")=="rare":
			f.hp_max*=2.25
			f.hp=f.hp_max
			f.look.gild=.68
		elif n.has("slots"):
			f.hp_max*=.48
			f.hp=f.hp_max
	Ears.prepare_foe(k,str(f.data.art))
	if r11.active and ELITE_MARKS.has(k) and not foes.any(func(other):return other.alive and other.kind==k):
		var peer:Node2D=null
		if ELITE_MARKS[k]=="link":
			for other in foes:
				if other.alive and (not peer or other.spot.distance_squared_to(f.spot)<peer.spot.distance_squared_to(f.spot)):peer=other
		f.equip_affix(ELITE_MARKS[k],peer)
	if wave_n==1:
		f.hp*=growth.val("foe.hp",1.0)
		f.hp_max=f.hp
	f.set_meta("awake",q[2]!="home")
	f.set_meta("wait",q[3])      # 一隻接一隻衝進來，不是一整排
	foes.append(f)
	packs24.activate(self,f)
	if f.has_meta("spec23") and f.get_meta("spec23").has("guard63"):
		var squad:=clampi(int(f.get_meta("spec23").guard63),0,1)
		f.set_meta("guard63",squad)
		f.set_meta("awake",boss_summoned[squad] or f.hp<f.hp_max)
	if q.size()>5 and q[5] is Dictionary and q[5].has("rest_hp"):
		var saved:Variant=q[5].rest_hp
		if saved is Array and saved.size()==2 and (saved[0] is int or saved[0] is float) and (saved[1] is int or saved[1] is float):
			f.hp_max=clampf(float(saved[1]),1.,9999999.)
			f.hp=clampf(float(saved[0]),.01,f.hp_max)
		q[5].erase("rest_hp")
	var seen14:String=str(f.data.get("art","")).get_file()
	tale14.encounter(seen14 if seen14.begins_with("r4_m") else k)
	if is_instance_valid(trail.field):room.placed63(f)
	room.record_spawn(Time.get_ticks_usec()-spawn_begin)

func _foe(k:String) -> Dictionary:
	return FOE.book[k] if FOE.book.has(k) else JSON.parse_string(FileAccess.get_file_as_string("res://data/foes.json"))[k]

func alive() -> int:
	return foes.filter(func(f):return f.alive and not f.has_meta("r13_source")).size()+coming.size()

func _light_seal() -> void:
	if seal_on:return
	seal_on=true
	room.light_seal(true)
	E.seal_lit.emit(seal_spot())

func seal_spot() -> Vector2:
	return Vector2(room.meta.seal[0],room.meta.seal[1])

func _flow(dt:float) -> void:
	if is_instance_valid(trail.field):time_used+=dt
	else:energy.advance(self,dt)

var carrying:=0
func _flame(d:Dictionary,dt:float) -> void:
	var from:Vector2=room.fires[int(d.from)]
	var to:Vector2=room.fires[int(d.to)]
	if carrying<=0:
		if hero.spot.distance_to(from)<1.5:
			carrying=3
			fx.slam(hero.spot,1.6)
			E.ui.emit("card_pick")
			say("fire",false)
			for f in foes:f.set_meta("awake",true)
			if wave_n<waves.size():_wave()
	else:
		breath+=dt
		if wave_n<waves.size() and (breath>7.0 or alive()<=2) and breath>1.5:
			breath=0
			_wave()
		if hero.spot.distance_to(to)<2.1:
			room.set_fire(int(d.to),"warm")
			fx.slam(to,2.2)
			carrying=0
			seal_t=1.0

func _scorch() -> void:
	if is_instance_valid(trail.field):
		for k in room.tasks.keys():room._task(k,room.tasks[k].act("hurt",wardrobe.purse))      # 帶著火挨打
	if carrying<=0:return
	carrying-=1
	if carrying==0:say("fire_out",false)

func _sealed(d:Dictionary) -> void:
	if hero.dead() or done_room:return
	done_room=true
	seals+=1
	_record14("seal")
	_record14("rooms")
	hero.hp=minf(hero.hp_max,hero.hp+hero.hp_max*growth.val("seal.heal",.35)+growth.val("seal.flat",0))
	coming.clear()
	for f in foes:
		if f.alive and not f.has_meta("r13_source"):f.hurt(9999,seal_spot(),2)
	E.sealed.emit(seal_spot())
	effects.fire("seal")
	E.place.emit(room.id,"explore")
	owed=d.has("loot") or d.get("cards",false)
	if not owed:after(.6,_open)
	if d.has("loot"):after(.7,func():_drop(d.loot,seal_spot()+Vector2(1.6,-1.2)))
	elif d.get("cards",false):after(1.0,_offer)

func _open_spot(from:Vector2,toward:Vector2) -> Vector2:
	var d:=toward.normalized() if toward.length()>.1 else Vector2.DOWN
	for far in [2.6,3.4]:
		for k in [0,1,-1,2,-2,3,-3,4]:
			var p:Vector2=room.keep_inside(from+d.rotated(k*.7)*far,.6)
			if p.distance_to(from)>2.0 and not room.blocked(p,.9):return p
	return room.keep_inside(from+d*2.6,.6)

func _open() -> void:
	owed=false
	if is_instance_valid(trail.field):return
	if not room.shut:return
	room.open_door()
	E.door_opened.emit(room.door_at())

func _drop(_legacy:String,at:Vector2) -> void:
	r24.room_reward(self,at)

func _scatter(at:Vector2) -> void:
	var r:=dice.randf()
	var what:="scroll" if r<.12 else "sand" if r<.34 else "gold"
	var n:=Sprite2D.new()
	var art_name:String=str(drops_book.get(what,{}).get("art","coin"))
	var tex_path:="res://art/ui/%s.png"%art_name
	n.texture=load(tex_path if ResourceLoader.exists(tex_path) else "res://art/ui/sand.png")
	if what=="scroll":n.modulate=Color(.76,.92,1.0)
	n.z_index=1
	room.stage.add_child(n)
	var mult:=(1.0+(run_n-1)*.18) if not daily_mode else 1.25
	var amt:=1 if what=="scroll" else int(round(dice.randi_range(4,9)*mult)) if what=="gold" else maxi(1,int(round((2 if daily_mode and _today_wd()==6 else 1)*mult)))
	if iron.active and what in ["gold","sand"]:amt=ceili(amt*1.5)
	drops.append({"n":n,"what":what,"p":at,"z":.6,"vz":3.2,"v":Vector2.from_angle(dice.randf()*TAU)*dice.randf_range(.6,1.8),"t":0.0,"amount":amt})

func _collect(dt:float) -> void:
	for i in range(drops.size()-1,-1,-1):
		var q:Dictionary=drops[i]
		q.t+=dt
		q.vz-=12*dt
		q.z=maxf(.12,q.z+q.vz*dt)
		var g:Vector2=hero.spot-q.p
		if q.t>.6 and (g.length()<growth.val("pickup",2.6)*(outing.buffs.pickup if outing.field else 1.0) or q.has("pet") or done_room or has_meta("pull_all") and get_meta("pull_all")>effects.clock):q.p+=g.normalized()*minf(g.length(),dt*(5+q.t*7))
		else:q.p=room.keep_inside(q.p+q.v*dt*maxf(0,1-q.t*1.6),.2)
		q.n.position=room.to_px(q.p,q.z)
		q.n.scale=Vector2.ONE*room.metre(q.p)*.34/96.0
		if q.t>.6 and g.length()<.5:
			if q.what=="gold" and outing.field:q.amount=int(q.amount*outing.buffs.gold)
			wardrobe.purse[q.what]+=q.amount
			if q.what=="gold":run_gold+=int(q.amount)
			elif q.what=="sand":run_sand+=int(q.amount)
			if not has_meta("pull_all") or get_meta("pull_all")<effects.clock:effects.fire("pickup")
			if not first.quiet(self) and int(told.get(q.what,0))<1 and run_n==1 and not q.what in fresh_tip:      # 說明只在第一次撿到時說一次
				told[q.what]=int(told.get(q.what,0))+1
				fresh_tip.append(q.what)      # 一趟只說一次
				ui.tip(drops_book[q.what].art,drops_book[q.what].use)
			E.ui.emit("coin")
			q.n.queue_free()
			drops.remove_at(i)

func _offer() -> void:
	if hero.dead() or ui.page=="result":return
	var all:=cards.keys()
	var ids:=[]
	var k:=dice.randi()
	for i in all.size():
		var id:String=all[(k+i*2)%all.size()]
		if growth.has("card:"+id) or id in ids:continue
		if ids.size()==2 and cards[ids[0]].move==cards[id].move and cards[ids[1]].move==cards[id].move:continue
		ids.append(id)
		if ids.size()==3:break
	ui.open("cards",{"ids":ids,"book":cards})
	E.ui.emit("ui_open")

func _continue64(resume:bool) -> void:
	var action:="checkpoint64" if resume else "campaign64"
	if ui.page!="result" or shelf.get("id","")!=action or next.is_valid() or ad_on:return
	if daily_mode or iron.active or save_locked or cloud.busy:
		ui.tip("gem_on","進度處理中，請稍後再試。",true)
		return
	if resume:
		if not hero.dead() or not keep.has("return21"):return
	elif not paid_win or not voyage.run.is_empty() or run_n>=10 or keep.has("return21"):
		return
	if not _save():
		ui.tip("gem_on","還沒存好，先別離開。",true)
		return
	ui.clear_page()
	trail.active=false
	if resume:
		go(func():
			village(false)
			trail.press(self,"r21_return")
			if next.is_valid():ui.clear_page())
	else:
		first.home(self)
		start(false)

func _press(id:String) -> void:
	if ui.page=="set" and id=="pick_locale67":
		ui.open("locale67")
		return
	if ui.page=="locale67":
		if id.begins_with("locale67:"):
			if L67.apply_language(id.get_slice(":",1),true):_set_page()
		elif id in ["close","locale_back"]:_set_page()
		return
	if ui.page=="result" and next.is_valid():return
	if id in ["checkpoint64","campaign64"]:
		_continue64(id=="checkpoint64")
		return
	if journey.press(id):return
	if voyage.press(self,id):return
	if iron.press(self,id):return
	if camp.active() or r25.is_open() or r25.press(id):return
	if id in ["r23_alt","r23_third"] and is_instance_valid(trail.field):
		room.interact(1 if id=="r23_alt" else 2)
		return
	if intro.press(self,id) or fire.press(self,id) or trail.press(self,id):return
	if save_locked and (id=="id_all" or id.begins_with("id_one:") or id.begins_with("codex_ex:") or id.begins_with("transmog:")):
		shelf.note="請先復原存檔，再鑑定或兌換。"
		ui.open(ui.page,shelf)
		return
	if id.begins_with("equip:"):
		_equip_skill(int(id.get_slice(":",1)),id.get_slice(":",2))
		return
	if id.begins_with("camp:"):
		camp.open(self,id.substr(5))
		return
	if id in ["home","again"] and camp.defeat_pending and not keep.has("return21"):
		_daily_progress("kills",kills)
		camp.lose(self)
		_save()
	match id:
		"policy","support","report_ad":ui.front.open_link(id)
		"first_wear":first.wear(self)
		"damage61":
			var before:bool=show_damage()
			keep.damage61=not before
			if not _save():
				keep.damage61=before
				_set_page()
				ui.put(ui.word("沒存好，請再試一次",ui.sheet,19,ui.sans,ui.GOLD),ui.view*.5+Vector2(-96,-202))
			else:_set_page()
		"hints26":
			var opt:=preload("res://r26/gates.gd").preferences(keep)
			opt.set_mode({"少":"關","關":"多","多":"少"}[opt.mode()])
			_save()
			_set_page()
		"loadout":_loadout_open()
		"loadout_back":_loadout_close()
		"attack":
			if mode in ["room","boss"] and ui.page in ["","loot"] and not won:
				hero.attack(hero.aim(flip(ui.stick)))
		"skill","spell2","spell3","spell4","spell5":
			var slot := 1 if id=="skill" else int(id.right(1))
			if not cast_skill(slot,flip(ui.stick)):
				E.ui.emit("ui_no")
				if spells and in_combat() and not hero.dead():
					var left := float(spells.cooldown.get(slot,0.0))
					ui.tip("icon_spin","再等 %.1f 秒。"%(ceilf(left*10.)*.1) if left>0 else "等動作結束再按。")
		"dodge":
			if not hero.dodge(flip(ui.stick)):
				E.ui.emit("ui_no")
				if not hero.dead():
					var why:="閃避中，落地後再按。" if hero.act=="dodge" and hero.busy() else "閃避還要 %.1f 秒。"%(ceilf(hero.cool.dodge*10.0)*0.1)
					ui.tip("icon_roll",why)
		"pause":_open_pause(false)
		"pause_leave":_open_pause(true)
		"r24_odds":r24.rates(self)
		"r24_pick","r24_filter":r24.press(self,id)
		"pause_back":_open_pause(false)
		"resume":ui.clear_page()
		"prepare_u1":
			if ui.page!="result" or not hero.dead() or iron.active:return
			if camp.defeat_pending and not keep.has("return21"):
				_daily_progress("kills",kills)
				camp.lose(self)
				camp.defeat_pending=false
			if not _save():
				ui.tip("gem_on","還沒存好，請再試一次。",true)
				return
			trail.active=false
			go(func():
				village(false)
				_press("growth" if points.unused()>0 else "gear"))
		"home":
			ui.clear_page()
			if trail.active and is_instance_valid(trail.field) and not hero.dead() and not won:
				fire.press(self,"r23_portal")
				return
			if not _save():
				_open_pause()
				ui.tip("gem_on","還沒存好，請先確認儲存空間。")
				return
			trail.active=false
			go(village.bind(false))
		"help_from_set":_open_help("set",0)
		"help_from_pause":_open_help("pause",0)
		"help_from_welcome":_open_help("welcome",1)
		"help_next":_open_help(str(shelf.get("from","set")),int(shelf.get("leaf",0))+1)
		"help_back":
			var f:String=str(shelf.get("from","set"))
			if f=="pause":_open_pause(false)
			elif f=="welcome" and news.size():
				shelf={"news":news,"wardrobe":wardrobe,"leaf":0}
				ui.open("welcome",shelf)
			else:
				shelf={}
				_set_page()
		"stage":_open_stage()
		"expeditions":voyage.open(self)
		"ad_boost":_offer_next_boost()
		"rift_less","rift_more":
			camp.adjust(self,1 if id=="rift_more" else -1)
		"go_daily":
			if feature_open(4):start(true)
		"go_next":go(village.bind(true))
		"hunt_set","next_tier":
			if ui.page=="result" and shelf.get("endgame",false) and not next.is_valid():
				go(_after_ten.bind(id))
		"copy_daily":
			var txt:=str(shelf.get("share",""))
			if txt!="":DisplayServer.clipboard_set(txt)
			shelf.note="已複製成績文字，可以直接貼給朋友"
			ui.open("result",shelf)
		"ad_double":
			var bonus:=maxi(200,run_gold)
			var got:=[false]
			ads.show("result_double",func():
				if not got[0] and not ad_doubled:
					got[0]=true
					ad_doubled=true
					_daily_sync()
					keep.dgoals.ad_double=int(keep.dgoals.get("ad_double",0))+1
					wardrobe.purse.gold+=bonus
					_save(),
			func():
				if got[0]:
					shelf.ad_double=0
					shelf.note="已領取額外 %d 金幣"%bonus
					ui.open("result",shelf)
				else:
					shelf.note="這次沒有看完，次數沒有扣"
					ui.open("result",shelf))
		"ad_revive":
			var got:=[false]
			ads.show("battle_revive",func():
				if not got[0] and not ad_revived:
					got[0]=true
					camp.defeat_pending=false
					ad_revived=true,
			func():
				if got[0]:
					ui.clear_page()
					if has_meta("down"):remove_meta("down")
					hero.rise()
					trail.active=true
					trail.interrupt(self)
					fx.slam(hero.spot,2.4)
				else:
					shelf.note="這次沒有看完，次數沒有扣"
					ui.open("result",shelf))
		"welcome_more":
			shelf.leaf=int(shelf.leaf)+1
			ui.open("welcome",shelf)
		"back":go(village.bind(not daily_mode))
		"again":
			go(village.bind(false))
		"go":start(false)
		"gear","legacy_hand":
			if not wardrobe.reid_pending.is_empty():
				_show_reroll()
				return
			shelf={"wardrobe":wardrobe}
			if id=="legacy_hand":shelf.merge({"slot":"mainhand","pick":wardrobe.worn.get("mainhand","")})
			ui.open("gear",shelf)
		"town":_open_town()
		"codex":
			_open_codex("sets")
		"camera_less","camera_more":
			camera_step=clampi(camera_step+(1 if id=="camera_more" else -1),0,2)
			keep.camera=camera_step
			if not _save():ui.tip("gem_on","鏡頭設定尚未儲存。")
			if ui.page=="pause":_open_pause()
			else:_set_page()
		"vfx_less":
			keep.vfx_bright=clampf(_vfx_bright()-0.35,0.45,1.15)
			_sync_ability_visuals()
			_save()
			_set_page()
		"vfx_more":
			keep.vfx_bright=clampf(_vfx_bright()+0.35,0.45,1.15)
			_sync_ability_visuals()
			_save()
			_set_page()
		"id_all":
			var res:Dictionary=wardrobe.identify_all(mode=="village")
			if res.get("ok",false):
				var best:Dictionary=res.items[0]
				for found in res.items:
					if ui.prizes.priority(found)>ui.prizes.priority(best):
						best=found
				best.total=res.count
				best.top_count=res.top_n
				_open_ritual(best)
			else:
				_shelf({"note":"沒有可鑑定的裝備，或鑑定卷不足"})
		"ritual_ok":
			if mode=="village":_shelf({"pick":str(shelf.get("pick","")),"card":""})
			else:
				var rk:String=str(shelf.get("pick",""))
				if rk!="" and wardrobe.can_wear(rk) and wardrobe.versus(rk)>0:
					wardrobe.wear(rk,hero.look)
					if not _save():ui.tip("ic_gear","換裝尚未存檔，請確認可用空間。")
				ui.clear_page()
		"reid_old":
			var r:Dictionary=wardrobe.reidentify_pick(false)
			_shelf({"pick":str(r.get("key",shelf.get("pick",""))),"note":"已保留原本詞條"})
		"reid_new":
			var r:Dictionary=wardrobe.reidentify_pick(true)
			E.ui.emit("card_pick")
			_shelf({"pick":str(r.get("key",shelf.get("pick",""))),"note":"已套用新鑑定詞條！"})
		"set":
			shelf={}
			_set_page()
		"cloud_start":cloud.start()
		"cloud_now":cloud.upload(cloud.revision if cloud.conflict and shelf.get("sure","")=="up" else -1) if cloud.revision>=0 else cloud.check()
		"cloud_mine","cloud_theirs":      # 蓋掉之前再問一次
			shelf.sure="up" if id=="cloud_mine" else "down"
			_set_page()
		"cloud_yes":
			var w:String=shelf.get("sure","")
			shelf.sure=""
			if w=="up":cloud.upload(cloud.revision)
			elif w=="down":cloud.download()
			elif w=="erase":cloud.erase()
		"cloud_no":
			shelf.sure=""
			shelf.typing=false
			_set_page()
		"cloud_auto":cloud.set_auto(not cloud.info.get("auto",false))
		"cloud_code":cloud.make_code()
		"cloud_erase":
			shelf.sure="erase"
			_set_page()
		"cloud_undo":cloud.undo()
		"cloud_type":
			shelf.typing=true
			_set_page()
		"cloud_use":cloud.use_code(ui.typed())
		"music_less","music_more","sound_less","sound_more":
			var v:Dictionary=keep.get("loud",{"music":8,"sound":8}).duplicate()
			var k:=id.get_slice("_",0)
			v[k]=clampi(int(v[k])+(1 if id.ends_with("more") else -1),0,10)
			keep.loud=v
			_loud()
			_save()
			if ui.page=="pause":_open_pause(bool(shelf.get("confirm",false)))
			else:_set_page()
		"mates":
			shelf={}
			_mates()
		"tab:pet","tab:small","tab:look":_mates(id.get_slice(":",1))
		"summon":
			if not summon_open():return
			shelf={}
			_altar()
		"rates:lamp","rates:moon","rates:":
			shelf.rates=id.get_slice(":",1)
			_altar()
		"lamp1":_draw_from("lamp",1)
		"lamp10":_draw_from("lamp",10)
		"moon1":_draw_from("moon",1)
		"again_draw":_draw_from(shelf.altar,shelf.got.size())
		"skip":_landed()
		"buy_ticket":
			var yes:bool=summon.buy()
			_save()
			E.ui.emit("coin" if yes else "ui_no")
			_altar("買了一張" if yes else "金幣不夠" if summon.bought<int(summon.book.buy_a_day) else "今天買滿了")
		"watch":
			var got:=[false]
			ads.show("summon_moon",func():
				if not got[0] and summon.ad_done():
					got[0]=true
					_save(),      # 看完馬上入帳存檔，這時廣告還蓋著
			func():
				if got[0]:_draw_from("moon",1)
				else:_altar("這次沒有看完，次數沒有扣"))
		"ad_cancel":ads.cancel()
		"ad_privacy":ads.node.open_privacy_options(func():_set_page())
		"growth":
			shelf={"points":points,"style":0}
			ui.open("growth",shelf)
		"regrow":
			points.reset()
			_grow({"note":"全部退回來了，重新配"})
		"style":_grow({"style":(int(shelf.get("style",0))+1)%points.book.styles.size()})
		"take":
			var st:Dictionary=points.book.styles[int(shelf.get("style",0))]
			points.take(st)
			_show(st.main)
			_grow({"note":"照%s流配好了"%st.name})
		"fit","junk","upgrade","forge","nocard":_shelf({"card":"" if id=="nocard" else id,"fleaf":0})
		"undress":
			wardrobe.undress(hero.look)
			E.ui.emit("ui_tap")
			_shelf({"note":"換回原本那套了"})
		"restore":
			var before:int=wardrobe.owned.size()
			var restored:bool=wardrobe.undo()
			_shelf({"note":"已買回 %d 件裝備"%(wardrobe.owned.size()-before) if restored else "金幣或鍛砂不夠，暫時無法買回"})
		"close":
			_restore_codex_preview()
			ui.open("home")
			if gift_now.size():after(.4,_show_gift)
		"wear_got":
			wardrobe.wear(shelf.got[0].id,hero.look)
			_save()
			E.worn.emit(shelf.got[0].id)
			hero.attack(Vector2(-.30,-1))
			after(.9,_altar)
		"wear":
			if bool(loot.get("unid",false)):
				var key:=wardrobe.gain(loot.id,true)
				var res:Dictionary=wardrobe.identify(key,false)
				if res.get("ok",false):
					_loot_done()
					_open_ritual(res)
				else:
					_loot_done()
					ui.tip("gem_on","已收入背包（未鑑定），回村免費鑑定")
			else:
				_wear(loot.id)
		"later":
			wardrobe.gain(loot.id,bool(loot.get("unid",false)))
			_loot_done()
		_:
			var arg:=id.get_slice(":",1)
			if id.begins_with("plus:"):
				var had:int=points.got(arg).size()
				if points.add(arg,maxi(1,int(shelf.get("fast",1)))):
					E.ui.emit("ui_tap")
					if points.got(arg).size()>had:_show(arg)
					_grow({"note":"拿到：%s"%points.got(arg)[-1].text if points.got(arg).size()>had else ""})
			elif id.begins_with("item:"):_shelf({"pick":arg})
			elif id.begins_with("legend_story:"):_shelf({"story_of":"" if shelf.get("story_of","")==arg else arg})
			elif id.begins_with("info:"):_shelf({"pick":arg,"card":"info","story_of":""})
			elif id.begins_with("slot:"):_shelf({"slot":"" if shelf.get("slot","")==arg else arg,"leaf":0,"pick":wardrobe.worn.get(arg,shelf.get("pick",""))})
			elif id.begins_with("leaf:"):_shelf({"leaf":int(arg)})
			elif id.begins_with("taste:"):_shelf({"taste":arg})
			elif id.begins_with("lock:"):
				if wardrobe.locked.has(arg):wardrobe.locked.erase(arg)
				else:wardrobe.locked[arg]=true
				_shelf({})
			elif id.begins_with("dress:"):
				var list:Array=wardrobe.plan(arg)
				wardrobe.dress(arg,hero.look)
				E.worn.emit("")
				_shelf({"card":"","note":"換了 %d 件：%s"%[list.size(),"、".join(list.slice(0,3).map(func(q):return wardrobe.items[q.to].name))+("…" if list.size()>3 else "")]})
			elif id.begins_with("sell:"):
				var r:Dictionary=wardrobe.clear(wardrobe.junk(),arg)
				E.ui.emit("coin")
				_shelf({"card":"","leaf":0,"note":"清掉 %d 件，拿到 %d %s。後悔可以全部買回來"%[r.count,r.got,"金幣" if arg=="gold" else "鍛砂"]})
			elif id.begins_with("pet:"):
				mates.out=arg
				_call_pet()
				_save()
				E.worn.emit("")
				_mates()
			elif id.begins_with("coat:") or id.begins_with("dye:"):
				if id.begins_with("dye:"):mates.dye=int(arg)
				else:
					mates.coat=arg
					mates.dye=0
				_dress()
				_save()
				E.worn.emit("")
				_mates()
			elif id.begins_with("lk:"):
				mates.on[arg]=int(id.get_slice(":",2))
				_dress()
				_save()
				E.worn.emit("")
				_mates()
			elif id.begins_with("put:"):
				wardrobe.wear(arg,hero.look)
				E.worn.emit(arg)
				_shelf({"pick":arg})
			elif id.begins_with("up:"):
				var r:Dictionary=wardrobe.upgrade(arg)
				E.ui.emit("card_pick" if r.ok else "ui_no")
				_shelf({"pick":arg,"card":"upgrade" if r.ok and not wardrobe.upgrade_cost(arg).is_empty() else "","note":"強化成功！目前 +%d（物等 %d）"%[r.plus,r.level] if r.ok else str(r.why)})
			elif id.begins_with("craft:"):
				var r:Dictionary=wardrobe.craft(arg)
				E.ui.emit("card_pick" if r.ok else "ui_no")
				_shelf({"card":"forge" if not r.ok else "","pick":arg if r.ok else shelf.get("pick",""),"note":"打造完成：%s"%wardrobe.items[arg].name if r.ok else str(r.why)})
			elif id.begins_with("fleaf:"):_shelf({"card":"forge","fleaf":int(arg)})
			elif id.begins_with("hunt:") and ui.page=="hunt" and wardrobe.sets_data.sets.has(arg):
				var suit:Dictionary=wardrobe.sets_data.sets[arg]
				chosen_run=int(suit.stages[0])
				keep.pick_run=chosen_run
				if not _save():ui.tip("gem_on","選關未儲存，請再試一次。")
				_open_stage("追尋%s，已選第 %d 關。"%[suit.name,chosen_run])
			elif id.begins_with("pickrun:"):
				chosen_run=clampi(int(arg),0,RUNS.size())
				keep.pick_run=chosen_run
				_save()
				_open_stage()
			elif id.begins_with("stageleaf:"):
				shelf.leaf=int(arg)
				_open_stage()
			elif id.begins_with("pickclass:"):
				switch_class(arg,true)
				if active_class!=arg:
					if ui.page=="stage":_open_stage("動作結束後再切換職業")
					return
				E.worn.emit("")
				if ui.page=="stage":_open_stage("已切換為「%s」"%hero.job.name)
				else:ui.open("home")
			elif id.begins_with("id_one:"):
				var res:Dictionary=wardrobe.identify(arg,mode=="village")
				if res.get("ok",false):_open_ritual(res)
				else:_shelf({"note":str(res.get("why","無法鑑定"))})
			elif id.begins_with("reid_ad:") or id.begins_with("reid_scroll:"):
				_request_reroll(arg,id.begins_with("reid_scroll:"))
			elif id.begins_with("codex_tab:"):
				_open_codex(arg)
			elif id.begins_with("codex_bonus:"):
				shelf.bonus=int(arg)
				shelf.note=""
				ui.open("codex",shelf)
			elif id.begins_with("codex_set:"):
				shelf.set_key=arg
				shelf.note=""
				_preview_set_on_hero(arg)
				ui.open("codex",shelf)
			elif id.begins_with("codex_ex:"):
				var sk:=arg
				var mid:=id.get_slice(":",2)
				var r:Dictionary=wardrobe.exchange_set_piece(sk,mid)
				E.ui.emit("card_pick" if r.ok else "ui_no")
				shelf.note="已兌換【%s】！"%str(r.name) if r.ok else str(r.why)
				if r.ok and not _save():shelf.note="尚未存檔，請保留遊戲並確認可用空間。"
				ui.open("codex",shelf)
			elif id.begins_with("codex_tier:"):
				shelf.look_tier=clampi(int(arg),1,7)
				shelf.look_pick=""
				ui.open("codex",shelf)
			elif id.begins_with("codex_slot:"):
				shelf.look_slot=arg
				shelf.look_pick=""
				ui.open("codex",shelf)
			elif id.begins_with("codex_look:"):
				var sl:=arg
				var lk:=id.get_slice(":",2)
				shelf.look_pick=lk
				if hero.look:
					_codex_previewing=true
					hero.look.wear(sl,lk)
				ui.open("codex",shelf)
			elif id.begins_with("transmog:"):
				var sl:=arg
				var lk:=id.get_slice(":",2)
				var gslot:String={"neck":"amulet","head":"helm","top":"guard","bottom":"bottom","gloves":"gloves","shoes":"boots","back":"cloak","weapon":"mainhand","offhand":"offhand"}.get(sl,sl)
				var prior:Dictionary=wardrobe.transmog.duplicate()
				var gold:int=wardrobe.purse.gold
				var r:Dictionary=wardrobe.apply_transmog(gslot,lk,hero.look)
				if r.ok and not _save():
					wardrobe.purse.gold=gold
					wardrobe.transmog=prior
					wardrobe.apply_visuals(hero.look)
					_sync_ability_visuals()
					r={"ok":false,"why":"外觀沒存好，這次不扣金幣。"}
				E.ui.emit("card_pick" if r.ok else "ui_no")
				shelf.note="已套用外觀！" if r.ok else str(r.why)
				ui.open("codex",shelf)
			elif id.begins_with("codex_hleaf:"):
				shelf.hleaf=int(arg)
				ui.open("codex",shelf)
			elif id.begins_with("card:"):
				var c:=id.substr(5)
				growth.put(id,cards[c].mods)
				_spell_rank()
				fervor.upgrade(self,cards[c])
				E.ui.emit("card_pick")
				ui.clear_page()
				_open()
				_save()

var _codex_previewing:=false

func _open_codex(tab:="sets") -> void:
	shelf={
		"wardrobe":wardrobe,"tab":tab,
		"set_key":str(shelf.get("set_key","stone")),
		"look_tier":int(shelf.get("look_tier",7)),
		"look_slot":str(shelf.get("look_slot","head")),
		"look_pick":str(shelf.get("look_pick","")),
		"hleaf":int(shelf.get("hleaf",0)),
		"note":"",
	}
	if tab=="sets":_preview_set_on_hero(str(shelf.set_key))
	else:_restore_codex_preview()
	ui.open("codex",shelf)

func _preview_set_on_hero(skey:String) -> void:
	if hero==null or hero.look==null or not wardrobe.looks_manifest.sets.has(skey):return
	_codex_previewing=true
	var lks:Dictionary=wardrobe.looks_manifest.sets[skey].looks
	for sl in ["head","top","bottom","gloves","shoes","back","weapon","offhand"]:
		if lks.has(sl):hero.look.wear(sl,str(lks[sl]))
	var sinfo:Dictionary=wardrobe.sets_data.sets.get(skey,{})
	hero.look.set_ability_visual(str(sinfo.get("ability","")),str(sinfo.get("accent","")),1.15,_vfx_bright())
	wardrobe.u1_regalia(hero.look,_vfx_bright(),skey)

func _restore_codex_preview() -> void:
	if not _codex_previewing:return
	_codex_previewing=false
	if hero and hero.look:
		wardrobe.apply_visuals(hero.look)
		_sync_ability_visuals()

func _open_ritual(res:Dictionary) -> void:
	shelf={"ritual":res,"wardrobe":wardrobe,"pick":str(res.get("key","")),"t":0.0}
	var col:Color=wardrobe.TIER_COL.get(int(res.get("tier_num",4)),Color(1,.88,.45))
	fx.reveal_pillar(hero.spot,col,1.8 if bool(res.get("top",false)) else 1.2,1.2)
	if not _save():res.unsaved=true
	if not Ears.extra.play("item","identify_all" if res.has("total") else "identify"):E.ui.emit("card_pick" if bool(res.get("top",false)) else "ui_open")
	ui.open("ritual",shelf)

func _show(id:String) -> void:
	E.worn.emit("")
	match id:
		"str":
			hero.combo=2
			hero.combo_t=1.5
			hero.attack(Vector2(-.5,-1))
		"agi":
			hero.cool.dodge=0
			hero.dodge(Vector2(-1,-.2))
		"foc":
			hero.cool.skill=0
			if active_class!="vanguard":hero.look.play("skill_1")
			else:hero.skill(Vector2(-.3,-1))

func _grow(change:Dictionary) -> void:
	shelf.note=""
	shelf.merge(change,true)
	_save()
	ui.open("growth",shelf)

var shelf:={}              # 裝備頁、配點頁現在看哪裡
func _shelf(change:Dictionary) -> void:
	shelf.note=""
	shelf.merge(change,true)
	_save()
	ui.open("gear",shelf)

func _wear(id:String) -> void:
	if int(wardrobe.items[id].rank)==2:effects.fire("loot")
	wardrobe.wear(id,hero.look)
	hero.facing=Vector2(-.30,-1).normalized()
	push_in=1.25
	E.worn.emit(id)
	_loot_done()
	after(.55,func():
		if wardrobe.items[id].get("mods",{}).has("atk3.wave"):      # 會飛月刃的刀，第一下就讓人看到
			hero.combo=2
			hero.combo_t=1.5
		hero.attack(Vector2(-.30,-1)))

func _loot_done() -> void:
	if hero.dead() or loot.is_empty() or paid_win:return
	if loot.has("id"):_record14("loot")
	if loot.has("node") and is_instance_valid(loot.node):loot.node.queue_free()
	loot={}
	ui.clear_page()
	if mode=="room":
		trail.took_loot=true
		if not plan.rooms[step_i].get("cards",false):_open()
		_save()
		after(.7,_offer if plan.rooms[step_i].get("cards",false) else _open)
	if mode=="boss":
		trail.active=false
		if not daily_mode:keep.erase("return21")
		if not daily_mode and run_n==10 and voyage.run.is_empty():keep.cleared_ten=true
		after(1.6,func():if not book14.state.story.read.get("opening",false):say("lamp"))
		paid_win=true
		var up:int=points.trip()
		wardrobe.now_level=OLD.ilv(points.level)
		var notes:=[]
		var earned:=camp.settle(self,true)
		if not earned.is_empty():notes.append("鍛堂獲得%s"%earned.gem)
		var before_tasks:=int(wardrobe.purse.gold)
		_record14("clear")
		if not daily_mode and voyage.run.is_empty():
			home_lamp+=1
			first.win(self)
			tale14.win(run_n)
		var old_count:=skills.available
		_refresh_skills()
		if not daily_mode and first.active(self) and "fire_fox" in mates.own and home_lamp==2:notes.append("焰尾靈狐會幫你撿東西。")
		if not daily_mode and home_lamp==1 and old_count==skills.available:
			notes.append("第 3 招%s已正式解鎖。"%skills.book[2].name)
		if skills.available>old_count:
			if skills.available>=10:notes.append("大招已開放，回村可換招。")
			elif skills.available>=8:notes.append("第 4 格已開放，現在能從八招裡任選四招。")
			else:notes.append("第 3 格已開放，已裝上%s。"%skills.book[2].name)
		var g1:=_daily_progress("boss",1)
		if g1!="":notes.append(g1)
		var g2:=_daily_progress("kills",kills)
		if g2!="":notes.append(g2)
		var share_txt:=""
		if daily_mode:
			var g3:=_daily_progress("daily",1)
			if g3!="":notes.append(g3)
			var wd:=str(_today_wd())
			var best:Dictionary=keep.get("daily_best",{})
			var sec:=maxi(1,int(time_used))
			var prev:=int(best.get(wd,0))
			if prev==0 or sec<prev:
				best[wd]=sec
				keep.daily_best=best
			if int(keep.dgoals.get("daily_paid",0))==0:
				keep.dgoals.daily_paid=1
				wardrobe.purse.gold+=800
				wardrobe.purse.sand+=8
				wardrobe.purse.ticket+=2
				notes.append("今日挑戰首勝：金幣 +800、鍛砂 +8、召喚券 +2")
			var dt:=Time.get_datetime_dict_from_system()
			share_txt="裂隙先鋒 %d/%d 今日挑戰（%s），我 %d 分 %02d 秒打倒王，換你試試！"%[int(dt.month),int(dt.day),DAILY_RULES[_today_wd()].name,sec/60,sec%60]
		var sand_before:=int(wardrobe.purse.sand)
		var score:=voyage.finish(self)
		var summary:=_income_line(int(earned.get("gold",0)),int(wardrobe.purse.gold)-before_tasks,int(wardrobe.purse.sand)-sand_before)
		if iron.active:
			iron.cleared(self)
			if iron.profile.medals.has(str(run_n)):notes.push_front("第 %d 關榮譽已永久保留。"%run_n)
			if not iron.profile.alive:
				ui.open("iron_dead")
				return
		if not _save():notes.push_front("儲存失敗，請保留遊戲並再試一次。")
		after(1.9,func():
			if up>0:E.ui.emit("card_pick")
			_daily_sync()
			var dbl:=maxi(200,run_gold) if (not iron.active and not daily_mode and home_lamp>=3 and ads.ready() and int(keep.dgoals.get("ad_double",0))<5) else 0
			shelf={"up":up,"level":points.level,"title":score if score!="" else "今日挑戰過關" if daily_mode else "封住了","text":"%d 分 %02d 秒　打倒 %d 隻　最高 %d 連殺\n%s"%[int(time_used)/60,int(time_used)%60,kills,fervor.best,summary],"endgame":not daily_mode and run_n==10 and voyage.run.is_empty(),"id":"back","button":"回村子","next_id":"","ad_double":dbl,"share":share_txt,"note":"；".join(notes)}
			if not daily_mode and not iron.active and voyage.run.is_empty() and run_n<10 and not keep.has("return21"):
				var to:=next_stage()
				shelf.id="campaign64"
				shelf.button=("再戰第 %d 關" if to==run_n else "前往第 %d 關")%to
				shelf.home_btn=true
				shelf.destination64=str(stage_catalog()[to-1].name)
			if active_class!="vanguard":
				hero.moves.victory={"clip":"victory","speed":1.0,"hit":[],"chain":99.0,"free":99.0}
				hero._begin("victory",Vector2.DOWN)
			ui.open("result",shelf))

func _save() -> bool:
	if save_locked:return false
	r24.pickup.restock(self)
	trail.before_save(self)
	if keep.has("r15"):
		keep.r15.gold=int(wardrobe.purse.gold)
		keep.rift=int(keep.r15.journey.tier)
	var d:=wardrobe.dump()
	d.lamps=home_lamp
	d.told=told
	d.points=points.dump()
	keep.summon=summon.dump() if summon else keep.get("summon",{})
	keep.mates=mates.data()
	d.keep=keep
	if iron.active:return iron.save(d)
	if force.size():return true
	var text:=JSON.stringify(d)
	var f:=FileAccess.open(SAVE+".new",FileAccess.WRITE)
	if f==null:return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(SAVE+".new")!=text:return false
	if FileAccess.file_exists(SAVE) and not primary_invalid:
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE),ProjectSettings.globalize_path(SAVE+".bak"))!=OK:return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".new"),ProjectSettings.globalize_path(SAVE))!=OK:return false
	primary_invalid=false
	camp.save_initial=false
	if cloud:cloud.touched()
	return true

static func flip(v:Vector2) -> Vector2:
	return Vector2(v.x,-v.y)

func direct_damage(amount:int) -> int:
	var base:=amount+floori(amount*.35) if fervor.flare>0 else amount
	return base+floori(base*.08) if boost_active and not daily_mode and not iron.active and voyage.run.is_empty() else base

func _strike(at:Vector2,dir:Vector2,m:Dictionary,name_:String) -> void:
	if name_=="skill" and active_class=="vanguard":Ears.extra.play("hero",active_class,"spin_land")
	if outing.field:outing.strike(at,dir,m)
	if is_instance_valid(trail.field):trail.field.map.land.strike(at,dir,m.range,m.cone)
	if journey.surface() and name_!="skill":journey.note(journey.quest.attack(self,at+dir*minf(1.4,float(m.range))))
	var got:=[]
	var landed:=[]
	for f in foes:
		if not f.alive:continue
		var gap:Vector2=f.spot-at
		if gap.length()<float(m.range)+maxf(0,f.radius-.5) and (gap.length()<.6 or gap.normalized().dot(dir)>float(m.cone)):got.append(f)
	var n:=0
	var dead_was:=kills+foes.filter(func(f):return not f.alive and not f.has_meta("counted")).size()
	var level:=int(m.level)
	var edge:bool=name_!="skill" and got.size()>0 and effects.take_crit()
	for f in got:
		var crit:bool=dice.randf()<float(m.get("crit",0)) or edge
		var amount:int=int(float(m.power)*dice.randf_range(.92,1.1)*((1.6+growth.val("crit.power",0)) if crit else 1.0)*effects.vuln(f)*(perks.skill_power() if name_=="skill" else 1.0)*(growth.val("vs.boss",1.0) if f==boss else growth.val("vs.lead",1.0) if f.kind=="puppet" else 1.0))
		var direct:=direct_damage(amount)
		if f.hurt(direct,at,level):
			if f!=boss and f.alive:
				var impulse:=float(hero.feel[4 if level>1 else 3])
				if f.kind in ["heap","crab"]:impulse*=.60
				f.push=(f.spot-at).normalized()*impulse
			landed.append(f)
			n+=1
			if crit:fervor.critical(self,f.spot,dir,direct)
			elif level>1 and n==1:fx.number(f.spot,direct,false)
			E.hit.emit(f.spot+(at-f.spot).normalized()*f.radius*.6,at,f.data.stuff,level,1 if n==1 else 0)
			perks.struck(f,amount,crit,name_)
	for i in room.cold.duplicate():
		var c:Vector2=room.fires[i]-at
		if c.length()<float(m.range)+.9 and c.normalized().dot(dir)>0:      # 冷燈挨一刀就滅，換成暖火
			room.set_fire(i,"warm")
			hero.things.erase(room.fires[i])
			fx.burst(room.fires[i],dir,"bronze",12,1.4,.9)
			E.hit.emit(room.fires[i],at,"bronze",2,1)
			kick=flip(dir)*7.0
			n+=1
	if bell_hp>0 and room.meta.has("bell"):
		var b:=Vector2(room.meta.bell[0],room.meta.bell[1])
		if at.distance_to(b)<float(m.range)+.8 and (b-at).normalized().dot(dir)>0:
			_ring(level,b,at)
			n+=1
	if n>0 and name_.begins_with("atk"):first.hit(self)
	perks.landed(name_,dir,n,float(m.power))
	effects.landed(name_,n,foes.filter(func(f):return not f.alive and not f.has_meta("counted")).size()+kills-dead_was,landed)
	if m.get("quake",false):      # 力量 10 點：第三刀把前面的地板劈裂
		fx.crack(at+dir*2.0,1.5,.02)
		fx.puff(at+dir*2.0,dir,4,.9)
	if m.wave and name_=="atk3":
		fx.wave(at,dir)
		for f in foes:
			var g:Vector2=f.spot-at
			var along:=g.dot(dir)
			if f.alive and along>1.5 and along<9 and absf(g.cross(dir))<.7+f.radius:after(along/11.0,func():
				if is_instance_valid(f) and f.alive:
					f.hurt(int(float(m.power)*.6),at,2)
					E.hit.emit(f.spot,at,f.data.stuff,1,1))
	if n>0:
		if name_=="atk3":wardrobe.track_hidden("hit3_count",1)
		if name_=="skill":
			wardrobe.track_hidden("skills_cast",1)
			if n>=5:wardrobe.track_hidden("skill_multi5",1)
		var heavy:=level>1
		var weight:=1.0 if heavy or name_!="atk2" else 1.13
		var beat:=float(hero.feel[2 if heavy else 1])*weight
		hold=maxf(hold,beat)
		var strength:=float(hero.feel[6 if heavy else 5])*weight
		if kick.length()<strength:kick=flip(dir).normalized()*strength
		if heavy:punch=maxf(punch,strength*.0024)
		Input.vibrate_handheld(clampi(roundi(beat*420),7,38))

func _bitten(f:Node2D) -> void:
	if hero.safe() or hero.dead():return
	hero.hurt(f.data.power*growth.val("take.near",1.0),f.spot,weakref(f))
	effects.was_hurt(f,false)

func _ring(level:int,b:Vector2,from:Vector2) -> void:
	if bell_hp>0 and rift_tier>=2 and room.id=="fallen" and run_n==3 and not daily_mode:
		if foes.any(func(q):return q.kind=="r9_e03_monk" and not q.alive):eclipse_ready=true
	bell_hp-=level
	bell_shake=1.0
	E.bell_hit.emit(b)
	E.hit.emit(b+(from-b).normalized()*.8,from,"bronze",level,1)
	if bell_hp<=0:
		room.swap("gong","gong_down")
		E.bell_broken.emit(b)
		hero.things.clear()
		kick=Vector2(0,12)
		for f in foes:
			f.stun=2.0
			if mode=="room" and plan.rooms[step_i].get("hazard","")=="clockwork_slow":f.slow_t=10.0
	elif wave_n<waves.size()-1 and bell_hp<=6-2*wave_n:_wave()

func _smash(at:Vector2,size:float) -> void:
	fx.slam(at,size)
	kick=Vector2(0,16)
	hold=.05
	Input.vibrate_handheld(60)
	if hero.spot.distance_to(at)<size:hero.hurt(float(_foe("oni").slam),at)

var bones:Array=[]
func _toll(f:Node2D) -> void:
	bones=bones.filter(func(b):return clock-b[1]<7.0)
	E.bell_hit.emit(f.spot)
	kick=Vector2(0,5)
	if bones.size()>=3 and not foes.any(func(q):return q.kind=="heap" and q.alive):
		var at:=Vector2.ZERO
		for b in bones:at+=b[0]
		at/=bones.size()
		for b in bones:fx.burst(b[0],(at-b[0]).normalized(),"stone",5,1.6)
		bones.clear()
		fx.slam(at,1.8)
		after(.35,func():_spawn(["heap",room.keep_inside(at,1.0),"rush",clock+.9]))
		return
	fx.ring(f.spot,4.2)
	if hero.spot.distance_to(f.spot)<4.2 and not hero.safe() and not hero.dead():
		hero.hurt(f.data.power*growth.val("take.near",1.0),f.spot,weakref(f))
		hero.chill(f.data.slow[0],f.data.slow[1]*growth.val("slow.time",1.0))
		effects.was_hurt(f,true)

func _unbell(f:Node2D) -> void:
	E.bell_broken.emit(f.spot)
	for q in foes:
		if q==boss or not q.alive:continue
		q.stun=2.0
		if q.kind=="heap":q.hurt(9999,f.spot,2)

var oil:Array=[]
func _lob(f:Node2D) -> void:
	var at:Vector2=hero.spot
	var source:WeakRef=weakref(f)
	fx.lob(f.look.point("lamp")+f.position,at,func():
		if hero.spot.distance_to(at)>1.1 and hero.spot.distance_to(at)<4.0 and effects.clock-effects.last_dodge<1.6:effects.fire("nearfar",{"foe":f,"far":true})
		if won:return
		oil.append({"p":at,"t":3.0,"b":0.0,"source":source})
		fx.pool(at,3.0,Color(1,.21,.09),1.55)
		fx.slam(at,1.0)
		if not first.quiet(self):fervor.message("地上有火，快離開紅光",1.25)
		E.pillar_broken.emit(at))

func _oil(dt:float) -> void:
	for i in range(oil.size()-1,-1,-1):
		var q:Dictionary=oil[i]
		q.t-=dt
		q.b-=dt
		if q.b<=0:
			q.b=.12
			for k in 2:fx.lick(q.p+Vector2.from_angle(dice.randf()*TAU)*sqrt(dice.randf())*.95,1.7)
			if hero.spot.distance_to(q.p)<1.15 and not hero.safe() and not hero.dead():
				q.hurt=q.get("hurt",0.0)+.12
				if q.hurt>=.36:
					q.hurt=0.0
					if growth.val("oil.safe",0)<=0:hero.hurt(3*growth.val("take.far",1.0),q.p,q.get("source"),"地上的燈油")
					effects.was_hurt(null,true)
		if q.t<=0:oil.remove_at(i)

func _ram(n:String) -> void:
	room.snap_pillar(n)
	var o:Array=room.meta.occ[n].foot
	E.pillar_broken.emit(Vector2(o[0],o[1]))
	kick=Vector2(0,16)
	hold=.08

const NEAR_CELLS:=[Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,0),Vector2i.ZERO,Vector2i(1,0),Vector2i(-1,1),Vector2i(0,1),Vector2i(1,1)]

func _crowd(dt:float) -> void:
	var live:Array=[]
	var diameter:=.78
	for f in foes:
		if not f.alive or f==boss:continue
		if is_instance_valid(trail.field) and (not f.get_meta("awake",true) or f.spot.distance_squared_to(hero.spot)>1600):continue
		f.near_sq=f.spot.distance_squared_to(hero.spot)
		live.append(f)
		diameter=maxf(diameter,f.radius*2.0)
	live.sort_custom(func(a,b):return a.near_sq<b.near_sq)
	var fear:=growth.val("fear",0) if not live.is_empty() else 0.0
	var grid:Dictionary={}
	var dense:=live.size()>=18
	var cell_width:=diameter*1.30
	if dense:
		for i in live.size():
			var cell:=Vector2i((live[i].spot/cell_width).floor())
			if not grid.has(cell):grid[cell]=[]
			grid[cell].append(i)
	var busy_:=0
	var leaping:=0
	var limit:=2 if not daily_mode and run_n==7 and home_lamp<7 else 3
	leap_gap-=dt
	for f in live:
		if f.state in ["tell","strike"]:
			if f.state=="tell" and not first.quiet(self) and not keep.get("swipe_tip",false) and ui.page=="" and not daily_mode:
				keep.swipe_tip=true
				ui.say("凱恩","往側邊快滑，放手就能翻滾。",2.5)
			busy_+=1
			if f.data.has("leap"):leaping+=1
	for i in live.size():
		var f:Node2D=live[i]
		var out:Vector2=(f.spot-hero.spot).normalized() if f.spot.distance_to(hero.spot)>.01 else Vector2.RIGHT
		var r:float=f.data.reach*.78 if i<5 else 3.1+.25*(i%3)
		if f.data.has("far"):r=float(f.data.far)      # 拾燈鴉待在遠處丟燈油
		if f.data.has("leap"):r=2.75+.22*(i%4)      # 石犬停在刀外圍打轉，輪流撲進來
		var scared:bool=fear>0 and f.kind in ["hound","crab"]      # 燈光裡，小怪不敢靠近
		if scared:r=maxf(r,fear)
		if out.y<-.55 and absf(out.x)<.6:out=out.rotated(dt*2.2*(1 if out.x>=0 else -1))
		f.goal=room.keep_inside(hero.spot+out*r,f.radius)
		f.may=busy_<limit and i<5
		if f.data.has("far"):f.may=busy_<limit
		if f.data.has("leap"):f.may=busy_<limit and leaping<2 and leap_gap<=0      # 撲咬同時最多兩隻，前後至少隔一下，看得到也躲得掉
		if scared:f.may=false
		f.close_in=f.may and f.state in ["idle","walk"] and not f.visible_to_player(ui.pad)
		if f.close_in:
			f.may=false
			f.goal=room.keep_inside(hero.spot,f.radius)
		if is_instance_valid(trail.field) and f.near_sq>5:
			room.steer(f)
		if f.may and f.rest<=0 and f.state in ["idle","walk"]:
			busy_+=1
			if f.data.has("leap") and f.spot.distance_to(hero.spot)<=float(f.data.leap):
				leaping+=1
				leap_gap=.75 if limit==2 else .45
		var neighbours:Array=[]
		if dense:
			var here:=Vector2i((f.spot/cell_width).floor())
			for offset in NEAR_CELLS:
				var bucket:Variant=grid.get(here+offset)
				if bucket!=null:neighbours.append_array(bucket)
		else:neighbours=range(i+1,live.size())
		for j:int in neighbours:
			if j<=i:continue
			var g:Node2D=live[j]
			var d:Vector2=g.spot-f.spot
			var least:float=maxf(.78,f.radius+g.radius)
			if d.length_squared()<least*least:
				var dist:=d.length()
				var p:=(d/dist if dist>.01 else Vector2.RIGHT)*(least-dist)*.5
				f.spot=room.keep_inside(f.spot-p,f.radius)
				g.spot=room.keep_inside(g.spot+p,g.radius)
		var h:Vector2=f.spot-hero.spot
		var near:float=f.radius+hero.radius+.10
		if h.length()<near and not hero.safe():f.spot=room.keep_inside(hero.spot+(h.normalized() if h.length()>.01 else Vector2.RIGHT)*near,f.radius)
	var heavy_bowl:=false
	var checked:=false
	for f in foes:
		if f==boss or f.alive or f.spent_impact or f.push.length_squared()<12.25:continue
		if not checked:
			heavy_bowl=perks.on("bowl")
			checked=true
		var tag:="bumped%d"%f.get_instance_id()
		for g in live:
			if not g.alive or g.spot.distance_squared_to(f.spot)>=.64 or g.has_meta(tag):continue
			if dense and f.push.dot(g.spot-f.spot)<=0:continue
			g.set_meta(tag,true)
			if not g.hurt(80 if heavy_bowl else 34,f.spot,2):continue
			if dense and not g.alive:g.spent_impact=true
			if heavy_bowl:fx.burst(g.spot,(g.spot-f.spot).normalized(),"stone",8,1.3)
			E.hit.emit(g.spot,f.spot,g.data.stuff,1,1)
			if dense and not heavy_bowl:
				f.spent_impact=true
				break

func tick(dt:float) -> void:
	fx.damage_numbers=show_damage()
	if journey.blocked() or r25.is_open():return
	if iron.switching or trail.expanded:return
	if iron.active and not iron.profile.alive:
		iron.tick(self,dt)
		if iron.locked_death:return
		if not ui.page.begins_with("iron"):
			if hero.dead():
				hero.tick(dt,Vector2.ZERO)
				if hero.act_t<.82:return
			ui.open("iron_dead")
		ui.tick(dt)
		return
	if not force.has("crowd") and ui.page!="pause":first.elapsed(self,dt)
	if camp.active():return
	if is_instance_valid(village14):return
	if ui.page in ["pause","loadout"]:
		dim=move_toward(dim,.42,dt*3.0)
		world.modulate=Color(fade*dim,fade*dim,fade*dim)
		ui.tick(dt)
		fervor.draw_hud(self)
		if intro.running:intro.draw(self)
		else:energy_hud.draw_hud(self,dt)
		return
	if outing.vault or outing.reading():
		outing.tick(dt)
		return
	clock+=dt
	_play_reveal()
	fade=move_toward(fade,fade_to,dt*5.0)
	dim=move_toward(dim,.42 if ui.page in ["cards","pause"] else .80 if ui.page=="home" else .86 if ui.page=="gear" else 1.0,dt*3.0)      # 選卡、暫停時場景壓暗，字才看得清楚
	world.modulate=Color(fade*dim,fade*dim,fade*dim)
	if fade<=0 and next.is_valid():
		var f:=next
		next=Callable()
		fade_to=1.0
		f.call() # 副本回地表會接續第二次轉場，保留它設定的淡出目標。
		cam.position=_eye()
	if next.is_valid() and (journey.inside() or (is_instance_valid(trail.field) and not trail.active)):return
	if force.has("crowd"):_lab()
	if bot:bot.tick(dt)
	if ui.page=="result" or (hero.dead() and mode in ["room","boss"]):
		if ui.page!="result":
			_fallen()
			_fall_tick(dt)
			hero.tick(dt,Vector2.ZERO)
			fx.tick(dt)
		ui.tick(dt)
		fervor.draw_hud(self)
		if intro.running:intro.draw(self)
		else:energy_hud.draw_hud(self,dt)
		return
	if room and hero and not hero.dead():fx.ability_aura_tick(hero.spot,dt)
	var frozen:bool=ui.page in ["cards","pause","gear","growth","ritual","reid","codex"]
	var go_:=0.0 if frozen else dt
	if slow>0 and not frozen:
		slow-=dt
		go_*=.30
	if hold>0 and not frozen:
		go_*=1.0-minf(1.0,hold/maxf(dt,.00001))
		hold=maxf(0.0,hold-dt)
	for i in range(later.size()-1,-1,-1):
		later[i][0]-=go_
		if later[i][0]<=0:
			var f:Callable=later[i][1]
			later.remove_at(i)
			f.call()
	fervor.tick(self,go_)
	_tick_magic(go_)
	r25.tick(go_)
	if not journey.inside() and not intro.running and go_>0 and mode in ["room","boss"]:first.tick(self,go_)
	hero.showing=push_in>0 or ui.page in SIDE
	if ui.page in SIDE and not hero.busy():
		hero.facing=Vector2(.30,-1).normalized()
		hero.tick(dt,Vector2.ZERO)
	else:
		var walk:=flip(ui.stick) if ui.page=="" else Vector2.ZERO
		if is_instance_valid(trail.field):walk=room.follow_input(walk)
		hero.tick(go_,walk)
	if iron.active:iron.tick(self,go_)
	voyage.tick(self,dt if not frozen else 0.)
	if go_>0 and is_instance_valid(trail.field):room.sleep_far(go_)
	if coming.size() and go_>0:
		if is_instance_valid(trail.field):room.admit63()
		else:packs24.admit(self)
	if mode in ["room","boss"]:
		if go_>0:
			_crowd(go_)
			marks24.tick(self,go_)
		for i in range(foes.size()-1,-1,-1):
			var f:Node2D=foes[i]
			if f==boss:continue
			if not f.alive and f.has_meta("counted"):
				f.tick(go_,hero.spot,false)
				if f.look.fade<=0.0 and f.gone>=f.look.length("death"):
					foes.remove_at(i)
					f.queue_free()
				continue
			if is_instance_valid(trail.field) and f.alive and f.spot.distance_squared_to(hero.spot)>1600:continue
			var awake:bool=f.get_meta("awake") and clock>=float(f.get_meta("wait"))
			if not awake and f.has_meta("guard63"):
				if f.hp<f.hp_max and f.spot.distance_squared_to(hero.spot)<144.:
					f.set_meta("awake",true)
					f.rest=maxf(f.rest,.28)
			elif not awake and not f.has_meta("resident63") and not f.has_meta("keeper26") and (f.spot.distance_to(hero.spot)<4.6 or f.hp<f.hp_max):
				for g in foes:
					if g!=boss and not g.has_meta("resident63") and not g.has_meta("guard63") and not g.has_meta("keeper26") and g.spot.distance_to(f.spot)<4.0:g.set_meta("awake",true)
				if not said.has("hound"):say("hound")
				E.place.emit(room.id,"battle")
			if outing.field:f.shrine_speed=outing.buffs.enemy_speed
			f.tick(go_,hero.spot,awake and not hero.dead() and effects.gone<=0)
			if f.has_meta("r26_combat"):journey.quest.combat.tick(self,f,go_)
			var side:Vector2=f.spot-hero.spot      # 站在鏡頭和隊長中間的怪變半透明，被圍住也找得到自己
			var hide:bool=f.alive and side.y<-.1 and side.y>-1.15*float(f.data.tall) and absf(side.x)<.35+f.radius
			f.look.body.modulate.a=move_toward(f.look.body.modulate.a,.40 if hide else 1.0,dt*6.0)
			if f.has_meta("r26_combat"):
				if not f.alive and journey.quest.special(f):
					journey.defeat(f)
					if journey.blocked() or next.is_valid():return
					continue
			elif outing.field and f.has_meta("bite") and f.has_meta("r11"):outing.launch(f)
			else:r11.after_tick(self,f)
			if f.has_meta("bite") and f.t>(.20 if f.data.has("leap") else .10):
				f.remove_meta("bite")
				if f.kind=="r9_e03_monk":
					fx.ring(f.spot,4.2)
					if f.spot.distance_to(hero.spot)<4.2 and not hero.safe() and not hero.dead():
						hero.hurt(f.data.power*growth.val("take.near",1.0),f.spot,weakref(f))
						hero.chill(f.data.slow[0],f.data.slow[1]*growth.val("slow.time",1.0))
						effects.was_hurt(f,true)
					continue
				if f.kind=="bearer":
					if not said.has("bearer"):say("bearer")
					_toll(f)
					continue
				if f.data.has("far"):
					_lob(f)
					continue
				if f.data.has("ram"):continue
				var g:Vector2=hero.spot-f.spot
				if g.length()<f.data.reach+.35 and g.normalized().dot(f.face)>.2:_bitten(f)
			if f.alive and f.dash!=Vector2.ZERO:      # 碎柱蟹一路撞過去：撞到你、也撞開別的怪
				if hero.spot.distance_to(f.spot)<f.radius+.62 and not f.has_meta("rammed"):
					f.set_meta("rammed",true)
					if not said.has("crab"):say("crab")
					if not hero.safe():hero.slide(f.dash.normalized()*.9)
					_bitten(f)
				for q in foes:
					if q!=f and q!=boss and q.alive and q.spot.distance_to(f.spot)<f.radius+q.radius:q.push=(q.spot-f.spot).normalized()*7.0
			elif f.has_meta("rammed"):f.remove_meta("rammed")
			if not f.alive and not f.has_meta("counted"):
				f.set_meta("counted",true)
				if f.has_meta("r13_source"):outing.defeated(f)
				if f.kind=="hound":bones.append([f.spot,clock])
				if f.kind=="bearer":_unbell(f)
				if f.kind=="r9_e03_monk" and bell_hp>0 and rift_tier>=2 and room.id=="fallen" and run_n==3 and not daily_mode:
					eclipse_ready=true
				kills+=1
				if iron.active:iron.run.kills+=1
				if intro.running:continue
				r24.defeated(self,f)
				energy.defeat(self,f)
				if is_instance_valid(trail.field):
					room.defeat(f)
					if journey.surface() and not f.has_meta("keeper26") and not f.has_meta("r11_minion") and not f.has_meta("r24_echo"):
						journey.note(journey.quest.ordinary_death(kills))
				if not done_room:fervor.defeat(self)
				_record14("kills")
				if dice.randf()<.55:_scatter(f.spot)

	if boss:_boss(go_)
	if not journey.inside() and not intro.running and mode=="room" and not hero.dead() and go_>0:_flow(go_)
	if go_>0:
		perks.tick(go_)
		effects.tick(go_)
		if not journey.inside() and not intro.running and not won and (mode=="boss" or not is_instance_valid(trail.field)):_stage_hazards(go_)
		FOE.tell_k=growth.val("foe.tell",1.0)
	_oil(go_)
	if pet and is_instance_valid(pet):pet.tick(go_,hero,drops,done_room or boss!=null and boss.alive,done_room or won)
	if go_>0 and mode=="room":
		journey.tick(go_)
		if journey.blocked() or (journey.inside() and next.is_valid()):return
	if hero.dead():_fallen()
	else:
		_collect(go_)
		_loot(dt)
	for b in [bell_shake]:
		if room.parts.has("gong"):room.parts.gong.rotation=sin(clock*22)*.012*bell_shake
	bell_shake=maxf(0,bell_shake-dt*1.4)
	fx.tick(go_)
	push_in=maxf(0,push_in-dt)
	kick=kick.lerp(Vector2.ZERO,1-exp(-dt*15))
	Ears.hero_at=hero.spot
	Ears.flush_foes()
	_camera(dt)
	room.carry(hero.look.lamp_at(),growth.val("lamp",1.0)*(1.0+.28*carrying),(.85+.16*carrying) if not hero.dead() else .5)
	var light:Color=effects.lamp
	if fx.ab_power>.05 and fx.AB_COL.has(fx.ab_primary):
		light=fx.AB_COL[fx.ab_primary]*clampf((.9+.62*fx.ab_power)*fx.vfx_bright,.38,1.72)
		if fx.ab_primary=="holy":light*=.62
	if room.lit.shader:room.lit.set_shader_parameter("lamp_col",Vector3(light.r,light.g,light.b))
	fx.compass(hero.spot,seal_spot()-hero.spot if growth.val("compass",0)>0 and mode=="room" and seal_on and not done_room else Vector2.ZERO)
	if is_instance_valid(trail.field):trail.field.map.land.advance(go_)
	room.tick(go_ if is_instance_valid(trail.field) else dt,cam.position,hero.spot)
	if intro.running:intro.tick(self,go_)
	elif not journey.inside():energy.guide(self,go_)
	fire.tick(self,go_)
	trail.tick(self,go_)
	ui.tick(dt)
	r24.pickup.tick(self,go_)
	fervor.draw_hud(self)
	if intro.running:intro.draw(self)
	else:energy_hud.draw_hud(self,dt)
	if outing.field:outing.tick(go_)

func _stage_hazards(dt:float) -> void:
	if hero.dead() or not mode in ["room","boss"]:return
	var hz:String=""
	if mode=="room" and step_i>=0 and step_i<plan.rooms.size():hz=str(plan.rooms[step_i].get("hazard",""))
	elif mode=="boss" and boss and boss.alive and boss.state!="wait":hz=str(plan.final.get("mechanic",""))
	if hz=="":return
	if hz=="veil_lance":
		if mode=="boss":hz="summon_guards"
		else:hz="lightning"
	if hz=="frost_zone" and mode=="room":
		if hero.spot.distance_to(Vector2.ZERO)<3.5 and not hero.safe():hero.chill(.30,.6)
		return
	haz_t+=dt
	match hz:
		"thorns","sand_mines":
			if haz_t>=(6.5 if hz=="thorns" else 4.8):
				haz_t=0.0
				var p:Vector2=room.keep_inside(hero.spot+Vector2.from_angle(dice.randf()*TAU)*dice.randf_range(0.4,1.8),.6)
				fx.crack(p,1.8,1.35)
				fx.pool(p,1.35,Color(.35,.95,.45) if hz=="thorns" else Color(1,.62,.22),1.0)
				after(1.35,func():
					if room==null or hero.dead():return
					fx.slam(p,1.7)
					if hero.spot.distance_to(p)<1.55 and not hero.safe():hero.hurt((6.0 if hz=="thorns" else 10.0)*growth.val("take.far",1.0),p,null,"荊棘" if hz=="thorns" else "落雷"))
		"lightning","clockwork_all":
			if haz_t>=4.8:
				haz_t=0.0
				for k in 2:
					var p:Vector2=room.keep_inside(hero.spot+Vector2.from_angle(dice.randf()*TAU)*dice.randf_range(0.2,2.6),.6)
					fx.pool(p,1.1,Color(.42,.82,1.0),.9)
					after(1.1,func():
						if room==null or hero.dead():return
						fx.bolt(p)
						if hero.spot.distance_to(p)<1.75 and not hero.safe():hero.hurt(11.0*growth.val("take.far",1.0),p,null,"地面裂紋"))
			if hz=="clockwork_all":_call_gate_guards()
		"ember_rain":
			if haz_t>=5.2:
				haz_t=0.0
				for _k in 2:
					var p:Vector2=room.keep_inside(hero.spot+Vector2.from_angle(dice.randf()*TAU)*dice.randf_range(1.2,3.4),.6)
					oil.append({"p":p,"t":3.2,"b":0.0})
					fx.pool(p,3.2)
		"frost_aura":
			if boss and boss.alive and hero.spot.distance_to(boss.spot)<3.5 and not hero.safe():
				hero.chill(.30,.6)
			if haz_t>=5.0 and boss and boss.alive:
				haz_t=0.0
				fx.ring(boss.spot,3.6)
		"summon_guards":
			_call_gate_guards()
		"tidal_wave":
			if haz_t>=6.4:
				haz_t=0.0
				var dir:=Vector2(1 if dice.randf()>.5 else -1,0)
				var start_p:Vector2=room.keep_inside(hero.spot-dir*4.2,.5)
				fx.wave(start_p,dir)
				fx.ring(hero.spot,2.6)
				after(.35,func():
					if room==null or hero.dead():return
					if not hero.safe():hero.slide(dir*1.4))
		"bloom_heal":
			if haz_t>=2.0:
				haz_t=0.0
				var can_heal:bool=mode=="boss" and boss and boss.alive and boss.state!="stun"
				if can_heal:
					for f in foes:
						if f.alive and f.hp<f.hp_max:
							f.hp=minf(f.hp_max,f.hp+f.hp_max*.03)
							fx.mend(f.spot)

func _boss(dt:float) -> void:
	if boss.state=="wait" and (is_instance_valid(trail.field) or hero.spot.y>-5.4 or clock>9999):
		boss.wake()
		effects.fire("boss")
		push_in=1.6
		E.place.emit(room.id,"boss")
	if mode=="boss" and boss.alive and boss.state!="rise":time_used+=dt
	var was:String=boss.state
	var slow_:float=growth.val("boss.early",0)      # 王的預備動作拉長這麼多秒，早一點看得到
	boss.tick(dt*(.8/(.8+slow_) if slow_>0 and boss.state in ["slam","sweep","ready"] and boss.t<.8 else 1.0),hero)
	var back:Vector2=hero.spot-boss.spot
	var veil:float=(.68 if boss.alive else .85) if back.y>.1 and back.y<(4.4 if boss.alive else 2.6) and absf(back.x)<2.3 else 1.0
	boss.look.body.modulate.a=move_toward(boss.look.body.modulate.a,veil,dt*4.0)
	if plan.final.get("dark",false):
		moon_out-=dt
		if boss.alive and boss.state!="wait" and boss.hp<boss.hp_max*.55 and moon_out<-14.0:
			moon_out=8.0
			say("moon_out")
			kick=Vector2(0,9)
			E.pillar_broken.emit(boss.spot)
		room.dark_to=1.0 if moon_out>0 and boss.alive else 0.0
	if boss.state=="slam" and was!="slam":say("slam")
	if boss.kind=="warden" and boss.state=="stun" and was!="stun":say("warden2")
	if boss.state=="ready" and was!="ready":say("pillar" if boss.kind=="oni" else "gate")
	if boss.alive and not boss.state in ["wait","charge"]:
		var g:Vector2=hero.spot-boss.spot
		if g.length()<boss.radius+hero.radius and not hero.safe():hero.spot=room.keep_inside(boss.spot+g.normalized()*(boss.radius+hero.radius),hero.radius)
	if won and rubble>0:      # 崩落的碎塊分批掉
		rubble-=dt
		if int(rubble*7)!=int((rubble+dt)*7):fx.crumble(boss.spot)
	if not boss.alive and not won:
		if is_instance_valid(trail.field):
			if voyage.run.is_empty():room.locks26.keys.won()
			room.map.resolve(int(room.map.route.boss))
		rubble=1.8
		won=true
		oil.clear()
		hero.set_meta("after_win",true)
		kills+=1
		if iron.active:iron.run.kills+=1
		fervor.defeat(self)
		_record14("kills")
		_record14("boss")
		if wardrobe.worn.values().any(func(k):return wardrobe.items[k].id=="uniq_15"):keep.borrow=1
		slow=1.0
		E.place.emit(room.id,"win")
		var at_:Vector2=_open_spot(boss.spot,hero.spot-boss.spot)
		_drop(plan.final.loot,at_)
		after(1.7,func():
			boss.gild=1.0      # 掉寶這一刻全場最亮：金光照在倒下的王和地板上
			fx.pool(at_,3.2,Color(1,.72,.34),2.6)
			fx.pool(at_,1.0,Color(1,.90,.66),1.5))

func _loot(dt:float) -> void:
	if loot.is_empty():return
	loot.t+=dt
	var near:bool=hero.spot.distance_to(loot.at)<1.65 and loot.t>.48 and (room.local_count()==0 if is_instance_valid(trail.field) else alive()==0)
	if near and ui.page=="":
		ui.open("loot",wardrobe.items[loot.id].merged({"versus":wardrobe.versus(loot.id),"use":drops_book.gear.use,"kind":drops_book.gear.kind,"icon":wardrobe.icon(loot.id),"unid":bool(loot.get("unid",false)),"tier_num":int(loot.get("tier_num",3)),"ability":str(loot.get("ability",""))}))
		E.ui.emit("ui_open")
	elif ui.page=="loot" and ui.hot.is_empty() and hero.spot.distance_to(loot.at)>2.6:ui.clear_page()

func _fallen() -> void:
	r24.pickup.flush(self)
	slow=0.0
	if not has_meta("down"):r25.clear_field()
	if iron.active:
		iron.finish(self)
		return
	if intro.running:
		intro.fail(self)
		return
	if has_meta("down"):return
	set_meta("down",true)
	ui.clear_page()
	fall_wait=1.1
	rise_pending=perks.stand_up()
	if rise_pending:return
	fallen+=1
	rise_pending=false
	voyage.checkpoint_death()
	trail.death(self)
	fall_wait=1.2

func _income_line(forge:int,bonus:int,prize_sand:=0) -> String:
	var extra:="　目標 +%d"%bonus if bonus>0 else ""
	return "戰鬥 +%d　鍛堂 +%d%s\n合計金幣 +%d　鍛砂 +%d　戰鬥目標 %d／3"%[run_gold,forge,extra,run_gold+forge+bonus,run_sand+prize_sand,daily_done_count()]

func _fall_tick(dt:float) -> void:
	if fall_wait<=0:return
	fall_wait=maxf(0,fall_wait-dt)
	if fall_wait>0:return
	if rise_pending:
		remove_meta("down")
		hero.rise()
		fx.slam(hero.spot,2.4)
		if fallen==1:say("up")
		return
	var can_rev:bool=(not iron.active and not daily_mode and home_lamp>=3 and not ad_revived and ads.ready())
	camp.defeat_pending=can_rev
	if keep.has("return21") and not daily_mode:
		var resume_at:="入口" if trail.anchor.is_empty() else "營火"
		var cause:String=hero.last_source if hero.last_source!="" else plan.boss if boss else "怪群"
		var advice:="先躲開亮區" if hero.hazard_hit else "橫移躲開遠攻" if hero.last_far else "朝側面翻滾再反擊"
		var detail:="從%s續戰。"%resume_at+("本趟多計 30 秒。" if not voyage.run.is_empty() else "")
		shelf={"title":"倒下了","text":"%s　%s\n"%[cause.left(8),advice]+_income_line(0,0),"id":"checkpoint64","button":"從%s續戰"%resume_at,"next_id":"prepare_u1","secondary64":"回村配點" if points.unused()>0 else "回村換裝","ad_revive":can_rev,"note":detail}
		ui.open("result",shelf)
		return
	if not can_rev:later.clear()
	if daily_mode:_daily_progress("daily",1)
	var before_tasks:=int(wardrobe.purse.gold)
	if not can_rev:_daily_progress("kills",kills)
	var task_gain:=int(wardrobe.purse.gold)-before_tasks
	var receipt:Dictionary={} if can_rev else camp.lose(self)
	var earned:=int(receipt.get("up",0))
	if receipt.is_empty() and home_lamp==0 and not daily_mode and kills>0 and not feature_open(1):
		earned=points.trip(0.2)
		wardrobe.now_level=OLD.ilv(points.level)
	_refresh_skills()
	_save()
	var who:String=hero.last_source
	if who=="":who=str(plan.get("boss","首領")) if boss else "圍上來的怪"
	var hint:="出手前往側邊翻，再反擊。"
	if hero.hazard_hit:hint="先離開地上的亮區，再回頭打。"
	elif boss and boss.kind=="oni":hint="等石鬼低頭，翻到石柱後面。"
	elif hero.last_far:hint="看到遠攻起手就橫移，別往後退。"
	elif run_n==7:hint="等第一隻落地再翻滾。"
	var note:String=receipt.get("note","升到 %d 級。"%points.level if earned>0 else "")
	if points.unused()>0:note+="　回村還能配 %d 點。"%points.unused()
	shelf={"title":"倒下了","text":"%s　%s\n%s"%[who.left(7),hint,_income_line(int(receipt.get("gold",0)),task_gain)],"id":"prepare_u1","button":"先配點" if points.unused()>0 else "換裝強化","home_btn":true,"ad_revive":can_rev,"note":note}
	ui.open("result",shelf)

func to_screen(p:Vector2) -> Vector2:
	return (p-cam.position)*cam.zoom.x+ui.view*.5

func _eye() -> Vector2:
	var v:=get_viewport_rect().size/cam.zoom.x
	var m:float=room.metre(hero.spot)
	var p:=hero.position-Vector2(0,m*.95)
	if ui.page in SIDE:p.x+=v.x*(.31 if ui.page=="gear" else .22)
	elif ui.page=="result":p.x+=v.x*.18
	elif boss and mode=="boss" and boss.state!="wait" and boss.alive:
		var fit:=_boss_fit()
		p=Vector2(fit.x,fit.y)
		p.x=clampf(p.x,hero.position.x-v.x*.23,hero.position.x+v.x*.27)
		p.y=clampf(p.y,hero.position.y-v.y*.36,hero.position.y+v.y*.15)
	elif mode=="room" and hero.moving:
		var ahead:Vector2=room.to_px(hero.spot+hero.facing)-room.to_px(hero.spot)
		p+=ahead.normalized()*v.y*.108*clampf(hero.speed/hero.SPEED,0.0,1.0)
	if mode=="room" and ui.page=="":
		var pressure:=0.
		for f in foes:
			if f.alive and f.spot.distance_squared_to(hero.spot)<49.:
				var delta:Vector2=f.position-hero.position
				if delta.y>0:pressure=maxf(pressure,clampf(delta.y/v.y*5.,0.,1.))
		p.y+=v.y*(.042+.066*pressure)
	var s:Vector2=room.plane.size
	var eye:=Vector2(clampf(p.x,v.x*.5,s.x-v.x*.5) if v.x<s.x else s.x*.5,clampf(p.y,v.y*.5,s.y-v.y*.5) if v.y<s.y else s.y*.5)
	if mode in ["room","boss"] and ui.page not in SIDE and ui.page!="result":
		eye.x=clampf(eye.x,hero.position.x-v.x*.105,hero.position.x+v.x*.225)
		eye.y=clampf(eye.y,hero.position.y-v.y*.35,hero.position.y+v.y*.12)
		if mode=="boss" and boss and boss.alive and boss.state!="wait":
			eye.y=p.y
	return eye

func _boss_fit() -> Vector3:
	var size:=get_viewport_rect().size
	var h:=size.y/cam.zoom.y
	var top:float=minf(boss.position.y-h*.295,hero.position.y-h*.16)
	var low:float=maxf(hero.position.y,boss.position.y)
	var separation:Vector2=boss.position-hero.position
	var vertical:=.72-(.295 if separation.y<0 else .16)
	var z:=minf(size.x*.56/maxf(1,absf(separation.x)),size.y*vertical/maxf(1,absf(separation.y)))
	return Vector3((hero.position.x+boss.position.x)*.5,(top+low)*.5-h*.05,z)

var punch:=0.0
func _camera(dt:float) -> void:
	var size:=get_viewport_rect().size
	var ratio:=size.x/size.y
	var projected:float=maxf(1,room.to_px(hero.spot).y-room.to_px(hero.spot,2.16).y)*1.105
	var fraction:=.137 if ratio<1.60 else .144 if ratio<1.95 else .14
	var unit:float=PPM*size.y/720.0/float(room.meta.px_per_m)
	var standard:=minf(size.y*fraction/projected,unit*.88)
	var step_factor:=.76 if camera_step==0 else 1.10 if camera_step==2 else .88
	var z:=standard*step_factor
	if mode=="village":z=maxf(size.x/room.plane.size.x,unit*.79*lerpf(1.0,step_factor,.6))
	if mode=="boss" and boss and boss.alive and boss.state!="wait":
		z=minf(z,maxf(standard*.76,_boss_fit().z))
	if ui.page=="gear":z=unit*1.92
	elif ui.page in SIDE:z=unit*1.55
	elif ui.page=="result":z=unit*1.35
	var near:=smoothstep(0,.25,1.25-push_in)*smoothstep(0,.40,push_in) if push_in>0 and push_in<=1.25 else 0.0
	if ui.page!="gear":z*=lerpf(1.0,1.5 if mode=="village" else 1.035,near)
	if not boss and ui.page=="":z*=1.0+minf(.028,punch)
	punch*=exp(-dt*9)
	cam.zoom=Vector2.ONE*(z if dt<=0 or fade<.05 else lerpf(cam.zoom.x,z,1-exp(-dt*7)))
	room.frame_height=size.y/cam.zoom.y
	room.standard_height=size.y/standard
	hero.look.pixel_scale=cam.zoom.x*get_viewport().get_screen_transform().get_scale().x
	if boss:boss.look.pixel_scale=hero.look.pixel_scale
	var e:=_eye()
	cam.position=e if dt<=0 or fade<.05 else cam.position.lerp(e,1-exp(-dt*7))
	cam.offset=kick.limit_length(11.0)/cam.zoom.x

func _process(delta:float) -> void:
	if ad_on:return
	if not stepped:
		var t:=Time.get_ticks_usec()
		tick(minf(delta,.05))
		cost=Time.get_ticks_usec()-t
		return
	var cmd:String=str(JavaScriptBridge.eval("window.__g0_cmd||''",true))
	if cmd!="":
		JavaScriptBridge.eval("window.__g0_cmd=''",true)
		_run_step_cmd(cmd)
	var want:=int(JavaScriptBridge.eval("window.__g0_want||0",true))
	if done<want:
		var many:=mini(want-done,60) if int(JavaScriptBridge.eval("window.__g0_fast||0",true)) else 1
		for i in many:
			AudioDirector.tape_t=done*fixed
			tick(fixed)
			done+=1
		JavaScriptBridge.eval("window.__g0_done=%d;window.__stat=%s;window.__tape=(window.__tape||[]).concat(%s)"%[done,JSON.stringify(stat()),JSON.stringify(AudioDirector.tape)],true)
		AudioDirector.tape.clear()

func _run_step_cmd(_cmd:String) -> void:
	pass

func stat() -> Dictionary:
	var m:=1.0/1048576
	return {"mode":mode,"step":step_i,"page":ui.page,"hp":hero.hp,"boss":boss.hp if boss else -1,"foes":alive(),"seal":seal_on,"loot":loot.get("id",""),"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"tris":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"texture_mb":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)*m,"video_mb":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)*m}
