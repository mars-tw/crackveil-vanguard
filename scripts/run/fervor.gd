extends RefCounted
## 只用實戰時間推進。離開本趟後不帶走增益，也不修改存檔裡的能力。
const INTERVAL:=30.0
const WINDOW:=4.5
var chain:=0
var best:=0
var remaining:=0.0
var next:=INTERVAL
var flare:=0.0
var crit_gap:=0.0
var hits:=0
var rallies:=0
var upgrades:Dictionary={}
var banner:Label
var count:Label
var note:Label
var note_time:=0.0

func reset() -> void:
	chain=0
	best=0
	remaining=0.0
	next=INTERVAL
	flare=0.0
	crit_gap=0.0
	hits=0
	rallies=0
	note_time=0.0
	upgrades.clear()

func reinforce(source:Dictionary,lesson:bool) -> Dictionary:
	# 第一批保留教學數量。只增援本波已有的普通近戰，保留原本遠攻、菁英及同時出手上限。
	if lesson:return source
	var w:=source.duplicate()
	for k in ["hound","r11_m02","r9_m06_scorpion","r9_m08_lizard","crab","r11_m08","r11_m09","r11_m12","r11_m13","r11_m16","r11_m19","r11_m24","r11_m25"]:
		if int(w.get(k,0))<2:continue
		w[k]=int(w[k])+clampi(roundi(float(w[k])*.27),1,4)
		break
	return w

## 等所有房間、路線與增援算完再排隊。不改原表、出怪點、總數或亂數序列。
func formation(line:Array,stage:int) -> Array:
	if line.size()<6:return line
	var counts:Dictionary={}
	for kind in line:counts[kind]=int(counts.get(kind,0))+1
	var limit:=ceili(line.size()*.5)
	# 同類最多佔一半。保留每種原怪至少一隻（包含詞綴持有者），菁英不動。
	var melee:String=["r9_m06_scorpion","r9_m08_lizard","r9_m10_viper"][posmod(stage-1,3)]
	for _i in line.size():
		var source:=""
		var most:=1
		for kind:String in counts:
			if not kind.begins_with("r9_e") and counts[kind]>most:
				source=kind
				most=counts[kind]
		if source.is_empty() or (most<=limit and counts.size()>=3):break
		# 只換成基本表已有的圖集。重裝兵和小怪分開調度，避免把石犬換成盾兵。
		var pool:=[melee,"r9_m07_moth","hound"]
		if source in ["puppet","crab","bearer","heap"]:
			pool=["crab","bearer","puppet"]
		elif source=="crow":
			pool=["r9_m07_moth","hound"]
		var swap:=""
		for partner in pool:
			if partner==source:continue
			if swap=="" or int(counts.get(partner,0))<int(counts.get(swap,0)):swap=partner
		counts[source]-=1
		counts[swap]=int(counts.get(swap,0))+1
	# 先派剩得最多的一種，再穿插其他兵種，避免前半波整排都是同一種怪。
	var result:Array=[]
	var previous:=""
	for _i in line.size():
		var pick:=""
		for kind:String in counts:
			if kind==previous or counts[kind]<=0:continue
			if pick=="" or counts[kind]>counts[pick]:pick=kind
		if pick=="":pick=previous
		result.append(pick)
		counts[pick]-=1
		previous=pick
	return result

func tick(g:Node2D,dt:float) -> void:
	if dt<=0:return
	crit_gap=maxf(crit_gap-dt,0)
	note_time=maxf(note_time-dt,0)
	remaining=maxf(0,remaining-dt)
	if remaining<=0:chain=0
	if not g.in_combat() or g.hero.dead():return
	flare=maxf(0,flare-dt)
	if g.time_used<next or g.daily_mode:return
	next+=INTERVAL
	rallies+=1
	flare=5.0
	g.hero.cool.skill=0.0
	g.r25.battle._cut(60.0)
	if g.spells:
		for key in g.spells.cooldown:g.spells.cooldown[key]=0.0
	g.fx.reveal_pillar(g.hero.spot,Color(1,.54,.17),1.2,.6)
	g.fx.ring(g.hero.spot,3.0)
	g.punch=maxf(g.punch,.024)
	message("招式就緒　直擊傷害 +35%",1.9)
	E.ui.emit("card_pick")

func defeat(g:Node2D) -> void:
	chain+=1
	remaining=WINDOW
	best=maxi(chain,best)
	if chain%10==0:
		g.fx.burst(g.hero.spot,Vector2.ZERO,"bronze",7,1.6,.55)
		g.hero.cool.skill=maxf(0,g.hero.cool.skill-1.0)
		g.r25.battle._cut(1.0)
		if g.spells:
			for key in g.spells.cooldown:g.spells.cooldown[key]=maxf(0,float(g.spells.cooldown[key])-1.0)

func critical(g:Node2D,at:Vector2,dir:Vector2,amount:int) -> void:
	hits+=1
	if crit_gap>0:return
	crit_gap=.18
	g.fx.number(at,amount,true,true)
	# 命中事件已播放火花，暴擊改靠金字、銅屑與頓擊加重手感。
	g.fx.burst(at,dir,"bronze",5,1.6,.3)
	g.punch=maxf(g.punch,.018)
	g.hold=maxf(g.hold,.052)

func treasure(g:Node2D,at:Vector2,tier:int) -> void:
	var dark:=tier>=7
	g.fx.reveal_pillar(at,Color(.88,.56,.15) if dark else Color(1,.36,.08),1.65,.82)
	g.fx.burst(at,Vector2.ZERO,"bronze",14,2.0,1.1)
	g.punch=maxf(g.punch,.032)
	if not dark:message("傳說降臨",2.1)

func upgrade(g:Node2D,card:Dictionary) -> void:
	upgrades[card.move]=str(card.name)
	g.fx.reveal_pillar(g.hero.spot,Color(.4,.86,1),1.25,.68)
	message("招式強化　"+str(card.name),2.2)

func message(value:String,seconds:float) -> void:
	if is_instance_valid(note):note.text=value
	note_time=seconds

func move_fx(g:Node2D,action:String) -> void:
	var p:Vector2=g.hero.spot
	if action=="atk3" and upgrades.has("atk"):
		g.fx.pool(p,.42,Color(1,.45,.12),1.15)
		g.fx.puff(p,-g.hero.facing,4,1.2)
	elif action=="skill" and upgrades.has("skill"):
		g.fx.ring(p,g.growth.val("skill.range",3.2))
	elif action=="dodge" and upgrades.has("dodge"):
		g.fx.pool(p,.32,Color(.21,.72,1),1.5)
		g.fx.puff(p,-g.hero.facing,4,1.0)

func _text(ui:CanvasLayer,size:int,col:Color) -> Label:
	var l:Label=ui.word("",ui.hud,size,ui.serif,col,false)
	l.add_theme_constant_override("outline_size",6)
	l.add_theme_color_override("font_outline_color",Color(.06,.025,.013,.95))
	return l

func draw_hud(g:Node2D) -> void:
	var ui:CanvasLayer=g.ui
	if not is_instance_valid(count):
		count=_text(ui,38,Color(1,.82,.46))
		banner=_text(ui,24,Color(1,.92,.74))
		note=_text(ui,32,Color(1,.75,.37))
	var open:bool=g.mode in ["room","boss"] and ui.page=="" and not g.hero.dead()
	var inside:bool=g.journey.inside()
	count.visible=open and chain>=2 and not inside and not is_instance_valid(ui.prizes.banner)
	banner.visible=open and flare>0 and not inside and ui.tips.is_empty() and not is_instance_valid(ui.prizes.banner) and g.in_combat() and not g.daily_mode and not g.first.quiet(g)
	note.visible=(open or g.hero.dead() and g.rise_pending and ui.page=="") and note_time>0
	if g.hero.dead() and g.rise_pending:note.text="倒下了，馬上原地復活"
	if g.hero.dead() and g.rise_pending:note.visible=true
	var x:float=ui.pad.x+30.0
	if count.visible:
		count.text="%d 連殺"%chain
		count.position=Vector2(x,14)
		count.modulate=Color(1,.73 if chain>=10 else 1.0,.55 if chain>=10 else 1.0,clampf(remaining*1.6,0,1))
		count.scale=Vector2.ONE*(1.0+.12*smoothstep(WINDOW-.18,WINDOW,remaining))
	if banner.visible:
		banner.text="燈火爆發　%d 秒"%ceili(flare)
		banner.position=Vector2(x,79 if count.visible else 22)
		banner.modulate=Color(1,.69,.38)
	if note.visible:
		note.reset_size()
		var space:float=ui.view.x-2*ui.pad.x-668
		note.scale=Vector2.ONE*minf(1,space/maxf(1,note.size.x))
		ui.put(note,Vector2(ui.view.x*.5,177 if g.boss or (is_instance_valid(g.trail.field) and g.room.tasks.has(g.room.map.here)) else 151))
		note.modulate.a=clampf(note_time*3,0,1)
