extends RefCounted
## 章節事件只送玩家真的做過的事。給畫面的資料只有當下能讀的句子及可用動作。
const Hints := preload("res://r26/hints.gd")
# 關卡、地景、傳聞、現場文字、旅人的一句話、獎勵類別、名稱
const BOOK := {
	"lamps":[[1],"beacon","有人收攤後還在換燈芯。","燈販的帳簿寫著「柳枝先開市，薔薇賣到午，獅子最後收攤。」",
		"看燈罩上的花紋，攤販點燈跟著開市的順序走。","items","霧銀線"],
	"fresco":[[2],"archive","牆上的哨兵從來不換班。","壁畫裡三名哨兵都淋著雨，唯獨吹笛那位，帽簷底下連一滴水都沒有。石牆上有三頂能按的帽子。",
		"守塔人說，下雨天還能吹出聲音的那位，帽子底下能藏東西。","hidden","牽沙人"],
	"rain":[[3],"d03","鐘樓每分鐘漏一次水。","碑上刻著「乾時拒客，雨急迎賓。」漏壺每分鐘翻一次，最後十五秒像倒水似的。",
		"等漏壺剩十五秒，聽到雨打在銅門上再拉門環。","titles","雨天也營業"],
	"pages":[[1,3,4],"archive","廢城、墓園和叢林的怪身上都有紙屑。","製圖師留了張字條「從井口出發，沿著水走到海。舊市、石階和紫晶洞的怪各搶走我一頁。」",
		"先看井口那張，紙邊的小溪要接到另一張的小溪，最後才是海。","street","缺了一筆的街"],
	"wall":[[3],"break_stone","墓園的泥水匠少砌了幾塊磚。","隔壁石牆敲起來很實，這面卻空空的。粉筆留了三個拳印。",
		"空心磚上有三層灰，打一次掉一層。","skins","碎月肩甲"],
	"letter":[[4,7],"merchant","浮空島上有人每天等信。","樹洞裡有封信。「風帆島，補帆師阿滿收。寄件人是你那個怕高的弟弟。」",
		"從翡翠樹冠帶走信，在風帆島找手上拿著針的阿滿。","titles","順風郵差"],
	"mercy":[[5],"ghost","沉水迴廊有隻不咬人的傢伙。","守井人說「白尾獸帶路從不收錢，倒是好幾次差點收了一刀。讓牠平安走到對岸吧。」",
		"在井邊遇見白尾獸，收起刀跟過橋，別碰牠。","hidden","沉井娘"],
	"echo":[[6],"bell","礦工聽過自己的腳步聲從後面追來。","出入口吊著三雙舊靴。「走到鐘前，別急著下井。每回走回門邊，就有一雙跟你回家。」",
		"鐘和門檻之間走三趟，每次都得踩回門檻。","titles","回頭客"],
	"ember":[[6,9],"forge","有人拿著一團火走上冰湖。","爐邊有個空燈籠。「替湖心的火盆留一顆火種，只有火系招式點得著。」",
		"用火系招式點燃深井火盆，把裝著火種的燈籠帶到湖心霜眼。","skins","冰焰提燈"],
	"cargo":[[7],"c02","碎石島的秤從沒秤過人。","風帆掛著七斤的錨，另一頭空著。三口貨箱各有一個，搬到兩頭一樣重，船就靠岸。",
		"錨有七斤，把二斤和五斤兩箱留下來就好。","items","雲港通行證"],
	"stars":[[8],"altar","守塔人說他每晚看見兩個北方。","星盤按東、南、西、北順時針轉。穹頂上，長針指著日落的地方，短針背對正午的太陽。牆上刻著「正午在南」。",
		"長針對西，短針對北，再扣緊星盤。","hidden","漏刻師"],
	"mirror":[[9,10],"altar","御苑裡的獸像，曾在湖底排過隊。","薄冰底下是一排倒影。由左到右，兔子、燕子、鹿。湖邊的字說「御苑那面鏡子把左右顛倒了。」",
		"在藍冰裂谷抄下倒影，再到御苑花廊，從最後一隻往前讀。","skins","倒影冠"]
}
const PAGES := {"1":"溪接橋","3":"橋通海","4":"井入溪"}
const STARS := ["東","南","西","北"]
const HIDDEN := {2:"fresco",5:"mercy",8:"stars"}
const ZONES := {"lamps":0,"fresco":1,"rain":2,"pages":1,"wall":0,"letter":2,"mercy":1,"echo":0,"ember":2,"cargo":1,"stars":2,"mirror":1}

var state: Dictionary
var progress: Dictionary
var hints: RefCounted

func _init(shared: Dictionary) -> void:
	state = shared
	for key in ["items","skins","titles","puzzles","hidden"]:
		if not state.get(key) is Dictionary: state[key] = {}
	progress = state.puzzles
	hints = Hints.new(state)

func _row(id: String) -> Dictionary:
	if not progress.has(id):
		progress[id] = {"done":false,"step":0,"met":false}
	return progress[id]

func complete(id: String) -> bool:
	return progress.get(id,{}).get("done",false)

func revealed(stage: int) -> bool:
	return HIDDEN.has(stage) and complete(HIDDEN[stage])

func rumours(stage: int) -> Array:
	var lines := []
	for id in BOOK:
		if stage in BOOK[id][0] and not complete(id): lines.append(BOOK[id][2])
	return hints.atlas({},lines).rumours

func _give(id: String) -> Dictionary:
	var row := _row(id)
	if row.done: return {}
	var kind: String = BOOK[id][5]
	var prize: String = BOOK[id][6]
	row.done = true
	hints.solve(id)
	match kind:
		"items": state.items[prize] = int(state.items.get(prize,0))+1
		"street": state.street_open = true
		_: state[kind][prize] = true
	var prefix: String = {"items":"收好","skins":"取得外觀","titles":"獲得稱號","hidden":"遠處傳來腳步聲，","street":"牆後多了一條路，通往"}[kind]
	return {"done":true,"id":id,"reward":prize,"type":kind,"text":prefix+"「"+prize+"」。"}

func tick(stage: int, seconds: float) -> void:
	if seconds<=0 or not is_finite(seconds): return
	for id in progress:
		var r: Dictionary = progress[id]
		if r.done or not r.met: continue
		hints.focus(id,seconds)
		if id=="rain" and stage==3:
			r.seconds = fposmod(float(r.get("seconds",0))+seconds,60.0)

func traveller() -> Array:
	var list := []
	for id in progress:
		var quote: Dictionary = hints.offer(id)
		if not complete(id) and (quote.available or quote.owned):
			list.append({"id":id,"topic":BOOK[id][2],"offer":quote})
	return list

func buy(id: String, purse: Dictionary, in_village: bool) -> Dictionary:
	if not BOOK.has(id) or complete(id): return {}
	return hints.buy(id,purse,in_village,BOOK[id][4])

## 只有戰鬥的擊殺回呼會送殘頁。每關首次第三次有效擊殺，重播同一個擊殺不算。
func drop(stage: int, death_id: String) -> Dictionary:
	var k := str(stage)
	if not PAGES.has(k) or death_id.is_empty() or complete("pages"): return {}
	var r := _row("pages")
	if not r.has("drops"): r.drops = {}
	if not r.drops.has(k): r.drops[k] = []
	var seen: Array = r.drops[k]
	if seen.size()>=3 or seen.has(death_id): return {}
	seen.append(death_id)
	if seen.size()!=3: return {}
	r.met = true
	hints.focus("pages")
	state.items["殘頁・"+PAGES[k]]=1
	return {"page":PAGES[k],"text":"撿到殘頁「%s」。背面畫著舊市、墓園石階和紫晶洞。"%PAGES[k]}

func _options(id: String, stage: int, r: Dictionary) -> Array:
	match id:
		"lamps": return ["獅紋燈","柳葉燈","薔薇燈"]
		"fresco": return ["提槍者","吹笛者","敲鼓者"]
		"rain": return ["拉門環"]
		"pages":
			if stage==4 and PAGES.values().all(func(page): return state.items.get("殘頁・"+page,0)>0):
				return ["橋通海","井入溪","溪接橋"]
		"letter":
			if stage==4 and not r.step: return ["收好信"]
			if stage==7 and r.step: return ["把信交給阿滿（交出家書）"]
		"mercy":
			if r.step==0: return ["跟牠走","拔刀攔牠"]
		"ember":
			if stage==6 and not r.step: return ["借爐火施放「星火」"]
			if stage==9 and r.step: return ["把火種放進湖心火盆"]
		"cargo": return ["二斤箱","四斤箱","五斤箱"]
		"stars": return ["轉長針","轉短針","扣緊星盤"]
		"mirror":
			if stage==9 and not r.step: return ["拓下倒影"]
			if stage==10 and r.step: return ["燕","鹿","兔"]
	return []

func inspect(stage: int, id: String) -> Dictionary:
	if not BOOK.has(id) or stage not in BOOK[id][0]: return {}
	var r := _row(id)
	if r.done:
		if id=="pages" and stage==4: return {"text":"紙上的小路通到街底。","exit":"street","options":["進街口"]}
		if HIDDEN.get(stage,"")==id: return {"text":"石板底下還有動靜。","exit":"hidden","options":["探個究竟"]}
		return {}
	r.met = true
	hints.focus(id)
	var text: String = BOOK[id][3]
	match id:
		"lamps": text += "\n已亮 %d 盞。"%r.step
		"rain":
			var t := float(r.get("seconds",0))
			text += "　%s，漏壺還有 %d 秒。"%["下雨了" if t>=45 else "天晴",ceili(60-t)]
		"pages":
			var found := []
			for page in PAGES.values():
				if state.items.get("殘頁・"+page,0)>0: found.append(page)
			text += "　殘頁 %d／3　%s　已拼 %d 張。"%[found.size(),"、".join(found),r.step]
		"wall": text += "　牆上還有 %d 層灰。"%(3-int(r.step))
		"letter":
			if stage==7: text = "阿滿咬斷線頭。「我弟說要從翡翠樹冠寄信給我，該不會又怕高吧？」"
			elif r.step: text = "信封上寫著「風帆島，補帆師阿滿收」。"
		"mercy":
			if r.step: text = "白尾獸正往對岸走，別驚動牠。"
		"echo": text += "　還有 %d 雙靴子。"%(3-int(r.step))
		"ember":
			if stage==9: text = "空火盆旁寫著「灰燼深井那盞燈，還暖嗎？」"
			elif r.step: text = "火種在燈籠裡跳著，像是怕冷。"
		"cargo": text += "　船上 %d 斤，碰同一箱就能卸貨。"%r.step
		"stars": text += "　長針朝%s，短針朝%s。"%[STARS[int(r.get("long",0))],STARS[int(r.get("short",1))]]
		"mirror":
			if stage==10:
				text = "御苑鏡框下的字寫著「把藍冰裂谷的倒影翻回來」。"
				if r.step: text += "　拓印從左到右是兔、燕、鹿。已按 %d 個。"%(int(r.step)-1)
	return {"id":id,"text":text,"options":_options(id,stage,r)}

func _sequence(id: String, r: Dictionary, action: String, order: Array, offset:=0) -> Dictionary:
	if action!=order[int(r.step)-offset]:
		r.step = offset
		return {"text":"喀的一聲，全都彈回去了。"}
	r.step += 1
	if r.step-offset==order.size(): return _give(id)
	return {"text":"卡進去了。"}

func choose(stage: int, id: String, action: String) -> Dictionary:
	if not BOOK.has(id) or stage not in BOOK[id][0] or complete(id): return {}
	var r := _row(id)
	if not r.met or action not in _options(id,stage,r): return {}
	match id:
		"lamps": return _sequence(id,r,action,["柳葉燈","薔薇燈","獅紋燈"])
		"fresco":
			if action=="吹笛者": return _give(id)
			return {"text":"雨水從帽簷流下來，淋了你一身。"}
		"rain":
			if float(r.get("seconds",0))>=45: return _give(id)
			return {"text":"拉不動，門環上還有乾掉的水漬。"}
		"pages": return _sequence(id,r,action,["井入溪","溪接橋","橋通海"])
		"letter":
			if stage==4:
				r.step = 1
				state.items["阿滿的家書"] = 1
				return {"text":"信封有點皺，字還看得清楚。"}
			if int(state.items.get("阿滿的家書",0))>0:
				state.items.erase("阿滿的家書")
				return _give(id)
		"mercy":
			r.step = 1 if action=="跟牠走" else 0
			return {"text":"牠去對岸等你了。" if r.step else "牠鑽回水裡了。收刀，等牠再探頭。"}
		"ember":
			if stage==6: return cast(stage,"fire",1.0)
			if int(state.items.get("深井火種",0))>0:
				state.items.erase("深井火種")
				return _give(id)
		"cargo":
			var weight: int = {"二斤箱":2,"四斤箱":4,"五斤箱":5}[action]
			r[action] = not r.get(action,false)
			r.step += weight if r[action] else -weight
			if r.step==7: return _give(id)
			return {"text":"甲板浮起一點。" if r.step<7 else "水快漫進船了。"}
		"stars":
			if action=="轉長針": r.long = (int(r.get("long",0))+1)%4
			elif action=="轉短針": r.short = (int(r.get("short",1))+1)%4
			elif int(r.get("long",0))==2 and int(r.get("short",1))==3: return _give(id)
			else: return {"text":"齒輪打滑，星盤還扣不上。"}
			return {"text":"銅針往前跳了一格。"}
		"mirror":
			if stage==9:
				r.step = 1
				return {"text":"拓下兔、燕、鹿。紙背刻著御苑的印記。"}
			return _sequence(id,r,action,["鹿","燕","兔"],1)
	return {}

func cast(stage: int, element: String, metres: float) -> Dictionary:
	if stage!=6 or element!="fire" or not _near(metres) or complete("ember"): return {}
	var r := _row("ember")
	if r.step: return {}
	r.met = true
	r.step = 1
	state.items["深井火種"] = 1
	return {"text":"火盆亮了，提燈裡多了一顆火種。","fx":"fire"}

func _near(metres: float) -> bool:
	return is_finite(metres) and metres>=0 and metres<=2.4

func wall_hit(stage: int, strike: String, metres: float) -> Dictionary:
	if stage!=3 or not _near(metres) or strike.is_empty() or complete("wall"): return {}
	var r := _row("wall")
	if not r.has("hits"): r.hits = []
	if strike in r.hits: return {}
	r.met = true
	r.hits.append(strike)
	r.step += 1
	if r.step==3: return _give("wall")
	return {"text":"磚縫的灰掉了一層。","fx":"stone"}

func white_tail(stage: int, event: String) -> Dictionary:
	if stage!=5 or complete("mercy"): return {}
	var r := _row("mercy")
	if r.step!=1: return {}
	if event=="hurt":
		r.step=0
		return {"text":"白尾獸嚇跑了，回井邊等牠吧。"}
	if event=="crossed": return _give("mercy")
	return {}

## 來回必須跨過兩個不同的地標。站在邊界抖動只算一趟。
func walk(stage: int, mark: String) -> Dictionary:
	if stage!=6 or complete("echo"): return {}
	var r := _row("echo")
	if mark=="door" and not r.get("start",false):
		r.start = true
		r.met = true
	elif mark=="bell" and r.get("start",false):
		r.away = true
	elif mark=="door" and r.get("away",false):
		r.away = false
		r.step += 1
		if r.step==3: return _give("echo")
		return {"text":"一雙靴子跟著你走，走到門邊就消失了。"}
	return {}
