extends "res://scripts/ui/armory_actions.gd"
const SHOPS:=["smith","merchant","hunter","runes","abyss","buyback"]
const SHOP_NAMES:=["鐵匠","行商","獵場","符文","深淵","買回"]
const BINS:=["bag","stash","mail"]
var filter_slot:=""
var limit_role:=false
var favorites:=false
var treasures_only:=false
var socket_index:=0

static func present(tree:SceneTree) -> void:
	if tree.root.has_node("ExpeditionArmory"):return
	var overlay:CanvasLayer=load("res://scripts/ui/armory_board.gd").new()
	overlay.name="ExpeditionArmory"
	tree.root.add_child(overlay)

func fill() -> void:
	match tab:
		0:equipment()
		1:inventory()
		2:market()
		3:workshop()
		4:show_collection()
		5:runes()
		6:growth()

func equipment() -> void:
	segments(["裝備","預設"])
	if sub==1:
		for i in 3:
			offer(str(i),"預設 %d　%d 件"%[i+1,state.presets[role][i].size()],preset.bind(i))
		return
	offer("stats",ROLES[role]+"\n查看角色能力",summary)
	var worn:Dictionary=inv.equipped()
	for k in CAT.SLOTS:
		var gear:Dictionary=worn.get(k,{})
		var label:String=CAT.slot(k).name+" · "+gear.get("name","空")
		offer(k,label,inspect_slot.bind(k,gear),gear.get("definition_id",""),tint(gear.get("tier","")))

func summary() -> void:
	note(info,ROLES[role]+"　"+GROW.PROFILE[role][0],GOLD,17)
	if state.track!="":
		note(info,CAT.tracking(state),MINT)
		action(info,"取消追蹤","track",{})
	note(info,GROW.PROFILE[role][2])
	button(info,"珍品掉落機率",_treasure_rates)
	var count:int=state.bags.size()+state.boxes.size()+state.mail.size()
	if count:button(info,"領取戰利品　%d"%count,go.bind(1,3 if state.bags.size()+state.boxes.size()>0 else 2),true)
	elif state.bag.is_empty():
		note(info,"出擊消滅 300 隻敵人可得第一袋裝備。通過首關後可向鐵匠購買。",MINT)
		button(info,"查看成長路線",go.bind(6,2),true)
	button(info,"顯示頭盔" if GROW.known("hide_helm") else "隱藏頭盔",toggle_helm)
	note(info,"只計穿戴重量。每超過 1 點，移速降低 2%，最多降低 20%。",MUTED,13)
	note(info,"傳說 %d / 3　符文之語 %d / 2"%[inv.active_legendary().size(),inv.active_words().size()],GOLD)
	compare(inv.equipped(),state.active[role],true)
	if MetaProgress.gear_loadout_locked():note(info,"進行中的冒險已鎖定裝備。",WARN)

func toggle_helm() -> void:
	var old:=GROW.known("hide_helm")
	if old:MetaProgress.research.erase("hide_helm")
	else:MetaProgress.research.hide_helm=true
	if not MetaProgress.save_progress():
		if old:MetaProgress.research.hide_helm=true
		else:MetaProgress.research.erase("hide_helm")
		flash("外觀未儲存。",false)
		return
	refresh()

func preset(i:int) -> void:
	var stored:Dictionary=state.presets[role][i]
	note(info,"%s　預設 %d"%[ROLES[role],i+1],GOLD,16)
	var args:={"index":i}
	if not stored.is_empty():
		action(info,"套用預設","load_preset",args,"換上這套裝備？",true)
		action(info,"清空預設","clear_preset",args,"清空此預設？裝備會保留。")
	action(info,"儲存目前穿搭","save_preset",args,"以目前穿搭儲存預設 %d？"%(i+1))
	for k in stored:
		note(info,CAT.slot(k).name+"　"+inv.item(stored[k]).get("name","裝備已移除"),MUTED)

func inspect_slot(slot:String,g:Dictionary) -> void:
	if g.get("prototype",false):
		note(info,g.name+" · 入門裝備",GOLD)
		note(info,"不占背包、沒有額外加成。卸下同部位裝備時恢復。")
	elif g.is_empty():note(info,CAT.slot(slot).name+"尚未穿戴。",MUTED)
	else:inspect(g)
	button(info,"尋找可用裝備",find_slot.bind(slot))
	if slot in ["ring1","ring2"]:action(info,"交換左右戒指","swap_rings")
	if state.cosmetics[role].has(slot):action(info,"還原外觀","cosmetic",{"slot":slot},"恢復裝備原來的外觀？")

func find_slot(slot:String) -> void:
	filter_slot=slot
	limit_role=true
	favorites=false
	treasures_only=false
	go(1)

func filter_bar(with_favorites:=true) -> void:
	var h:=row(list)
	button(h,"本職" if limit_role else "全職",filter_change.bind("role"),limit_role)
	button(h,CAT.slot(filter_slot).get("name","部位"),slot_filter,filter_slot!="")
	if with_favorites:
		button(list if panel.size.x<570 else h,"只看最愛" if panel.size.x<570 else "最愛",filter_change.bind("fav"),favorites)

func filter_change(key:String) -> void:
	match key:
		"role":limit_role=not limit_role
		"fav":favorites=not favorites
		"treasures":treasures_only=not treasures_only
		_:filter_slot=key
	current=""
	scroller.scroll_vertical=0
	refresh()

func slot_filter() -> void:
	cancel(false)
	detail.scroll_vertical=0
	note(info,"選擇部位",GOLD)
	button(info,"所有部位",filter_change.bind(""))
	var h:HBoxContainer
	for i in CAT.SLOTS.size():
		if i%2==0:h=row(info)
		var k:String=CAT.SLOTS[i]
		button(h,CAT.slot(k).name,filter_change.bind(k),filter_slot==k)

func visible_item(g:Dictionary) -> bool:
	if limit_role and g.role not in [role,"all"]:return false
	return filter_slot=="" or g.slot==filter_slot or (filter_slot in ["ring1","ring2"] and g.slot in ["ring1","ring2"])

func inventory() -> void:
	segments(["背包 %d"%state.bag.size(),"倉庫 %d"%state.stash.size(),"待領 %d"%state.mail.size(),"獎勵 %d"%(state.bags.size()+state.boxes.size())])
	if sub==3:
		if not state.bags.is_empty():action(list,"開啟全部裝備袋","open_all",{},"",true)
		for box in state.boxes:
			offer(box.uid,tier(box.tier)+"選擇箱",choose_box.bind(box),"",tint(box.tier))
		for bag in state.bags:
			offer(bag.uid,tier(bag.tier)+"裝備袋",open_bag.bind(bag),"",tint(bag.tier))
		if choices.is_empty():note(info,"挑戰首領、消滅敵軍或完成封隙，都有機會取得裝備袋。")
		return
	filter_bar()
	var ids:Array=state[BINS[sub]].duplicate()
	ids.reverse()
	var rare_count:=0
	for uid in ids:
		if state.items[uid].tier in ["gold","red"]:rare_count+=1
	if rare_count>0 or treasures_only:button(list,"珍品　%d"%rare_count,filter_change.bind("treasures"),treasures_only)
	note(list,"使用 %d / %d 格"%[ids.size(),[inv.capacity(),160,100][sub]],MUTED,13)
	for uid in ids:
		var g:Dictionary=inv.item(uid)
		if not visible_item(g) or (favorites and not g.favorite):continue
		if treasures_only and g.tier not in ["gold","red"]:continue
		var tag:="穿戴" if inv.worn_slot(g.uid)!="" else "最愛" if g.favorite else tier(g.tier)
		if g.tier in ["gold","red"]:tag=tier(g.tier)+("鎖" if g.favorite else "")
		offer(uid,g.name+"\n%s　Lv.%d +%d"%[tag,g.level,g.rank],inspect.bind(g),g.definition_id,tint(g.tier))
	if choices.is_empty():
		note(info,"沒有符合條件的物品。" if ids.size()>0 else ["還沒有裝備。戰鬥後回到獎勵頁開啟裝備袋。","共享倉庫可存放 160 件裝備。","背包已滿時，戰利品會先送來這裡。"][sub],MUTED)
		if sub==0:button(info,"查看獎勵",go.bind(1,3),true)
	if sub==0 and not favorites and not treasures_only and not limit_role and filter_slot=="":
		var eligible:Array=inv.scrap_candidates(state)
		if eligible.size()>0:
			action(list,"整理精良裝　%d"%eligible.size(),"scrap_fine",{},"分解這 %d 件精良裝備？無法買回。"%eligible.size())

func _treasure_rates() -> void:
	cancel(false)
	detail.scroll_vertical=0
	button(info,"返回穿戴",cancel)
	prize_info()
	var h:=row(info)
	button(h,"看耀金",go.bind(4,4),false,"",tint("gold"))
	button(h,"看赤曜",go.bind(4,5),false,"",tint("red"))

func open_bag(bag:Dictionary) -> void:
	if bag.tier in ["gold","red"] and not bag.item.is_empty():
		note(info,"珍品已保留，領取時不會重新抽取。",tint(bag.tier))
		action(info,"領取珍品","open_bag",{"uid":bag.uid},"",true)
		instance_info(bag.item)
		return
	note(info,tier(bag.tier)+"裝備袋",tint(bag.tier),17)
	note(info,CAT.stage_label(bag.source))
	note(info,"等級 %d　最終首領保底 %d / 5"%[bag.level,state.pity.get(bag.source,0)])
	if bag.pity:note(info,"本袋已觸發保底。",GOLD)
	action(info,"開啟裝備袋","open_bag",{"uid":bag.uid},"",true)

func choose_box(box:Dictionary) -> void:
	note(info,"選擇一件"+tier(box.tier)+"裝備",GOLD)
	var ids:Array=inv.box_choices(box.uid)
	if ids.is_empty():note(info,"通過對應關卡後可領取，選擇箱會保留。",MUTED)
	for id in ids:
		var def:=CAT.item(id)
		button(info,def.name+" · "+ROLES[def.role],request.bind("open_box",{"uid":box.uid,"id":id},"領取"+def.name+"？"),false,id)

func inspect(g:Dictionary) -> void:
	var args:={"uid":g.uid}
	var slot:String=inv.worn_slot(g.uid)
	var in_bag:bool=g.uid in state.bag
	if g.uid in state.mail:
		action(info,"領到背包","move",{"uid":g.uid,"to":"bag"},"",true)
		instance_info(g)
		return
	if slot!="":
		action(info,"卸下"+g.name,"unequip",{"slot":slot})
	elif in_bag and inv.compatible(g):
		if filter_slot in ["ring1","ring2"] and g.slot in ["ring1","ring2"]:args.slot=filter_slot
		var quote:Dictionary=inv.preview("equip",args)
		if quote.ok:
			show_gear(quote.equipped,true)
			var previous:Dictionary=inv.equipped().get(args.get("slot",g.slot),{})
			button(info,"穿上"+g.name,apply_quote.bind(quote),true).name="Wear"
			if not previous.is_empty():note(info,"取代　"+previous.name,MUTED,13)
			compare(quote.equipped,{"legendary":quote.legendary,"words":quote.words})
		elif quote.get("need_selection",false):action(info,"選擇生效特效","equip",args,"確認換裝？",true)
		else:note(info,quote.message,WARN)
		if g.slot in ["ring1","ring2"]:
			var other:="ring2" if args.get("slot",g.slot)=="ring1" else "ring1"
			action(info,"改戴"+CAT.slot(other).name,"equip",{"uid":g.uid,"slot":other},"改戴另一側？")
	elif not in_bag:action(info,"放回背包","move",{"uid":g.uid,"to":"bag"},"",true)
	else:note(info,"僅限"+ROLES[g.role]+"穿戴。",WARN)
	instance_info(g)
	var h:=row(info)
	action(h,"取消最愛" if g.favorite else "加入最愛","favorite",args)
	if slot=="" and in_bag:action(h,"存入倉庫","move",{"uid":g.uid,"to":"stash"})
	button(info,"強化、重鑄與鑲嵌",open_forge.bind(g.uid))
	h=row(info)
	action(h,"出售","sell",args,"出售"+g.name+"？可於今天買回。")
	action(h,"分解","salvage",args,"分解"+g.name+"？分解後無法買回。")

func market() -> void:
	segments(SHOP_NAMES)
	var shop:String=SHOPS[sub]
	if shop=="buyback":
		for g in inv.buyback_items():
			offer(g.uid,g.name,sold.bind(g),g.definition_id,tint(g.tier))
		if choices.is_empty():note(info,"可買回今天最近售出的 10 件裝備。",MUTED)
		return
	var lock:String=inv.shop_lock(shop)
	if lock!="":
		note(info,SHOP_NAMES[sub]+" · "+lock,GOLD,16)
		note(info,["精良 120 金幣，稀有 300 金幣。","每日 4 件史詩裝備，可保留一件。","用指定關卡的首領印記兌換裝備。","每天可購買各關卡符文。","每週可換取傳說圖樣。"][sub])
		return
	if shop=="merchant":
		action(list,"刷新 150 金幣","refresh",{},"刷新未保留的商品？每日最多兩次。")
	for item in inv.shop(shop):
		var label:String=item.name+"\n"+("售罄" if item.sold else tier(item.tier)+" "+price(item))
		offer(item.key,label,product.bind(shop,item),item.id,tint(item.tier))
	if choices.is_empty():note(info,"目前沒有可交換的物品。",MUTED)

func product(shop:String,r:Dictionary) -> void:
	try_on(r.id)
	var args:={"shop":shop,"key":r.key}
	if r.enabled:action(info,"購買 "+price(r),"purchase",args,"購買"+r.name+"？",true)
	else:note(info,r.message,WARN)
	if shop=="merchant" and not r.sold:action(info,"解除保留" if r.held else "保留此商品","hold",args,"更新保留商品？")
	if r.sigils>0:note(info,"%s　持有 %d 枚印記"%[CAT.stage_label(r.stage),state.sigils[r.stage]],GOLD)
	if shop=="runes":rune_info(CAT.rune(r.id),false)
	elif not r.item.is_empty():instance_info(r.item)
	else:
		describe(CAT.item(r.id),true)
		if shop=="abyss":note(info,"取得圖樣後到工坊製作裝備。",GOLD)

func sold(g:Dictionary) -> void:
	action(info,"買回 18 金幣","buy_back",{"uid":g.uid},"買回"+g.name+"？",true)
	instance_info(g)

func open_forge(uid:String) -> void:
	tab=3
	sub=0
	current=uid
	scroller.scroll_vertical=0
	refresh()

func workshop() -> void:
	segments(["改造","製作"])
	if sub==0:
		for uid in state.bag+state.stash:
			var g:Dictionary=inv.item(uid)
			offer(uid,g.name+" +%d"%g.rank,forge.bind(g),g.definition_id,tint(g.tier))
		if choices.is_empty():note(info,"取得裝備後，可在此強化、重鑄和鑲嵌。",MUTED)
	else:
		for d in CAT.all_items():
			if d.source=="forge" and d.kind=="base" or state.blueprints.has(d.id):
				offer(d.id,d.name,craft.bind(d),d.id,tint(d.kind))

func craft(d:Dictionary) -> void:
	try_on(d.id)
	action(info,"製作"+d.name,"craft",{"id":d.id},"確定製作"+d.name+"？",true)
	note(info,"傳說　1800 金幣、18 鍛砂、2 核心" if d.kind=="legendary" else "稀有　300 金幣、6 鍛砂",GOLD)
	describe(d,true)

func forge(g:Dictionary) -> void:
	var count:int=g.sockets.size()
	var cap:int=inv.max_sockets(g)
	note(info,"%s　+%d / 5"%[g.name,g.rank],tint(g.tier),16)
	if g.rank<5:action(info,"強化 · %d 金幣　%d 鍛砂"%[(g.rank+1)*100,(g.rank+1)*2],"enhance",{"uid":g.uid},"確認強化？",true)
	note(info,"符文插槽　%d / %d"%[count,cap],GOLD)
	if cap==0:note(info,"這件裝備無法開孔。",MUTED)
	elif not inv.cleared("garden"):note(info,"通過第 2 關後可鑲嵌。",MUTED)
	elif count<cap:action(info,"首次免費開孔" if state.free_socket else "開孔 · %d 金幣　%d 鍛砂"%[(count+1)*150,(count+1)*3],"socket",{"uid":g.uid},"新增一個插槽？")
	for i in count:
		var socket:Dictionary=g.sockets[i]
		var title:String="選擇符文" if socket.is_empty() else CAT.rune(socket.id).name+" %d 階"%socket.rank
		button(info,"%d　%s"%[i+1,title],edit_socket.bind(g,i))
	if cap>=2:button(info,"適用的符文之語",matching_words.bind(g))
	note(info,"重鑄　200 金幣、4 鍛砂",GOLD)
	for i in g.affixes.size():
		if g.reforged_index in [-1,i]:action(info,affix(g.affixes[i]),"reroll",{"uid":g.uid,"index":i})
	instance_info(g)

func edit_socket(g:Dictionary,index:int) -> void:
	clear(info)
	detail.scroll_vertical=0
	var old:Dictionary=g.sockets[index]
	note(info,"%s · 第 %d 孔"%[g.name,index+1],GOLD)
	button(info,"返回改造",cancel)
	if not old.is_empty():action(info,"拆下"+CAT.rune(old.id).name,"remove",{"uid":g.uid,"index":index},"拆下並退還這枚符文？")
	for j in g.sockets.size():
		if j!=index:action(info,"與第 %d 孔交換"%(j+1),"swap",{"uid":g.uid,"index":index,"other":j},"交換兩個孔位的符文？")
	var available:=0
	for rune in CAT.runes():
		for i in 3:
			var n:int=state.runes[rune.id][i]
			if n<=0:continue
			available+=1
			var args:={"uid":g.uid,"index":index,"id":rune.id,"rank":i+1}
			var label:String="%s %d 階　持有 %d\n%s ×%s"%[rune.name,i+1,n,rune[CAT.slot(g.slot).type],STATS.RANK_SCALE[i]]
			action(info,label,"insert",args,"鑲嵌%s %d 階？原有符文會退回。"%[rune.name,i+1],true)
	if available==0:
		note(info,"沒有可用的符文。",MUTED)
		button(info,"前往符文商店",go.bind(2,3))

func matching_words(g:Dictionary) -> void:
	clear(info)
	detail.scroll_vertical=0
	button(info,"返回改造",cancel)
	for word in CAT.recipes():
		if g.slot in word.slots and word.role in [role,"all"] and word.seq.size()<=inv.max_sockets(g):recipe(word)

func show_collection() -> void:
	segments(KINDS.values())
	filter_bar(false)
	note(list,"收藏　%d / %d"%[state.collection.size(),CAT.TOTAL],GOLD)
	if state.track!="":action(list,"取消追蹤 · "+CAT.label(state.track),"track",{})
	for d in CAT.all_items():
		if KINDS.keys()[sub]!=d.kind or not visible_item(d):continue
		offer(d.id,d.name+("\n已收藏" if state.collection.has(d.id) else ""),codex_item.bind(d),d.id,tint(d.kind))

func codex_item(d:Dictionary) -> void:
	try_on(d.id)
	var tracked:bool=state.track==d.id
	action(info,"取消追蹤" if tracked else "追蹤來源","track",{"id":"" if tracked else d.id},"",true)
	if state.collection.has(d.id) and inv.compatible(d):
		var active:bool=state.cosmetics[role].get(d.slot)==d.id
		action(info,"還原外觀" if active else "套用收藏外觀","cosmetic",{"slot":d.slot,"id":"" if active else d.id},"只改變同部位裝備的外觀？")
	describe(d,true)
	if d.kind in ["legendary","unique","set"]:
		note(info,"本關最終首領保底　%d / 5"%state.pity.get(d.source,0),MUTED)
		if tracked:note(info,CAT.tracking(state),MINT)
	if d.role not in [role,"all"]:note(info,"切換為"+ROLES[d.role]+"後可試穿。",WARN)

func runes() -> void:
	segments(["符文","配方"])
	if sub==0:
		for rune in CAT.runes():
			var count:Array=state.runes[rune.id]
			offer(rune.id,rune.name+"　×%d"%(count[0]+count[1]+count[2]),rune_info.bind(rune))
	else:
		for word in CAT.recipes():
			offer(word.id,word.name+" · %d 孔"%word.seq.size(),recipe.bind(word),"",MINT if word.id in inv.active_words() else INK)

func rune_info(rune:Dictionary,upgrade:=true) -> void:
	note(info,rune.name+" · "+rune.family,GOLD,17)
	note(info,CAT.stage_label(rune.source),MUTED)
	if upgrade:
		var counts:Array=state.runes[rune.id]
		note(info,"一階 %d　 二階 %d　 三階 %d"%counts,MINT)
		note(info,"三枚同階加 100 金幣合成一枚高階符文，效果倍率依序為 1、1.25、1.5。",MUTED,13)
		for i in [1,2]:
			action(info,"升至 %d 階"%(i+1),"upgrade_rune",{"id":rune.id,"rank":i},"合成高階"+rune.name+"？")
	note(info,"攻擊槽　"+rune.attack+"\n防禦槽　"+rune.defense+"\n輔助槽　"+rune.utility)
	if upgrade:button(info,"到工坊鑲嵌",go.bind(3),true)

func recipe(word:Dictionary) -> void:
	var seq:PackedStringArray=[]
	var names:PackedStringArray=[]
	for id in word.seq:seq.append(CAT.rune(id).name)
	for k in word.slots:names.append(CAT.slot(k).name)
	note(info,word.name+" · "+ROLES[word.role],GOLD,16)
	note(info," → ".join(seq),MINT)
	note(info,"、".join(names)+"　由第 1 孔依序鑲嵌。",MUTED,13)
	note(info,word.effect)
	if word.id in inv.active_words():note(info,"已啟用",MINT)

func growth() -> void:
	segments(["科技樹","技能樹","新手","負重"])
	if sub==0:
		note(list,"研究點　%d"%GROW.points(),GOLD)
		for i in 3:offer(str(i),GROW.BRANCHES[i],technology.bind(i))
	elif sub==1:
		for i in 2:offer(str(i),SKILL.TREE[role][i][0],skills.bind(i))
	else:
		note(list,ROLES[role],GOLD,16)
		if sub==2:
			note(list,GROW.PROFILE[role][2])
			note(info,"第一次出擊",GOLD,16)
			note(info,"只有入門武器，技能點和研究點從零開始。首次挑戰第 1 關時，傷害從 48% 成長至本局第 6 級的 100%。")
			var weapons:Array={"captain":["星環飛刀","裂線發射器","裂弧雷鏈"],"necromancer":["裂線發射器","星環飛刀","裂弧雷鏈"],"storm":["裂弧雷鏈","裂線發射器","星環飛刀"]}[role]
			for i in 3:note(info,"本局第 %d 級　%s"%[2+i*2,weapons[i]],MINT)
			note(info,"選到對應武器升級卡，可提早啟用。每次出擊重新計算副武器等級。",MUTED)
		else:
			note(list,"背包 %d / %d\n倉庫 %d / 160\n待領 %d / 100"%[state.bag.size(),inv.capacity(),state.stash.size(),state.mail.size()])
			note(info,"承重 %d　移速 %d%%"%[GROW.limit(role),roundi(GROW.speed(inv.equipped(),role)*100)],GOLD)
			note(info,"背包和材料不計重量。超重每點移速減少 2%，最多減少 20%。")
			for g in inv.equipped().values():note(info,"%s　%d"%[g.name,GROW.weight(g)],MUTED)

func technology(i:int) -> void:
	note(info,GROW.BRANCHES[i]+" · 帳號共用",GOLD)
	note(info,"每首次通過一個新關卡得 1 研究點，最多 9 點。每項花費 1 點，依序研究。",MUTED,13)
	for j in 3:
		var tech:Array=GROW.NODES[i*3+j]
		var known:=GROW.known(tech[0])
		var ready:bool=not known and (tech[3]=="" or GROW.known(tech[3])) and GROW.points()>0
		var label:String=("已完成" if known else "研究" if ready else "未解鎖")+" · "+tech[1]+"\n"+tech[2]
		button(info,label,learn.bind(tech[0]),ready).disabled=not ready

func learn(id:String) -> void:
	if GROW.known(id):return
	refresh(GROW.learn(id),GROW.known(id))

func skills(i:int) -> void:
	var data:Dictionary=MetaProgress.mastery
	var rank:Array=data.ranks.get(role,[0,0])
	var points:=SKILL.budget(data)-int(rank[0])-int(rank[1])
	note(info,ROLES[role]+"　剩餘 %d 點"%points,GOLD)
	note(info,"收集 1、2、3、5、8 種首領掉落各得 1 點。每職業獨立配點。",MUTED,13)
	for j in range(1,4):
		var node:Array=SKILL.TREE[role][i][j]
		var known:bool=rank[i]>=j
		var ready:bool=rank[i]+1==j and points>0
		var label:String=("已學" if known else "學習" if ready else "未學")+" · "+node[0]+"\n"+node[1]
		button(info,label,train.bind(i,j),ready).disabled=not ready
	button(info,"免費重配此職業",train.bind(0,0)).disabled=rank==[0,0]

func train(i:int,j:int) -> void:
	var ok:=MetaProgress.change_mastery(i,j,j==0)
	refresh(("已退回技能點" if j==0 else "已學會"+str(SKILL.TREE[role][i][j][0])) if ok else "請先結束冒險或檢查技能點。",ok)
