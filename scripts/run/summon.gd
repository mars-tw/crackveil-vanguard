extends RefCounted
## 召喚：兩座祭壇。純規則，不碰畫面。機率與次數讀 data/summon.json。
## 看廣告只換「月壇一次加十張券」，抽到的跟打來的同值；中途關掉不扣次數，看完先記帳再抽，抽到一半關掉也不會不見。
var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/summon.json"))
var w:RefCounted
var pity:={"lamp":[0,0],"moon":[0,0]}      # 幾抽沒出 [頂級, 稀有以上]
var day:=0
var ads:=0
var bought:=0
var free:=true                 # 第一次免費
var rng:=RandomNumberGenerator.new()

func _init(wardrobe:RefCounted) -> void:
	w=wardrobe
	rng.randomize()

func dump() -> Dictionary:
	return {"pity":pity,"day":day,"ads":ads,"bought":bought,"free":free}

func load_from(d:Dictionary) -> void:
	for k in d.get("pity",{}):pity[k]=[int(d.pity[k][0]),int(d.pity[k][1])]
	day=int(d.get("day",0))
	ads=int(d.get("ads",0))
	bought=int(d.get("bought",0))
	free=bool(d.get("free",true))

## 舊版的保底進度接著算
func from_old(p:Dictionary) -> void:
	pity.lamp=[int(p.get("lamp_ssr",0)),int(p.get("lamp_sr",0))]
	pity.moon=[int(p.get("moon",0)),int(p.get("moon",0))]

func today(now:int) -> void:
	if now!=day:
		if now<day:return      # 手機時間往回調，不重發
		day=now
		ads=0
		bought=0

func ads_left() -> int:
	return maxi(0,int(book.ad_a_day)-ads)

func can(altar:String,n:=1) -> bool:
	return free and altar=="lamp" and n==1 or int(w.purse.get(book[altar].cost,0))>=n

func buy() -> bool:
	if bought>=int(book.buy_a_day) or w.purse.gold<int(book.buy_gold):return false
	w.purse.gold-=int(book.buy_gold)
	w.purse.ticket+=1
	bought+=1
	return true

## 廣告看完、收到確認才叫這個。先入帳，呼叫的人要馬上存檔
func ad_done() -> bool:
	if ads_left()<=0:return false
	ads+=1
	w.purse.moon+=1
	w.purse.ticket+=int(book.ad_tickets)
	return true

func limited(id:String) -> bool:
	return book.limited.any(func(p):return id.begins_with(p))

func pool(altar:String,rank:int) -> Array:
	var out:=[]
	if altar not in ["lamp","moon"]:return out
	for id in w.r24_altar_book:
		var d:Dictionary=w.r24_altar_book[id]
		var band:=2 if int(d.tier_num)==5 else 1 if int(d.tier_num)==4 else 0
		if band!=rank or d.job not in ["通用",w.active_job]:continue
		if not ResourceLoader.exists("res://art/hero/icons/%s.png"%id):continue
		out.append(id)
	return out

func roll(altar:String) -> int:
	var b:Dictionary=book[altar]
	var p:Array=pity[altar]
	var r:=rng.randf()*100.0
	var rank:=2 if r<float(b.rate[2]) else 1 if r<float(b.rate[2])+float(b.rate[1]) else 0
	if p[0]+1>=int(b.sure_top):rank=2
	elif p[1]+1>=int(b.sure_rare):rank=maxi(1,rank)
	p[0]=0 if rank==2 else p[0]+1
	p[1]=0 if rank>=1 else p[1]+1
	return rank

## 抽 n 次。回傳 [{id, rank, stars, sand}]。重複就升星，滿五星換鍛砂
func draw(altar:String,n:=1) -> Array:
	if n<1 or altar not in ["lamp","moon"] or not can(altar,n):return []
	var pools:Array=[pool(altar,0),pool(altar,1),pool(altar,2)]
	for entries in pools:
		if entries.is_empty():return []
	if free and altar=="lamp" and n==1:free=false
	else:w.purse[book[altar].cost]-=n
	var out:=[]
	for i in n:
		var rank:=roll(altar)
		var list:Array=pools[rank]
		var id:String=w.r24_altar_key(list[rng.randi()%list.size()])
		var got:={"id":id,"rank":rank,"stars":1,"sand":0}
		if id in w.owned:
			var q:Dictionary=w.inst.get(id,{"level":w.items[id].level}).duplicate()
			var s:=int(q.get("stars",1))
			if s<5:
				q.stars=s+1
				q.level=maxi(int(q.get("level",1)),w.now_level)
				w.inst[id]=q
				w._merge(id)
				got.stars=s+1
				if w.worn.values().has(id):w.refresh()
			else:
				got.stars=5
				got.sand=int(book.spare_sand[rank])
				w.purse.sand+=got.sand
		else:w.gain(id)
		out.append(got)
	return out
