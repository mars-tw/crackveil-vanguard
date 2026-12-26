extends "res://scripts/ui/armory_shell.gd"
const ATTR := {"damage":"普攻傷害","spin_damage":"長按傷害","draw_damage":"點按傷害","mark_damage":"主印傷害","member_attack_speed":"隊友攻速","attack_speed":"攻速","move_speed":"移速","crit":"爆擊率","reduction":"減傷","projectile_reduction":"飛彈減傷","cooldown":"冷卻縮短","seal_speed":"封隙速度","hp":"生命","hp_percent":"生命上限","energy":"能量","pickup":"拾取範圍","pickup_percent":"拾取範圍"}
const KINDS := {"base":"一般","legendary":"傳說","unique":"奇物","set":"套裝","gold":"耀金","red":"赤曜"}
const PRIZE:=preload("res://scripts/services/keepsake.gd")
const UNITS := {"gold":"金幣","sand":"鍛砂","cores":"鍛造核心","sigils":"首領印記"}

func price(q:Dictionary) -> String:
	var parts:PackedStringArray=[]
	for key in UNITS:
		var n:=int(q.get(key,0))
		if n!=0:parts.append(("+%d"%-n if n<0 else str(n))+UNITS[key])
	return "　".join(parts)

func tier(t:String) -> String:
	return str(CAT.tier(t).get("name",""))

func tint(t:String) -> Color:
	return Color(CAT.TIER_COLORS.get(t,"eff4ff"))

func request(op:String,args:Dictionary={},question:="確定套用變更？") -> void:
	var q:Dictionary=inv.preview(op,args)
	if q.get("need_selection",false):
		picking=q
		selected={"legendary":q.legendary.slice(0,3),"words":q.words.slice(0,2)}
		_choose_effects()
		return
	if not q.ok:
		flash(q.message,false)
		return
	if op=="reroll" and not args.has("choice"):
		clear(info)
		note(info,"重鑄後只可再改同一條詞綴。",GOLD)
		note(info,price(q)+"，保留原值也會扣款。",WARN)
		for i in [-1,0,1]:
			var a:Dictionary=args.duplicate()
			a.choice=i
			var entry:Dictionary=inv.item(a.uid).affixes[a.index] if i<0 else q.choices[i]
			button(info,("保留 " if i<0 else "改為 ")+affix(entry),request.bind(op,a,"確定重鑄？"))
		button(info,"取消",cancel)
		detail.scroll_vertical=0
		return
	if op in ["favorite","move","track","open_all","open_bag","unequip","swap_rings"]:
		apply_quote(q)
		return
	confirm=q
	clear(info)
	detail.scroll_vertical=0
	note(info,question,GOLD,16)
	if q.op=="scrap_fine":
		note(info,"本次只分解背包裡未穿戴、未強化、未重鑄、未鎖定，也沒有存入預設的精良裝備。",WARN,13)
	elif q.get("confirm",false):note(info,"這是高階裝備，請確認物品名稱與詞綴。",WARN)
	if not price(q).is_empty():note(info,price(q),MINT)
	var h:=row(info)
	button(h,"取消",cancel)
	button(h,"確認",apply_quote.bind(q),true).name="Commit"
	if q.op=="scrap_fine":
		for name in q.names:note(info,name,MUTED,13)
	if q.has("equipped") and not q.equipped.is_empty():
		show_gear(q.equipped,true)
		compare(q.equipped,{"legendary":q.legendary,"words":q.words})
	if q.has("item"):instance_info(q.item)
	elif args.has("uid") and not inv.item(args.uid).is_empty():
		instance_info(inv.item(args.uid))
	note(info,balance(),MUTED,13)

func _choose_effects() -> void:
	clear(info)
	detail.scroll_vertical=0
	note(info,"選擇生效的特效",GOLD)
	for k in ["legendary","words"]:
		var n:=3 if k=="legendary" else 2
		if picking[k].size()<=n:continue
		note(info,("傳說" if n==3 else "符文之語")+"　%d / %d"%[selected[k].size(),n],MINT)
		for id in picking[k]:
			var title:String=inv.item(id).name if n==3 else CAT.recipe(id).name
			button(info,title,_change_effect.bind(k,id),id in selected[k])
	var h:=row(info)
	button(h,"取消",cancel)
	var next:Dictionary=picking.args.duplicate()
	next.merge(selected,true)
	button(h,"套用",request.bind(picking.op,next),true)

func _change_effect(kind:String,id:String) -> void:
	if id in selected[kind]:selected[kind].erase(id)
	elif selected[kind].size()<(3 if kind=="legendary" else 2):selected[kind].append(id)
	else:
		flash("先取消一個特效再選擇。",false)
		return
	_choose_effects()

func apply_quote(q:Dictionary) -> void:
	var reply:Dictionary=inv.commit(q)
	if reply.ok and q.op in ["open_all","open_bag","open_box","purchase","buy_back","craft"] and inv.state.bag.size()>state.bag.size():
		var uid:String=inv.state.bag.back()
		tab=1
		sub=0
		current=uid
		scroller.scroll_vertical=0
	refresh(reply.message,reply.ok)

func affix(entry:Dictionary) -> String:
	var def:=CAT.affix(entry.id)
	return def.name+" +"+str(snappedf(entry.value,.01))+def.unit

func stats_label(key:String,v:float) -> String:
	return ("+" if v>0 else "")+str(snappedf(v,.01))+("" if key in ["hp","energy","pickup"] else "%")

func compare(gear:Dictionary,selection:Dictionary={},full:=false) -> void:
	var before:=STATS.preview_stats(inv.equipped(),role,state.active[role])
	var after:=STATS.preview_stats(gear,role,selection)
	var lines:PackedStringArray=[]
	for k in ATTR:
		var delta:=float(after.actual[k])-float(before.actual[k])
		if is_zero_approx(delta) and (not full or is_zero_approx(after.raw[k])):continue
		var s:String=ATTR[k]+"　"+stats_label(k,after.actual[k])
		if not full:s+="（"+stats_label(k,delta)+"）"
		if after.clipped[k]>0.001:
			s+="\n理論 "+stats_label(k,after.raw[k])+"　超出 "+stats_label(k,after.clipped[k])
		lines.append(s)
	if lines.size()>0:
		note(info,"裝備固定加成" if full else "換裝後（增減）",GOLD)
		note(info,"\n".join(lines),MINT)
	elif not full:note(info,"固定加成沒有變化，請比較觸發效果。",MUTED,13)
	else:note(info,"尚無固定加成。",MUTED)
	for group in after.sets:
		var collection:=CAT.set_def(group)
		note(info,"%s　%d / 4"%[collection.name,after.sets[group]],MINT)
		if after.sets[group]>=2:note(info,collection.two)
		if after.sets[group]>=4:note(info,collection.four)
	for id in after.words:note(info,"符文之語 · "+CAT.recipe(id).name,MINT)
	for key in CAT.economy().relic_lines:
		var total:=int(after.effects.get("line_"+str(key),0))
		if total==0:continue
		var target:=1 if key=="ember" else 2
		var line:Array=CAT.economy().relic_lines[key]
		note(info,"%s　%d / %d　%s"%[line[0],total,target,"已啟用" if total>=target else "未啟用"],MINT if total>=target else MUTED)
		note(info,line[1],INK if total>=target else MUTED,13)

func describe(def:Dictionary,with_art:=false) -> void:
	if def.is_empty():return
	if with_art:
		var image:=TextureRect.new()
		image.texture=ART.icon(def.id)
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size.y=84
		info.add_child(image)
	note(info,def.name+" · "+KINDS[def.kind],tint(def.kind),16)
	note(info,CAT.slot(def.slot).name+"　"+ROLES[def.role]+"　"+CAT.origin(def.id),MUTED,13)
	if def.effect!="":note(info,def.effect)
	if def.cost!="":note(info,"代價　"+def.cost,WARN)
	if def.kind in ["gold","red"]:
		var line:Array=CAT.economy().relic_lines[def.line]
		note(info,line[0]+" · "+line[1],tint(def.kind))
		if with_art:prize_info()
	if def.kind=="set":
		var family:=CAT.set_def(def.set_id)
		note(info,family.name,MINT)
		note(info,"2 件　"+family.two+"\n4 件　"+family.four)
		for part in family.pieces:
			note(info,part.name+" · "+CAT.origin(part.id),MINT if state.collection.has(part.id) else MUTED,13)

func instance_info(g:Dictionary) -> void:
	if g.is_empty():return
	describe(CAT.item(g.definition_id))
	note(info,"%s　等級 %d　強化 +%d　重量 %d"%[tier(g.tier),g.level,g.rank,GROW.weight(g)],tint(g.tier))
	if g.tier in ["gold","red"]:
		var found:String="召喚額外獎勵" if not g.has("found_in") else CAT.stage_label(g.found_in).split(" · ")[0]+" · "+str({"normal":"普通怪","boss":"首領","elite":"菁英"}.get(g.found_on,"怪物"))
		note(info,found+("　已鎖定" if g.favorite else "　未鎖定"),tint(g.tier),13)
	for entry in g.affixes:
		note(info,affix(entry)+"　"+CAT.affix(entry.id).effect,MUTED,13)
	if g.tier=="legendary" and inv.worn_slot(g.uid)!="" and not g.uid in inv.active_legendary():
		note(info,"傳說效果未啟用。",WARN)
	var slot:String=inv.worn_slot(g.uid)
	if slot=="":slot=g.slot
	if state.cosmetics[role].has(slot):note(info,"目前外觀　"+CAT.label(state.cosmetics[role][slot]),GOLD)
	var word:String=inv.resolve_word(g,slot)
	if word!="":
		var live:bool=word in inv.active_words()
		note(info,CAT.recipe(word).name+(" · 生效" if live else " · 已組成"),MINT)
		note(info,CAT.recipe(word).effect)
	for i in g.sockets.size():
		var stone:Dictionary=g.sockets[i]
		if stone.is_empty():note(info,"%d　空孔"%(i+1),MUTED)
		else:
			var rune:=CAT.rune(stone.id)
			note(info,"%d　%s %d 階　%s ×%s"%[i+1,rune.name,stone.rank,rune[CAT.slot(slot).type],STATS.RANK_SCALE[stone.rank-1]],MINT,13)

func try_on(id:String,slot:="") -> void:
	var def:=CAT.item(id)
	if def.is_empty() or def.role not in ["all",role]:return
	if slot=="":slot=def.slot
	var worn:Dictionary=inv.equipped().duplicate(true)
	worn[slot]={"definition_id":id,"slot":slot,"tier":def.kind}
	show_gear(worn,true,slot)

func prize_info() -> void:
	note(info,"金字與紅字的取得機率",GOLD,16)
	note(info,"主線與無盡模式，每擊倒一名敵人判定一次。",MUTED,13)
	for key in ["normal","elite","boss"]:
		note(info,{"normal":"普通怪","elite":"菁英","boss":"首領"}[key]+"　"+PRIZE.odds_line(key),INK,13)
	note(info,"一般與廣告召喚每抽　耀金 0.10%　赤曜 0.01%。不含星契。",MINT,13)
	note(info,"獨立加抽，兩種珍品不會同時出現。商店、裝備袋和保底不出珍品。獲得時自動鎖定，滿包轉待領，兩邊都滿則保留在獎勵頁。",MUTED,13)
	note(info,"耀金　4 條詞綴、預開 1 孔。赤曜　5 條詞綴、預開 2 孔。開孔數依部位上限調整。",INK,13)

func action(parent:Control,title:String,op:String,args:Dictionary={},question:="確定套用變更？",hot:=false) -> Button:
	return button(parent,title,request.bind(op,args,question),hot)
