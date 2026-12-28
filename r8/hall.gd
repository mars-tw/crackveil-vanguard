extends "res://r8/skin.gd"

const Records = preload("res://r8/records.gd")
const Duel = preload("res://r8/duel.gd")
const Beast = preload("res://r8/beast.gd")
const Hero = preload("res://r8/champion.gd")
const Coop = preload("res://r8/coop.gd")
const Party = preload("res://r8/party.gd")
const TABS := ["無盡裂隙","世界王","協力遠征","成就與稱號"]
const IDS := ["depth","boss","coop","titles"]
const JOBS := ["vanguard","necromancer","storm"]
signal closed
signal class_selected(job:String)
signal world_met(id:String)
signal feedback(event:String)
var client := Coop.new()
var rec:Records
var purse:Dictionary
var job := "vanguard"
var persist:Callable
var page := ""
var tab := 0
var hero:Hero
var enemy:Beast
var duel:Duel
var title_page := 0
var prior := false
var page_rank := 0
var widgets := {}
var party:Party
var axis := Vector2.ZERO
var hand := ""
var end_t := 0.0
var hero_cd := 0.0
var enemy_cd := 0.0
var fx_t := 0.0
var paused := false
var connection_note := "遠征掉寶由伺服器結算。"
var growth:RefCounted
var available := false
var entered_code := ""
var clock_check := 0.0
var day := ""
var save_warning := false
var exit_prompt := false
var battle_stage:Control
var battle_buttons:Dictionary
var battle_wall:TextureRect

func _ready() -> void:
	super()
	add_child(client)
	tap.connect(_press)
	move_stick.connect(_walk)
	client.changed.connect(_changed)
	client.snapshot.connect(_snapshot)

func open(keep:Dictionary,wallet:Dictionary,save:Callable,role:String="vanguard",cloud:Node=null,legacy:RefCounted=null) -> void:
	persist = save
	purse = wallet
	job = role if role in JOBS else JOBS[0]
	rec = Records.new(keep,purse)
	if legacy: rec.import_legacy(legacy)
	if cloud and cloud.token != "": available = client.configure(cloud.host,"",cloud.token)
	_store()
	day = Time.get_date_string_from_system(false)
	menu(0)

func _store() -> void:
	if persist.is_valid():
		var ok:Variant = persist.call()
		save_warning = ok is bool and not ok

func _portrait(at:Vector2, factor:float) -> void:
	var shadow := image_at("fx/glow",at.x-150,at.y-44,300,90)
	shadow.modulate = Color(0.01,0.01,0.03,0.97)
	hero = Hero.new()
	stage.add_child(hero)
	hero.position = at
	hero.scale = Vector2.ONE*factor
	hero.set_process(false)
	hero.setup(job)

func _opponent(id:String,at:Vector2,height:float) -> void:
	var shadow := image_at("fx/glow",at.x-200,at.y-54,400,108)
	shadow.modulate = Color(0,0,0.03,1)
	enemy = Beast.new()
	stage.add_child(enemy)
	enemy.position = at
	enemy.setup(id,height)

func _reset(where:String,room:="") -> void:
	page = where
	hero = null
	enemy = null
	party = null
	widgets.clear()
	backdrop(room)

func _header() -> void:
	button("back","返回",36,26,138,61)
	var tag := rec.title()
	label(tag if tag!="" else "星燈村",196,27,296,56,28,GOLD,true,true)
	image_at("ui/coin",835,32,44,44)
	label(str(int(purse.get("gold",0))),887,28,164,50,25,IVORY,false,true)
	image_at("ui/sand",1056,32,44,44)
	label(str(int(purse.get("sand",0))),1108,28,147,50,25,IVORY,false,true)
	for i in TABS.size():
		button(IDS[i],TABS[i],50+i*298,625,282,71,"on" if tab == i else "off",27)
	image_at("ui/panel",586,97,650,500)

func menu(which:int,note:="") -> void:
	tab = which
	_reset(IDS[tab])
	_header()
	if tab < 3:
		var style:Dictionary = Duel.STYLES[job]
		label(TABS[tab],58,98,480,78,51,GOLD,true)
		if tab != 1:
			_portrait(Vector2(301,497),1.65)
		else:
			_opponent(rec.boss_info().id,Vector2(300,491),302)
		if tab != 2 or client.state == "idle":
			button("job","換職業　"+style.name,123,520,355,67,"side",25)
		else:
			label(style.name,100,520,396,64,28,GOLD,true)
	if save_warning: note = "無法存檔，請確認剩餘空間後按返回重試。"
	match tab:
		0: _depth(note)
		1: _world(note)
		2: _lobby()
		3: _feats()

func _heading(text:String) -> void:
	label(text,616,136,590,64,37,GOLD,true)

func _depth(note:String) -> void:
	var row := rec.floor_info()
	var i := (int(row.floor)-1)%5
	_heading("第 %d 層　%s" % [row.floor,Duel.NAMES[i]])
	label("敵人生命  %d　　　攻擊  %d" % [row.hp,row.attack],620,212,580,49,26)
	image_at("ui/coin",742,277,48,48)
	label("+%d"%row.gold,795,271,123,58,30,GOLD,false,true)
	image_at("ui/sand",958,277,48,48)
	label("+%d"%row.sand,1014,271,126,58,30,SEA,false,true)
	label(note if note!="" else "每下一層，敵人更強，金幣和鍛砂更多。",618,346,586,43,24,SEA if note!="" else IVORY)
	label("可在層間休息。倒下或週一換榜，從頭再來。",614,394,594,40,22,COOL)
	button("board","本機週榜",640,470,207,77)
	button("descend","下到第 %d 層"%row.floor,862,466,322,85,"gold",28)

func _world(note:String) -> void:
	var b := rec.boss_info()
	_heading("%s　今日傷害 %d"%[b.name,b.damage])
	label("每場 30 秒，三職傷害一起算。",618,198,586,42,23,COOL)
	for i in b.tiers.size():
		var tier:Dictionary = b.tiers[i]
		var y:int = 244+i*43
		var ready:bool = b.damage >= tier.goal
		label("%d 傷害"%tier.goal,660,y,151,41,22,IVORY,false,true)
		label("%d 金幣　%d 鍛砂"%[tier.gold,tier.sand],815,y,227,41,22,IVORY)
		label("已領" if tier.claimed else ("可領" if ready else "未達標"),1059,y,120,41,22,SEA if ready else COOL)
	var tip := "午夜換王，沒領的獎勵會留下。"
	if b.carried > 0: tip = "還有 %d 份先前的獎勵，一起領回。"%b.carried
	label(tip if note=="" else note,618,420,586,40,22,COOL if note=="" else SEA)
	if b.ready > 0:
		button("claim","領 %d 份獎勵"%b.ready,643,475,243,72,"gold",24)
		button("challenge","再戰一場",904,475,271,72)
	else:
		button("challenge","挑戰世界王",727,469,364,82,"gold",28)

func _board() -> void:
	_reset("board")
	var rows := rec.board(prior)
	image_at("ui/panel",182,50,916,623)
	label("無盡裂隙　%s本機榜"%("上週" if prior else "本週"),245,92,790,67,39,GOLD,true)
	label("每趟取最深一層，同層比總用時。每週一換榜。",232,169,816,40,24,COOL)
	var veteran := rec.legacy_info()
	if veteran and maxi(int(veteran.dungeon),maxi(int(veteran.spire),int(veteran.boss)))>0:
		label("舊紀錄　地宮 %d 層　高塔 %d 層　世界王 %d 勝"%[veteran.dungeon,veteran.spire,veteran.boss],241,508,798,37,21,GOLD)
	if rows.is_empty(): label("通過第一層，就能留下紀錄。",221,319,838,65,30)
	for i in range(page_rank*5,mini(page_rank*5+5,rows.size())):
		var row:Dictionary = rows[i]
		var y := 225 + (i%5)*57
		label("%02d"%(i+1),264,y,85,51,27,GOLD,true)
		label(Duel.STYLES[row.job].name,367,y,233,51,26)
		label("第 %d 層"%row.floor,615,y,181,51,26,SEA)
		label("%.2f 秒"%(float(row.ms)/1000),813,y,205,51,25)
	button("back","返回",258,552,180,69)
	button("week","看本週" if prior else "看上週",528,552,224,69)
	if rows.size()>5: button("flip","前五名" if page_rank else "後五名",823,552,191,69)

func _feats() -> void:
	var rows := rec.achievements()
	var unlocked := rows.filter(func(row): return row.unlocked).size()
	label("成就與稱號",58,103,480,78,49,GOLD,true)
	_portrait(Vector2(307,483),1.46)
	image_at("hero/icons/moon_crown",111,507,78,78)
	label("解鎖 %d / %d"%[unlocked,rows.size()],189,508,270,70,32,IVORY,true)
	for j in range(title_page*3,mini(rows.size(),title_page*3+3)):
		var a:Dictionary = rows[j]
		var y := 147+(j%3)*109
		label(a.name+"　"+a.title,639,y,390,43,25,GOLD,true,true)
		label(a.desc,640,y+44,391,42,20,COOL,false,true)
		if a.unlocked:
			button("title_"+str(j),"卸下" if a.equipped else "佩戴",1039,y+12,145,61,"side" if a.equipped else "gold",23)
		else:
			label("%d / %d"%[a.count,a.goal],1032,y+14,151,55,22,IVORY)
	var count := ceili(rows.size()/3.0)
	button("prev","上一頁",657,489,177,64)
	label("%d / %d"%[title_page+1,count],842,489,139,63,24)
	button("next","下一頁",986,489,177,64)

func _lobby() -> void:
	_heading("雙人到四人　守住四波")
	var state := client.state
	var msg := client.message
	if not available: msg = "請先到設定開啟雲端備份。"
	elif msg=="": msg = "開房後，把八碼房號告訴隊友。"
	label(msg,617,211,582,45,23,SEA if available else RED)
	if not available: return
	if state=="idle":
		button("host","建立房間",730,275,360,81,"gold",28)
		image_at("ui/tab_off",649,392,302,77)
		code_box = LineEdit.new()
		code_box.placeholder_text = "輸入八碼房號"
		code_box.text = entered_code
		code_box.max_length = 12
		code_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_box.position = Vector2(660,398)
		code_box.size = Vector2(280,62)
		code_box.add_theme_font_override("font",regular)
		code_box.add_theme_font_size_override("font_size",24)
		for s in ["normal","focus","read_only"]: code_box.add_theme_stylebox_override(s,StyleBoxEmpty.new())
		code_box.text_changed.connect(func(t): entered_code = t)
		code_box.text_submitted.connect(func(t): client.join(t,job))
		stage.add_child(code_box)
		button("join","加入隊伍",972,394,197,72)
	elif state=="lobby":
		image_at("ui/ic_lantern",691,266,64,64)
		label(client.code,625,268,571,72,46,GOLD,true)
		var players:Array = client.frame.players
		var n := players.filter(func(p): return p.online).size()
		label("已到 %d 人　最多 4 人"%n,620,339,580,51,25)
		if client.can_start(): button("start","一起出發",890,412,273,76,"gold")
		button("leave","退隊",662,415,197,68)
	else:
		if state=="disconnected" and client.code!="":
			label(client.code,626,262,566,58,35,GOLD)
			button("reconnect","重新連線",891,365,272,74,"gold")
		elif state=="result":
			var reward:Variant = client.frame.get("reward")
			var payout := "這場沒有遠征獎勵。"
			if reward is Dictionary:
				if reward.get("reason","")=="daily_limit": payout = "今日已領滿。"
				elif reward.get("item") is Dictionary:
					payout = "遠征背包收到%s。"%str(reward.item.get("name","戰利品")).left(15)
			label(payout,620,273,580,54,23)
		button("leave","返回",670,364,190,73)
	label(connection_note,626,507,570,43,21,COOL)

func _changed() -> void:
	if not is_inside_tree() or tab != 2: return
	if client.state=="battle":
		_multiplayer()
	else:
		if client.state=="result" and client.frame.get("result") in ["win","lost"]:
			rec.confirm_coop()
			_store()
		menu(2)

func _walk(pos:Vector2,released:bool) -> void:
	if not party: return
	axis = Vector2.ZERO if released else pos
	widgets.knob.position = Vector2(144,582)+axis*52
	client.steer(axis)

func _multiplayer() -> void:
	_reset("live","mirror")
	axis = Vector2.ZERO
	party = Party.new()
	stage.add_child(party)
	party.setup(job,client.pilot_id)
	widgets.top = label("",280,26,720,70,35,GOLD,true)
	widgets.top.z_index = 610
	widgets.note = label("往任一方向滑動，放開就停。",355,588,402,52,22)
	label(connection_note,35,26,276,56,19,SEA)
	button("back","離隊",1085,26,150,62)
	widgets.dash = button("dodge","閃避",795,566,179,86)
	widgets.cast = button("cast","大招",987,554,254,110,"gold",29)
	image_at("ui/stick_base",89,527,174,174)
	widgets.knob = image_at("ui/stick_knob",144,582,64,64)
	can_walk = true

func _snapshot(data:Dictionary) -> void:
	if page != "live" or not party: return
	party.paint(data)
	widgets.top.text = "第 %d 波　剩 %d 秒"%[int(data.wave),ceili(float(data.left)/1000.0)]
	for a in data.actors:
		if a[0] == client.pilot_id:
			widgets.dash.text = "閃避" if a[9]<=0 else "%.1f 秒"%(float(a[9])/1000)
			widgets.cast.text = "大招" if a[10]<=0 else "%.1f 秒"%(float(a[10])/1000)

func _begin(boss:bool) -> void:
	var battle := rec.start_boss(job) if boss else rec.start_floor(job)
	if not battle.get("ok",false): return
	duel = Duel.new(battle,job,growth)
	if boss: world_met.emit(duel.kind)
	_reset("fight","throne" if boss else ["forge","mirror","throne"][(int(battle.floor)-1)%3])
	hero_cd = 0
	enemy_cd = 0
	fx_t = 0
	end_t = 0
	paused = false
	var title := ("世界王" if boss else "第 %d 層"%battle.floor)+"　"+duel.foe_name
	label(title,290,16,700,61,37,GOLD,true).z_index = 6
	widgets.enemy = label("",290,77,700,47,28)
	widgets.alert = label("",315,127,650,49,26,RED)
	widgets.enemy.z_index = 6
	widgets.alert.z_index = 6
	_opponent(duel.kind,Vector2(771,456),250 if boss or int(battle.get("floor",0))%5==0 else 194)
	_portrait(Vector2(505,487),1.04)
	widgets.flash = image_at(duel.style.fx,618,272,271,181)
	widgets.flash.hide()
	widgets.hit = label("",666,194,244,75,46,GOLD,true)
	widgets.pain = label("",311,247,225,59,32,RED,true)
	widgets.vital = label("",67,542,427,50,26,IVORY,true,true)
	image_at("ui/hp_frame",68,596,341,36)
	var hp := TextureProgressBar.new()
	hp.texture_progress = load(ART+"ui/hp_fill.png")
	hp.nine_patch_stretch = true
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp.position = Vector2(84,605)
	hp.size = Vector2(309,18)
	hp.max_value = duel.style.hp
	stage.add_child(hp)
	widgets.hp = hp
	label(duel.style.tip,59,635,455,52,22,COOL,false,true)
	widgets.dash = button("dodge","閃避",713,574,194,86,"side",28)
	widgets.cast = button("cast",duel.style.skill,920,559,309,112,"gold",28)
	var icon := image_at(duel.style.art,957,587,56,56)
	var crop := ShaderMaterial.new()
	crop.shader = preload("res://shaders/skill_icon.gdshader")
	crop.set_shader_parameter("mask_tex",preload("res://art/fx/disc.png"))
	icon.material = crop
	button("back","暫停",1079,26,157,60)
	_stats()

func _stats() -> void:
	var d := duel
	widgets.enemy.text = ("傷害 %d　剩 %d 秒"%[d.dealt,ceili(maxf(0,Duel.LIMIT-d.time))]) if d.boss else "生命  %d / %d"%[int(d.info.hp)-d.dealt,d.info.hp]
	widgets.vital.text = "%s　%d / %d"%[d.style.name,d.hp,d.style.hp]
	widgets.hp.value = d.hp
	widgets.dash.text = "閃避" if d.dodge_cd<=0 else "%.1f 秒"%d.dodge_cd
	widgets.cast.text = ("已準備" if d.queued else d.style.skill) if d.cooldown<=0 else "%.1f 秒"%d.cooldown
	var hint := "自動攻擊　看準時機閃避"
	if d.shield: hint = "旋斬護身"
	if d.charged: hint = "下一刀帶雷"
	if d.phase != "": hint = "敵人蓄力　準備閃避"
	if d.safe > 0: hint = "閃避中"
	widgets.alert.text = hint if d.end=="" else {"win":"守衛倒下了","time":"時間到","down":"力竭倒下"}[d.end]
	widgets.alert.add_theme_color_override("font_color",RED if d.phase!="" and d.safe<=0 else IVORY)

func _step(dt:float) -> void:
	if duel.end != "":
		end_t -= dt
		if end_t<=0: _finish()
		return
	hero_cd -= dt
	enemy_cd -= dt
	fx_t -= dt
	if fx_t<=0:
		widgets.flash.hide()
		widgets.hit.text = ""
		widgets.pain.text = ""
	elif fx_t<0.18: widgets.flash.hide()
	if hero_cd<=0 and hand!="":
		hero.pose("idle",true,0)
		hand = ""
	if enemy_cd<=0 and enemy.action!="idle": enemy.pose("idle")
	for e in duel.tick(dt):
		match e[0]:
			"attack","skill":
				hand = e[0]
				hero_cd = e[1]
				hero.pose(hand,true,hero_cd)
			"tell","strike":
				if duel.boss:feedback.emit("tell" if e[0]=="tell" else "struck")
				enemy_cd = e[1]
				enemy.pose("tell" if e[0]=="tell" else "attack",enemy_cd)
			"hit":
				widgets.hit.text = str(e[1])
				widgets.flash.show()
				fx_t = 0.38
				if duel.phase=="" and enemy.action!="attack":
					enemy.pose("hurt",0.26)
					enemy_cd = 0.26
				feedback.emit("hit")
			"hurt","block":
				widgets.pain.text = "擋下" if e[0]=="block" else "-"+str(e[1])
				fx_t = 0.4
				if e[0]=="hurt" and duel.contact<0:
					hand = "hurt"
					hero_cd = 0.24
					hero.pose(hand,true,hero_cd)
	if duel.end!="":
		end_t = 1.2
		if duel.end=="win": enemy.pose("death",1.14)
		elif duel.end=="down": hero.pose("death",true,1.14)
		feedback.emit(duel.end)
	_stats()

func _pause(confirm:=false) -> void:
	if duel.end!="": return
	paused = true
	if page=="fight":
		battle_stage = stage
		battle_buttons = buttons
		battle_wall = wall
		stage.hide()
		stage = null
		buttons = {}
	page = "pause"
	backdrop()
	image_at("ui/panel",230,108,820,508)
	label("要結束這場戰鬥嗎？" if confirm else "暫停",266,161,748,74,41,GOLD,true)
	var tip := "已造成的傷害會算進今天的紀錄。" if duel.boss else "撤退後從第一層重來，已領獎勵會留下。"
	label(tip,269,264,742,69,26)
	label("本場傷害  %d"%duel.dealt,268,342,744,55,27,COOL)
	exit_prompt = confirm
	button("stop","確定結算" if confirm else "結束這場",322,455,276,90)
	button("resume","繼續戰鬥",634,449,329,99,"gold",28)

func _finish() -> void:
	var d := duel
	var note := ""
	if d.boss:
		var score := rec.finish_boss(d.info.token,d.dealt)
		note = "本場打出 %d 點傷害。"%score.dealt
	else:
		var r := rec.finish_floor(d.info.token,d.end=="win",maxi(1,int(d.time*1000)))
		note = "第 %d 層通過，獲得 %d 金幣、%d 鍛砂。"%[r.floor,r.gold,r.sand] if r.won else "這趟走到第 %d 層。已領獎勵都在。"%r.floor
	duel = null
	paused = false
	_store()
	menu(tab,note)

func _resume() -> void:
	canvas.remove_child(stage)
	stage.queue_free()
	stage = battle_stage
	stage.show()
	wall = battle_wall
	buttons = battle_buttons
	for k in buttons: _highlight(k,false)
	battle_stage = null
	battle_buttons = {}
	held.clear()
	layout()
	delay = 0.35
	page = "fight"
	paused = false

func _back() -> void:
	match page:
		"fight": _pause()
		"pause": _resume()
		"board": menu(0)
		"live":
			can_walk = false
			client.steer(Vector2.ZERO)
			page = "quit_party"
			party = null
			hero = null
			backdrop()
			image_at("ui/panel",245,144,790,437)
			label("離開隊伍？",270,196,740,71,37,GOLD,true)
			label("隊友會繼續戰鬥。這場不計入本機成就。",270,296,740,50,25)
			button("leave","離隊",355,405,240,80)
			button("return","繼續遠征",638,405,282,80,"gold")
		"quit_party": _multiplayer()
		_:
			if tab==2 and client.state!="idle": client.leave()
			else:
				_store()
				if save_warning:
					menu(tab)
					return
				visible = false
				closed.emit()

func _press(key:String) -> void:
	feedback.emit("tap")
	if key in IDS:
		var dest := IDS.find(key)
		if dest==tab: return
		if tab==2 and client.state!="idle":
			client.leave()
		menu(dest)
	elif key.begins_with("title_"):
		var item:Dictionary = rec.achievements()[int(key.trim_prefix("title_"))]
		if rec.equip("" if item.equipped else item.id):
			_store()
			menu(3)
	else:
		match key:
			"back": _back()
			"job":
				job = JOBS[(JOBS.find(job)+1)%JOBS.size()]
				class_selected.emit(job)
				menu(tab)
			"board":
				page_rank = 0
				prior = false
				_board()
			"week":
				page_rank = 0
				prior = not prior
				_board()
			"flip":
				page_rank = 1 - page_rank
				_board()
			"prev","next":
				title_page = posmod(title_page+(1 if key=="next" else -1),ceili(rec.achievements().size()/3.0))
				menu(3)
			"claim":
				var payment := rec.claim_boss()
				_store()
				menu(1,"領到 %d 金幣、%d 鍛砂。"%[payment.gold,payment.sand] if payment.ok else "")
			"descend","challenge": _begin(key=="challenge")
			"cast":
				if party: client.steer(axis,false,true)
				elif duel: duel.cast()
			"dodge":
				if party: client.steer(axis,true,false)
				elif duel and duel.dodge() and duel.contact<0:
					hand = "dodge"
					hero_cd = 0.53
					hero.pose(hand,true,hero_cd)
			"stop":
				if exit_prompt:
					_resume()
					_finish()
				else: _pause(true)
			"resume": _resume()
			"return": _multiplayer()
			"host": client.host(job)
			"join": client.join(entered_code,job)
			"leave": client.leave()
			"start": client.start()
			"reconnect": client.reconnect()

func _notification(what:int) -> void:
	if not visible or not is_instance_valid(stage): return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if page=="fight": _pause()
		elif page=="live": _walk(Vector2.ZERO,true)
		held.clear()
		walk_id = -1
		for k in buttons: _highlight(k,false)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST: _back()

func _process(delta:float) -> void:
	advance(minf(delta,0.1))

func advance(dt:float) -> void:
	if not visible or not rec: return
	delay = maxf(0,delay-dt)
	clock_check -= dt
	if clock_check<=0 and page in ["depth","boss","board"]:
		clock_check = 1.0
		var now := Time.get_date_string_from_system(false)
		if now!=day:
			day = now
			rec.floor_info()
			_store()
			if page=="board":
				page_rank = 0
				_board()
			else: menu(tab)
	if paused: return
	if page=="fight": _step(dt)
	if hero: hero.advance(dt)
	if enemy: enemy.advance(dt)
	if party: party.advance(dt)
