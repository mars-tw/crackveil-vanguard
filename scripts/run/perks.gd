extends RefCounted
## 成長頁 25 點以上的變化。每一條都要看得到：有光、有裂地、有碎塊，不只是數字。開關在 data/growth.json 的 perk.*。
var game:Node2D
var burn:Dictionary={}         # 怪 → 還燒幾秒
var beat:=0.0
var bolt:=0.0
var shield:=0.0
var shield_wait:=0.0
var stood:=false               # 這一場站起來過沒
var again:=0.0                 # 大招可以再放一次的時間
var half:=false                # 這一次大招是「再放一次」，威力一半
var rushed:=false

func on(k:String) -> bool:
	return game.growth.val("perk."+k,0)>0

func fresh() -> void:
	game.effects.fresh()
	burn.clear()
	shield=0
	shield_wait=0
	stood=false
	again=0
	half=false

## 大招出手的那一刻（整招算一次，不是每一下）
func swung(move:String) -> void:
	game.effects.swung(move)
	if move=="dodge" and shield<=0 and game.growth.val("dodge.shield",0)>0:      # 詞綴「換防」：閃避後一層薄盾
		shield=game.growth.val("dodge.shield",0)
		game.after(2.0+game.growth.val("shield.time",0),func():shield=minf(shield,0.0) if shield<=game.growth.val("dodge.shield",0) else shield)
	if move!="skill":return
	rushed=false
	half=again>0
	again=0
	if on("twice") and not half:      # 專注 100
		again=3.9
		game.after(.9,func():game.hero.cool.skill=0.0)

## 砍中一隻之後
func struck(f:Node2D,amount:int,crit:bool,move:String) -> void:
	game.effects.hit(move,f,crit,amount)
	if crit and on("echo") and f.alive:      # 敏捷 100：暴擊留下殘影，再砍一刀
		game.after(.16,func():
			if is_instance_valid(f) and f.alive:
				f.hurt(int(amount*.6),game.hero.spot,1)
				E.hit.emit(f.spot,game.hero.spot,f.data.stuff,1,1)
				game.fx.wave_at(f.spot))
	if move=="skill" and not f.alive:game.hero.cool.skill=maxf(0,game.hero.cool.skill-game.growth.val("skill.refund",0))
	if move=="skill" and not f.alive and on("blast"):_blast(f.spot,1.9,amount*.5)      # 專注 75：大招打倒的怪再炸一次

## 一招打完，中了幾隻
func landed(move:String,dir:Vector2,n:int,power:float) -> void:
	if move=="skill":
		if n>=3 and on("rush") and not rushed:      # 專注 25
			rushed=true
			game.hero.cool.skill=maxf(0,game.hero.cool.skill-1.0)
	if move=="atk3" and on("roll"):      # 力量 100：地裂一路往前走
		for i in 4:
			var p:Vector2=game.room.keep_inside(game.hero.spot+dir*(2.6+i*1.35),.3)
			game.after(.10+i*.11,func():
				game.fx.crack(p,1.5,.02)
				_blast(p,1.1,power*.45,false))

func _blast(at:Vector2,r:float,dmg:float,burst:=true) -> void:
	if burst:game.fx.slam(at,r)
	else:game.fx.puff(at,Vector2.ZERO,3,.9)
	for f in game.foes:
		if f.alive and f.spot.distance_to(at)<r+f.radius:
			f.hurt(int(dmg),at,2)
			E.hit.emit(f.spot,at,f.data.stuff,1,1)

func skill_power() -> float:
	return .5 if half else 1.0

## 挨打之前：護盾先吃
func soak(amount:float) -> float:
	amount=game.effects.soak(amount)
	if amount<=0 or shield<=0:return amount
	var eat:=minf(shield,amount)
	shield-=eat
	game.fx.puff(game.hero.spot,Vector2.ZERO,2,.7)
	if shield<=0 and on("shatter"):_blast(game.hero.spot,2.6,70)      # 體質 75：護盾破掉會炸開
	return amount-eat

## 倒下時：體質 100，每場一次自己站起來
func stand_up() -> bool:
	if stood or not on("rise"):return false
	stood=true
	return true

func tick(dt:float) -> void:
	again=maxf(0,again-dt)
	shield_wait=maxf(0,shield_wait-dt)
	var h:Node2D=game.hero
	if on("guard") and not h.dead() and shield<=0 and shield_wait<=0 and h.hp<h.hp_max*.3:      # 體質 50
		shield=h.hp_max*.30
		shield_wait=20.0
		game.fx.puff(h.spot,Vector2.ZERO,6,1.0)
		E.ui.emit("card_pick")
	h.look.guard_glow(shield/maxf(1.0,h.hp_max*.30))
	beat+=dt
	if beat>=.5:
		beat=0
		_burn()
	bolt+=dt
	if bolt>=1.8 and on("bolt"):      # 燈火 100：腰燈自己會打怪
		var near:=INF
		var who:Node2D=null
		for f in game.foes:
			var d:float=f.spot.distance_to(h.spot)
			if f.alive and d<6.0 and d<near and (f!=game.boss or f.state!="wait"):
				near=d
				who=f
		if who:
			bolt=0
			game.fx.ember(h.look.point("lamp"),who,func():
				if is_instance_valid(who) and who.alive:
					who.hurt(45,h.spot,1)
					burn[who]=3.0
					E.hit.emit(who.spot,h.spot,who.data.stuff,1,1))

func _burn() -> void:
	if on("sear"):      # 燈火 25：光照到的怪慢慢燒起來
		for f in game.foes:
			if f.alive and f!=game.boss and f.spot.distance_to(game.hero.spot)<2.2*game.growth.val("lamp",1.0):burn[f]=2.0
	for f in burn.keys():
		if not is_instance_valid(f) or not f.alive:
			burn.erase(f)
			continue
		burn[f]-=.5
		f.hp-=4.0*game.growth.val("burn",1.0)
		game.fx.lick(f.spot)
		if f.hp<=0:
			f.hp=1
			f.hurt(5,game.hero.spot,2)
		if on("spread"):      # 燈火 50：燒傷傳給旁邊一隻
			for g in game.foes:
				if g!=f and g!=game.boss and g.alive and not burn.has(g) and g.spot.distance_to(f.spot)<1.6:
					burn[g]=2.0
					break
		if is_instance_valid(f) and burn.has(f) and burn[f]<=0:burn.erase(f)
