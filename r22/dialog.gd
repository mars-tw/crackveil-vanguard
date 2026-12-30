extends RefCounted
const PRICE:=10
const BELLS:=preload("res://r22/u1_bells.gd")
const SERVICES:={"smith":"指定打造","innkeeper":"旅途手記","appraiser":"鑑定裝備",
	"keeper":"看看戰寵","jeweler":"鑲寶石","seer":"占卜","collector":"看收藏","traveler":"聽故事","officer":"今日委託"}
var host
var current:=""
var pending:=""
var pending_npc:=""
var s:Dictionary:
	get:return host.state
var ui:Control:
	get:return host.hud

func tell(title:String,line:String,buttons:Array,face:="",mood:=0) -> void:
	var who:String=host.nav.NAMES.get(current,"月牙村")
	if face!="" and current in host.people and current!="elder":who+="　"+str(host.people[current].name)
	ui.dialog(who,title,line,buttons,face,mood)

func _write(reason:String,msg:="") -> void:
	ui.close()
	host.refresh()
	if host.persist(reason) and msg!="":host.notice(msg)

func _depart(key:String,npc:="") -> void:
	pending=key
	pending_npc=npc
	if host.persist("route"):_send()

func _send() -> void:
	host.leaving=true
	host.route.emit(pending,pending_npc)

func supply() -> void:
	s.hp=s.max_hp
	s.potions=3
	host.sound("heal")
	_write("spring","泉水補滿了生命和 3 瓶藥水")

func _visit_merchant() -> void:
	var buttons:=[["close","先不買"],["side","聊聊"]]
	var cash:=int(host.purse.get("gold",0))
	var words:="一瓶 %d 金幣，能補 45%% 的血。\n你有 %d 金幣、%d 瓶藥水。"%[PRICE,cash,s.potions]
	if s.potions>=3:words="你身上三瓶都滿了，省下來吧！"
	elif cash<PRICE:words="你還差 %d 金幣。去噴泉裝吧，那邊免費。"%(PRICE-cash)
	else:buttons.append(["buy","買一瓶"])
	tell("金棗的藥水",words,buttons,"merchant",1)

func visit(id:String,allow_job:=true,allow_bell:=true) -> void:
	if not host.tags.has(id) or host.hero.position.distance_to(host.tags[id].at)>=host.RANGE:return
	current=id
	host.halt()
	if id in host.people:host.sound("npc:"+str(host.people[id].id))
	if id=="elder":
		match int(s.step):
			1:tell("阿葵還在橋那頭","五隻石犬堵住了村口。幫我把牠們趕走，這把守橋的劍就送你。",[["close","先逛逛"],["hunt","出村打石犬"]],"collector",2)
			2:tell("橋還沒通","去南邊的草地，還有 %d 隻。累了就回來，免逞強。"%(5-s.kills),[["close","知道了"],["guide","帶我到村口"]],"collector")
			3:
				if host.options.get("starter64",false):
					tell("是阿葵的紅繩！","這個結是阿葵綁的，他還活著！\n剛鐵磨好了舊堡衛劍，帶上它去找人吧。",[["close","等一下"],["blade","領劍並裝上"]],"collector",1)
				else:
					tell("路通了","這個結是阿葵綁的！帶劍去找剛鐵，看看要不要換。",[["close","等一下"],["blade","領取新劍"]],"collector",1)
			_:tell("握把鬆了","往西北走。聽到打鐵聲就快到了。",[["close","知道了"],["guide","帶我去鐵匠鋪"]],"collector")
		return
	if id=="gate":
		if s.step==2:
			tell("村外草地","這裡有我看著，受傷也不會倒下。\n打完五隻，回北邊的門找我。",[["close","等等"],["field","走出村口"]],"collector")
		else:tell("村口","先找長老蒲伯說話。" if s.step<=1 else "橋已經通了。"+host.tracker(),[["close","返回"],["guide","帶路"]])
		return
	if id=="home":
		tell("回村","最後一隻石犬嘴裡咬著半截紅繩。\n繩子還濕著，先帶回去給蒲伯看。" if s.kills==5 else "已經打倒的石犬不會再來。",[["close","留在草地"],["leave","回村"]])
		return
	if id=="spring":
		supply()
		return
	if id=="portal":
		if s.step<5:
			tell("月門還沒開",host.tracker(),[["close","返回"],["guide","帶路"]])
		elif s.step==5:
			var offer:bool=host.current_task.get("status","")=="available" and host.current_task.get("npc","")=="officer"
			var line:="沿著腳印找阿葵。打怪引出守鑰者，集滿碎片開王門。"
			var choices:=[["close","留在村裡"]]
			if offer:
				line+="\n出發前也能找杜衡接委託，賺 50 金幣。"
				choices.append(["find_officer","去找杜衡"])
			choices.append(["first","出發"])
			tell("第 1 關　月下廢城",line,choices)
		elif host.options.has("back_stage"):
			var back:bool=host.options.town_gate
			var msg:="從這裡回到離開的位置。" if back else "上次的進度還在。"
			tell("第 %d 關　回程傳送門"%host.options.back_stage,msg+"\n噴泉能補滿生命和藥水。",[["close","留在村裡"],["identify","賣裝與鑑定"],["stage","回到原地" if back else "繼續冒險"]])
		else:tell("月門","背包帶好了嗎？噴泉在廣場中央，出門前可以去補水。",[["close","留在村裡"],["stage","前往關卡"]])
		return
	if id=="smith" and s.step==4:
		tell("先把鏽刀收起來","緊啦，手伸過來。虎口貼這裡，對。\n看看新劍，合手就換上去。",[["close","等一下"],["compare","看看新劍"]],"smith",1)
		return
	if s.step<5:
		tell("村口的事",host.tracker(),[["close","返回"],["guide","帶路"]])
		return
	if id=="board":
		tell("今日委託",host.chain.tracker(),[["close","返回"],["board","看委託"]])
		return
	if allow_bell and BELLS.visit(host,id):return
	var q:Dictionary=host.current_task
	if allow_job and q.get("npc","")==id and q.status in ["available","ready","active"]:
		var line:String=q.offer+"\n"+q.goal+"　"+str(q.reward)+" 金幣"
		var buttons:=[["close","返回"],["shop","其他事情"]]
		if q.status=="available":buttons.append(["accept","接任務"])
		elif q.status=="active":
			line="%s　%d/%d\n回村找我，領 %d 金幣。"%[q.goal,q.progress,q.need,q.reward]
			buttons.append(["to_portal","去傳送門"])
		else:
			line=("通關紀錄收到了。\n" if q.via_clear else "")+str(q.return_line)
			buttons.append(["claim","領 %d 金幣"%q.reward])
		tell(q.title,line,buttons,id,1 if q.status=="ready" else 0)
		return
	if id=="merchant":
		_visit_merchant()
		return
	var person:Dictionary=host.people[id]
	var text:String=person.lines[3 if host.clears>=10 else host.phase]
	if text=="":text="橋上霧還濃，我先替大家看看路。" if id=="traveler" else "我在替大夥收行李。這把鑰匙，你認得嗎？"
	var buttons:=[["close","離開"],["side","聊聊"]]
	if id=="keeper" and not host.options.get("can_pets",true):text="有了第一隻戰寵，記得帶來讓我瞧瞧。"
	elif id=="seer" and not host.options.get("can_fortune",true):text="今晚霧太濃。等祭壇開了，再來找我。"
	else:buttons.append(["service",SERVICES[id]])
	var topics:={"traveler":"打聽線索","collector":"外觀與稱號","innkeeper":"多一雙筷子","jeweler":"裁縫的斗篷","officer":"渡口的事"}
	if host.options.has("side26") and topics.has(id):buttons.insert(1,["topic26",topics[id]])
	tell(person.role,text,buttons,id)

func act(id:String) -> void:
	match id:
		"bell_left","bell_right","bell_later":BELLS.answer(host,id)
		"go_bell":
			ui.close()
			var q:=BELLS.current(host)
			if not q.is_empty():
				host.go_to(q.npc,true)
				if host.dirty=="":visit(q.npc)
		"go_iron":
			if host.options.get("iron",false):_depart("iron")
		"go_voyage":
			if host.options.get("voyage",false):_depart("voyage")
		"retry":
			if host.persist(host.dirty):
				ui.close()
				host.refresh()
				if pending!="":_send()
		"skip":
			if s.step!=0:return
			s.step=1
			host.hero.actor.play("rise",.0,1.1)
			host.hero.busy=1.12
			_write("visit")
			if host.dirty=="":host.go_to("elder")
		"close":ui.close()
		"quick":
			if s.step<5:
				ui.dialog("月牙村","沿路指引",host.tracker()+"\n推左邊搖桿自己走，也可以點左上任務帶路。",[["close","返回"],["menu","設定"],["guide","帶路"]])
			else:
				var ids:=["spring","portal","board","smith","innkeeper","appraiser","officer"]
				for key in ["keeper","merchant","jeweler","seer","collector","traveler"]:
					if key in host.people:ids.append(key)
				if not BELLS.current(host).is_empty():ids.append("bell")
				if host.options.get("voyage",false):ids.append("voyage")
				if host.options.get("iron",false):ids.append("iron")
				ids.append("menu")
				ui.quick(ids)
		"track","guide":
			ui.close()
			if host.meadow and s.step==3:
				act("leave")
			elif host.near==host.goal() and host.near!="":visit(host.near)
			else:host.go_to(host.goal())
		"use":
			if host.near!="":visit(host.near)
			elif host.meadow and s.step==2:host.meadow.spin()
		"potion":
			if s.hp>=s.max_hp:host.notice("生命已滿")
			elif s.potions<=0:host.notice("藥水用完了，到噴泉補滿。")
			else:
				s.hp=minf(s.max_hp,s.hp+s.max_hp*.45)
				s.potions-=1
				host.sound("heal")
				_write("potion","喝了一瓶藥水")
		"hunt":
			if s.step!=1:return
			s.step=2
			act("field")
		"field":
			if s.step!=2:return
			ui.close()
			host.scene(true,Vector2(836,283))
			host.persist("field")
		"leave":
			if not host.meadow:return
			ui.close()
			host.scene(false,Vector2(828,771))
			if host.persist("leave") and s.step==3:host.go_to("elder")
		"blade":
			if s.step!=3 or s.kills!=5:return
			s.step=4
			s.blade=true
			if host.options.get("starter64",false):
				act("equip")
				return
			host.sound("reward")
			_write("blade","拿到舊堡衛劍！去西北邊找剛鐵。")
		"compare":ui.dialog("鐵匠鋪　剛鐵","舊堡衛劍　稀有","換下缺口鏽鐵刀，普攻傷害增加 1.5%。\n劍先收好，等出了村再試。",[["close","收進背包"],["equip","換上新劍"]],"",0,"res://art/hero/icons/base37.png")
		"equip":
			if s.step!=4 or not s.blade:return
			s.armed=true
			s.step=5
			host.hero.actor.equip("w_base37")
			host.people.erase("elder")
			var book:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(host.People))
			host.people.officer=book.villagers.filter(func(p):return p.id=="officer")[0]
			host.scene(false,host.hero.position)
			host.sound("reward")
			_write("equip","舊堡衛劍已裝上，往月門出發！")
			if host.dirty=="":host.go_to("portal")
		"first":
			if s.step!=5 or not s.armed:return
			s.step=6
			_depart("first")
		"stage","board","menu","identify":_depart(id)
		"shop":visit(current,false)
		"topic26":host.options.side26.call(current)
		"side":_depart("talk",current)
		"service":_depart(host.people[current].service,current)
		"accept":
			if host.chain.accept(current):_write("accept","接下任務「"+str(host.current_task.title)+"」")
		"claim":
			var income:int=host.chain.claim(current)
			if income<=0:return
			host.purse.gold=int(host.purse.get("gold",0))+income
			host.sound("reward")
			_write("claim","收到 %d 金幣"%income)
		"buy":
			if current!="merchant" or s.potions>=3 or int(host.purse.get("gold",0))<PRICE:return
			host.purse.gold=int(host.purse.gold)-PRICE
			s.potions+=1
			_write("buy","藥水加一瓶，花了 %d 金幣"%PRICE)
		"find_officer":
			ui.close()
			host.go_to("officer")
		"to_portal":
			ui.close()
			host.go_to("portal")
		"go_menu":_depart("menu")
		_:
			if id.begins_with("go_"):
				ui.close()
				host.go_to(id.trim_prefix("go_"),true)
