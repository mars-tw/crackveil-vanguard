extends RefCounted
## 自動實玩：只動搖桿和按鍵，走玩家同一條路。給測試和錄影用。
var game:Node2D
var t:=0.0
var wait:=0.0
var log:Array=[]
var dull:=0.0
var seen:=""
var tour_t:=0.0
var tour:=[[3.0,"gear"],[1.8,"fit"],[2.6,"dress:fast"],[2.8,"junk"],[2.4,"sell:gold"],[2.6,"restore"],[2.2,"close"]]

func _tap(id:String) -> void:
	var r:Rect2=game.ui.rect_of(id)
	if r.size==Vector2.ZERO:return
	game.ui.press(r.get_center(),7)
	game.ui.release(r.get_center(),7)
	wait=.7

func tick(dt:float) -> void:
	t+=dt
	wait-=dt
	var ui:Node=game.ui
	var h:Node2D=game.hero
	ui.stick=Vector2.ZERO
	if game.fade<1 or game.fade_to<1:return
	if ui.page!=seen:      # 新的一頁先看一下再按
		seen=ui.page
		wait=0.0
	if game.home_lamp>0 and game._query("tour")!="" and game.mode=="village":      # 回村後示範裝備頁
		tour_t+=dt
		if tour.size() and tour_t>tour[0][0]:
			_tap(tour[0][1])
			tour.remove_at(0)
			tour_t=0.0
		return
	match ui.page:
		"home":
			if wait<(-9.0 if game.home_lamp>0 else -2.0):_tap("go")      # 回村先聽他們講完
			return
		"cards":
			if wait<-1.4:
				for b in ui.buttons:
					if str(b.id).begins_with("card:"):
						_tap(b.id)
						break
			return
		"welcome","gift":
			if wait<-2.0:_tap("close")
			return
		"ritual":
			if wait<-2.0:_tap("ritual_ok")
			return
		"loot":
			if wait<-1.6:
				var lid:String=str(game.loot.get("id",""))
				var is_u:bool=lid!="" and game.wardrobe.is_unid(lid)
				if is_u and int(game.wardrobe.purse.get("scroll",0))<=0:_tap("later")
				else:_tap("wear")
			return
		"result":
			if wait<-2.0:_tap(ui.buttons.filter(func(b):return b.page)[0].id)
			return
	if game.mode=="village" or h.dead():return
	var to:=Vector2.ZERO
	var live:Array=game.foes.filter(func(f):return f.alive)
	live.sort_custom(func(a,b):return a.spot.distance_to(h.spot)<b.spot.distance_to(h.spot))
	var near:=live.filter(func(f):return f.spot.distance_to(h.spot)<3.0)
	var burn:Array=game.oil.filter(func(q):return q.p.distance_to(h.spot)<1.5)
	if burn.size():to=h.spot-burn[0].p+Vector2(.1,.05)
	elif game.boss and game.boss.alive:
		var b:Node2D=game.boss
		var gap:Vector2=b.spot-h.spot
		if b.state=="wait":to=gap
		elif b.state=="slam" and b.t>.35:
			var c:Vector2=b.spot+b.face*1.9
			to=h.spot-c
			if to.length()<.3:to=Vector2.RIGHT
			if b.t>.55 and to.length()<3.8 and h.cool.dodge<=0:h.dodge(to)
			if to.length()>4.4:to=Vector2.ZERO
		elif b.state=="sweep" and b.t>.4 and b.t<1.1:
			to=-gap
			if b.t>.8 and h.cool.dodge<=0:h.dodge(-gap.orthogonal())
		elif b.state in ["ready","charge"]:
			to=gap.orthogonal()
			if b.state=="charge" and gap.length()<4.5:h.dodge(gap.orthogonal())
		else:
			to=gap
			if h.spot.y>b.spot.y-.9 and gap.length()<4.5:to=b.spot+Vector2(2.6*signf(-gap.x+.01),-2.4)-h.spot      # 站到牠前面打，不躲在背後
			if gap.length()<3.6 and h.cool.skill<=0:game.cast_skill(1,gap)
	elif not game.loot.is_empty():to=game.loot.at-h.spot
	elif game.mode=="room" and game.done_room and game.owed:to=Vector2.ZERO
	elif game.mode=="room" and game.done_room:to=game.room.door_step()-h.spot
	elif game.mode=="room":
		var open:String=game.plan.rooms[game.step_i].open
		var danger:=live.filter(func(f):return f.state=="tell" and f.t>f.data.tell*.55 and f.spot.distance_to(h.spot)<float(f.data.get("leap",f.data.reach))+.4)
		if danger.size()>=1 and h.cool.dodge<=0:h.dodge((h.spot-danger[0].spot).orthogonal())
		if near.size()>=4 and h.cool.skill<=0:_tap("skill")
		if open=="flame":
			var d:Dictionary=game.plan.rooms[game.step_i]
			to=(game.room.fires[int(d.to)] if game.carrying>0 else game.room.fires[int(d.from)])-h.spot
		elif open=="cold" and game.room.cold.size():to=game.room.fires[game.room.cold[0]]-h.spot
		elif near.size():to=near[0].spot-h.spot
		elif open=="guard" and h.spot.distance_to(game.seal_spot())>2.0:to=game.seal_spot()-h.spot
		elif open=="bell" and game.bell_hp>0:
			var b:=Vector2(game.room.meta.bell[0],game.room.meta.bell[1])
			to=b-h.spot
		elif game.seal_on and live.size()<=2:to=game.seal_spot()-h.spot
		elif live.size() and open!="guard":to=live[0].spot-h.spot
		if open=="guard" and h.spot.distance_to(game.seal_spot())>2.4 and near.size()<3:to=game.seal_spot()-h.spot
	if to.length()>.12:
		var d:=to.normalized()
		# 撞到東西就繞一下
		var was:Vector2=h.get_meta("was",Vector2.ZERO)
		dull=dull+dt if h.moving and was.distance_to(h.spot)<.02 else maxf(0,dull-dt*2)
		h.set_meta("was",h.spot)
		if dull>.25:d=d.rotated(1.3 if int(t*.5)%2==0 else -1.3)
		ui.stick=Vector2(d.x,-d.y)
