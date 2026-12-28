extends RefCounted
## 1.x 存檔 → 2.0。只讀，不改也不刪舊檔。規則照企劃第 12 節；價目和加成表 data/old_v1.json 是用 1.x 自己的程式倒出來的（tools/old_tables.gd）。
## 驗法：checks/old_save_test.gd，拿 1.x 自己算的答案逐份比。
const FILES:={"meta":"veil_echo.cfg","campaign":"campaign.cfg","ach":"crackveil_achievements.cfg","coin":"coin_summon_pets.cfg","coin0":"campaign_pets.cfg"}
const UP:=1.15                 # 換過來至少比舊版強一成五
const BOSS:={"moon":"boss_moon","garden":"boss_garden","ember":"boss_ember","storm":"boss_storm","frost":"boss_frost","veil":"boss_veil","dunes":"boss_dunes","tide":"boss_tide","bloom":"boss_bloom","forge":"boss_forge"}
var T:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/old_v1.json"))
var m:ConfigFile
var c:ConfigFile
var a:ConfigFile

static func here(dir:="user://") -> bool:
	return FileAccess.file_exists(dir+FILES.meta) or FileAccess.file_exists(dir+FILES.meta+".r3-backup") or FileAccess.file_exists(dir+FILES.campaign) or FileAccess.file_exists(dir+FILES.campaign+".r3-backup")

## 讀得進來回 true。主檔壞了就用舊版自己留的備份
var coins:Dictionary={}      # 金幣戰寵：編號→幾星
func read(paths:Dictionary) -> bool:
	m=_load(paths.meta)
	c=_load(paths.campaign)
	a=_load(paths.ach)
	coins={}
	for k in ["coin","coin0"]:      # 金幣戰寵另外存，更早的版本是另一個檔名
		var q:=_load(paths[k]) if str(paths.get(k,""))!="" else null
		var d:Variant=q.get_value("pets","collection",{}) if q else {}
		if d is Dictionary:
			for id in d:coins[str(id)]=maxi(int(coins.get(str(id),0)),str(d[id]).to_int())
	return m!=null or c!=null

func _load(p:String) -> ConfigFile:
	for q in [p,p+".r3-backup"]:
		if not FileAccess.file_exists(q):continue
		var f:=ConfigFile.new()
		if f.load(q)==OK and f.get_sections().size():return f
	return null

func get_(key:String,d:Variant=0) -> Variant:
	if m==null:return d
	var v:Variant=m.get_value(key.get_slice(".",0),key.get_slice(".",1),d)
	if d is int and (v is float or v is bool):return int(v)
	return v if typeof(v)==typeof(d) or d==null or (d is Array and v is Array) else d

func num(key:String) -> int:
	return maxi(0,int(get_(key,0)))

func section(s:String) -> Dictionary:
	var o:={}
	if m and m.has_section(s):
		for k in m.get_section_keys(s):o[k]=m.get_value(s,k)
	return o

static func ilv(level:int) -> int:
	return clampi(int(1+level/4.0),1,30)

# ---- 錢和材料 ----
var rows:Array=[]              # [名目, 原本多少, 單位, 金幣, 鍛砂, 召喚券, 月壇]
func row(n:String,many:int,unit:String,g:=0.0,s:=0.0,t:=0.0,moon:=0.0) -> void:
	if many>0:rows.append([n,many,unit,int(round(g)),int(round(s)),int(round(t)),int(round(moon))])

func refund(n:String,shard:float,core:=0.0) -> void:
	row(n,int(shard),"殘響",shard*2,core*2)

func level_sum(d:Variant,cost:Callable) -> float:
	var x:=0.0
	if d is Dictionary:
		for id in d:
			for i in int(d[id]):x+=cost.call(str(id),i)
	return x

func money() -> void:
	var inv:Dictionary=get_("armory.inventory",{})
	var wallet:=int(c.get_value("campaign","wallet_gold",0)) if c else 0
	row("金幣",wallet,"枚",wallet)
	row("殘響",num("echo.shards"),"枚",num("echo.shards")*2)
	row("鍛砂",int(inv.get("sand",0)),"份",0,int(inv.get("sand",0)))
	row("鍛造核心",num("r57.forge_cores"),"個",0,num("r57.forge_cores")*2)
	var n:=0
	for v in inv.get("sigils",{}).values():n+=int(v)
	row("本關印記",n,"枚",0,n)
	row("契約券",num("r56.summon_tickets"),"張",0,0,num("r56.summon_tickets"))
	row("限定券",num("r73.ad_summon_tokens"),"張",0,0,0,num("r73.ad_summon_tokens"))
	n=num("r77.boss_wheel_keys")
	row("轉盤鑰匙",n,"把",1100*n,4*n,2*n)
	n=num("r100.spire_board_credits")
	row("棋盤次數",n,"次",280*n)
	n=num("r102.series_step")
	row("連抽看過的廣告",n,"支",0,0,10*n)
	var ru:=[0,0,0]
	for v in inv.get("runes",{}).values():
		for i in 3:ru[i]+=int(v[i])
	row("沒鑲的符文",ru[0]+ru[1]+ru[2],"枚",ru[0]*160+ru[1]*580+ru[2]*1840,ru[0]*4+ru[1]*12+ru[2]*36)
	var hole:=0
	var hg:=0
	var hs:=0
	for i in inv.get("items",{}).values():
		var k:=0
		for h in i.get("sockets",[]):
			k+=1
			if h is Dictionary and h.is_empty():
				hole+=1
				hg+=150*k
				hs+=3*k
	row("退：開了沒鑲的孔",hole,"孔",hg,hs)
	var P:Dictionary=T.price
	refund("退：殘響強化",level_sum(section("upgrades"),func(id,i):return P.track[id][0]+i*P.track[id][1] if P.track.has(id) and i<P.track[id][2] else 0.0))
	refund("退：天賦",level_sum(get_("r79.talent_levels",{}),func(id,i):return P.talent.get(id,0.0)*(i+1) if i<5 else 0.0))
	var tot:Dictionary=get_("r76.elemental_totem_levels",{})
	refund("退：圖騰",level_sum(tot,func(_id,i):return 120.0*(i+1) if i<10 else 0.0),level_sum(tot,func(_id,i):return (1.0 if i<3 else 2.0 if i<7 else 3.0) if i<10 else 0.0))
	var x:=0.0
	var y:=0.0
	for t in P.breakthrough.slice(0,num("r57.breakthrough_rank")):
		x+=t[0]
		y+=t[1]
	refund("退：突破",x,y)
	x=0
	y=0
	for r in mini(10,num("r66.ascension_rank")):
		x+=400+r*250
		y+=2+r
	refund("退：轉生",x,y)
	refund("退：疊加商店",level_sum(get_("r77.wave_shop_owned",{}),func(id,i):return P.shop.get(id,0.0) if i<5 else 0.0))
	x=level_sum(get_("r94c.gold_upgrade_levels",{}),func(id,i):return P.gold[id][i] if P.gold.has(id) and i<P.gold[id].size() else 0.0)
	row("退：金幣強化",int(x),"金幣",x)
	x=12.0*num("starting.vouchers")
	for id in get_("starting.owned",[]):x+=float(P.start.get(str(id),0))
	refund("退：起始構築",x)
	var snap:Dictionary=get_("r88.saved_run_snapshot",{})
	row("沒打完的那一場",int(snap.get("gold",0)),"金幣",int(snap.get("gold",0)))

# ---- 到了沒領的，全部補發 ----
var claims:Dictionary={}
func claim(n:String,list:Array,done:Array,ready:Callable) -> Array:
	var got:=[]
	var s:=[0,0,0,0,0]
	for q in list:
		var id:Variant=q[0]
		if done.any(func(d):return str(d)==str(id) or (d is int and id is float and d==int(id))) or not ready.call(q[1],q):continue
		got.append(id)
		for i in 5:s[i]+=int(q[2][i])
	claims[n]=[got.size()]+s
	if got.size():rows.append(["補發："+n,got.size(),"項",s[0]*2+s[3],s[2]*2,s[1],s[4]])
	return got

func village_level() -> int:
	var clears:int=(c.get_value("campaign","clears",[]) as Array).size() if c else 0
	var story:Array=get_("r79.story_chapters_cleared",[])
	if num("echo.lifetime_shards")<=0 and num("r63.total_lifetime_kills")<=0 and story.is_empty():clears=0
	var x:=maxi(clears,story.size())*120+num("r63.total_lifetime_kills")/2+num("r56.gacha_total_pulls")*4+num("r56.dungeon_best_floor")*60+num("r58.spire_best_floor")*50+num("r57.world_boss_clears")*90+num("r56.bonus_clears")*40+num("r63.pvp_wins")*50+num("r65.expedition_clears")*35+num("r65.daily_rift_clears")*75+num("r57.breakthrough_rank")*120+num("r66.ascension_rank")*150+num("r66.guild_raid_strikes")*40
	for v in (get_("r67.special_trial_clears",{}) as Dictionary).values():x+=int(v)*80
	if bool(get_("r61.newbie_pack_claimed",false)) or num("r94c.login_gift_days")>=1:x+=120
	return clampi(1+x/120,1,int(T.claim.village_max))

func due(now:int) -> void:
	var C:Dictionary=T.claim
	var kills:=num("r63.total_lifetime_kills")
	var pulls:=num("r56.gacha_total_pulls")
	var story:Array=get_("r79.story_chapters_cleared",[])
	var tal:=int(level_sum(get_("r79.talent_levels",{}),func(_i,_n):return 1.0))
	var xp:=num("r58.season_xp")
	var since:=num("r77.afk_last_claim_unix")
	var mins:=clampi((now-since)/60,0,int(C.afk_max)) if since>0 else 0
	var mult:=1.0+(village_level()-1)*.15
	if mins>0:
		var sh:=int(round(mins*2.5*mult))
		claims["離線巡邏"]=[1,sh,0,mins/90,0,0]
		rows.append(["補發：離線巡邏",mins,"分鐘",sh*2,int(mins/90)*2,0,0])
		xp+=int(round(mins*.6*mult))
	else:claims["離線巡邏"]=[0,0,0,0,0,0]
	var npc:Array=get_("r83.village_npc_quests_claimed",[])
	var talked:Array=get_("r83.village_npc_talked",[])
	var n1:=claim("村民委託",C.npc,npc,func(need,_q):return {"talk_chief":"npc_chief" in talked,"pulls_1":pulls>=1,"talent_1":tal>=1,"runs_or_story_1":kills>=1 or story.size()>0,"kills_20":kills>=20}.get(need,false))
	var side:Array=get_("r87.story_side_quests_claimed",[])
	var n2:=claim("支線",C.side,side,func(need,_q):return need=="" or story.any(func(s):return str(s)==need))
	var val:={"newbie_pack":1 if bool(get_("r61.newbie_pack_claimed",false)) or num("r94c.login_gift_days")>=1 else 0,"gacha_pulls":pulls,"relic_reforges":num("r61.relic_reforge_total"),"dungeon_or_tower":maxi(num("r56.dungeon_best_floor"),num("r58.spire_best_floor")),"world_boss_clears":num("r57.world_boss_clears"),"spire_best_floor":num("r58.spire_best_floor"),"breakthrough_rank":num("r57.breakthrough_rank"),
		"kills":kills,"best_combo":num("r89.best_combo_streak"),"perfect_dodges":num("r89.perfect_dodges_total"),"story_clears":story.size(),"talent_total":tal,"npc_quests":npc.size()+side.size()+n1.size()+n2.size()}
	xp+=80*claim("任務",C.quest,get_("r61.campaign_quests_claimed",[]),func(need,_q):return int(val.get(need[0],0))>=int(need[1])).size()
	var bp:=section("r56_bounty_progress")
	var bc:=section("r56_bounty_claimed")
	claim("懸賞",C.bounty,bc.keys().filter(func(k):return bool(bc[k])),func(need,q):return int(bp.get(q[0],0))>=int(need))
	claim("菁英懸賞",C.elite,get_("r89.elite_bounties_claimed",[]),func(need,_q):return int(val.get(need[0],0))>=int(need[1]))
	claim("賽季",C.season,get_("r58.season_claimed_tiers",[]),func(need,_q):return xp>=int(need))
	claim("討伐",C.guild,get_("r66.guild_raid_claimed",[]),func(need,_q):return num("r66.guild_raid_damage")>=int(need))
	var cards:Dictionary=get_("r56.relic_levels",{})
	var skip:={}
	for i in C.codex_skip:skip[i]=true
	var own:int=C.codex_all.filter(func(i):return not skip.has(i) and int(cards.get(i,0))>0).size()
	claim("圖鑑",C.codex,get_("r65.codex_milestones_claimed",[]),func(need,_q):return own>=int(need))
	var rank:int=1+C.rivals.filter(func(k):return int(k)>kills).size()
	claim("排行",C.rank,get_("r63.leaderboard_rewards_claimed",[]),func(need,_q):return rank<=int(need))
	claim("廣告累積",C.ad,get_("r100.ad_milestones_claimed_today",[]),func(need,_q):return num("r100.ad_watch_today_total")>=int(need))
	var had:Dictionary=get_("r96.achievement_rewards_claimed",{})
	claim("成就",C.achievement,had.keys().filter(func(k):return bool(had[k])),func(_need,q):return a!=null and bool(a.get_value("achievements",q[0],false)))

# ---- 舊版有多強 ----
func _add(t:Dictionary,d:Variant,k:=1.0) -> void:
	if d is Dictionary:
		for s in d:t[s]=float(t.get(s,0.0))+float(d[s])*k

func power() -> Dictionary:
	var B:Dictionary=T.bonus
	var t:={}
	var cards:Dictionary=get_("r56.relic_levels",{})
	var aff:Dictionary=get_("r57.relic_affixes",{})
	var star:=func(id) -> float:return 1.0+(clampi(int(cards.get(id,0)),1,5)-1)*.35
	var first:Array=get_("r112.first_edition",B.limited.filter(func(i):return int(cards.get(i,0))>0))      # 沒這一欄的是改版前的存檔，手上的限定全算早期版
	var stat:=func(id) -> Variant:return B.first[str(id)] if str(id) in first and B.first.has(str(id)) else B.pet.get(str(id),B.card.get(str(id)))
	var on:=[]
	var busy:Dictionary=((get_("armory.inventory",{}) as Dictionary).get("builds",{}) as Dictionary).get(str(get_("captain.path","captain")),{})
	for k in ["r56.relic_equipped","r60.gacha_followers_equipped","r60.gacha_skills_equipped","r60.gacha_gear_equipped"]:
		for id in get_(k,[]):
			if B.pet.has(str(id)) or k=="r60.gacha_gear_equipped" and busy.has(B.slot.get(str(id),"")):continue      # 那一格穿了一般裝備，抽卡神裝就不算（舊版規則）
			on.append(str(id))
	var team:Dictionary=get_("pet_party.teams",{})
	for id in on:
		if int(cards.get(id,0))>0:_add(t,stat.call(id),star.call(id))
		var q:Variant=aff.get(id)
		if q is Dictionary and q.has("stat"):_add(t,{q.stat:q.get("value",0.0)})
	var pets:Variant=team.get(str(get_("captain.path","captain")))
	if not pets is Array:      # 更早的存檔戰寵還掛在隊員欄：最多帶幾隻看過關，SSR 只能一隻
		pets=[]
		var open_:Array=(c.get_value("campaign","clears",[]) as Array if c else [])+(get_("r100.stage_first_clears_rewarded",[]) as Array)
		var cap:=1+(1 if "moon" in open_ else 0)+(1 if "moon" in open_ and "storm" in open_ else 0)
		for id in (get_("r60.gacha_followers_equipped",[]) as Array)+(get_("r56.relic_equipped",[]) as Array):
			if B.pet.has(str(id)) and int(cards.get(id,0))>0 and pets.size()<cap and not (str(id).begins_with("ad_pet_") and pets.any(func(q):return str(q).begins_with("ad_pet_"))):pets.append(id)
	for id in pets:
		if B.pet.has(str(id)) and int(cards.get(id,0))>0:
			_add(t,stat.call(id),star.call(id))
			var q:Variant=aff.get(id)
			if q is Dictionary and q.has("stat"):_add(t,{q.stat:q.get("value",0.0)})
	_add(t,B.breakthrough[mini(5,num("r57.breakthrough_rank"))])
	_add(t,B.ascension[mini(10,num("r66.ascension_rank"))])
	for s in [["drop","r67.special_drop_levels"],["totem","r76.elemental_totem_levels"],["talent","r79.talent_levels"],["gold","r94c.gold_upgrade_levels"],["shop","r77.wave_shop_owned"]]:
		var L:Dictionary=get_(s[1],{})
		for id in L:
			if B[s[0]].has(id):_add(t,B[s[0]][id][clampi(int(L[id]),0,B[s[0]][id].size()-1)])
	var low:=10      # 四座圖騰最低的那座到 3、6、10 級，另外有加乘
	for id in B.totem:low=mini(low,int((get_("r76.elemental_totem_levels",{}) as Dictionary).get(id,0)))
	var syn:=.35 if low>=10 else .20 if low>=6 else .10 if low>=3 else 0.0
	_add(t,{"damage":syn,"max_hp":syn})
	var worn:Array=get_("r56.relic_equipped",[])
	for s in B.sets:
		var n:int=worn.filter(func(i):return str(i) in s.members).size()
		if n>=2:_add(t,s.three if n>=3 else s.two)
	_add(t,B.title.get(str(get_("r76.equipped_title_id",""))))
	for id in get_("r77.unlocked_evolutions",[]):_add(t,B.evo.get(str(id)))
	_add(t,B.blessing.get(str(get_("r77.active_god_blessing_id",""))))
	_add(t,{"damage":minf(.5,num("r77.pet_fusions_done")*.01)+float(get_("r77.spire_board_buff",0.0))})
	_add(t,B.rebuild[mini(B.rebuild.size()-1,(get_("r79.story_chapters_cleared",[]) as Array).size())])
	var up:=section("upgrades")
	var medals:=section("tactical")
	var full:int=T.stages.filter(func(s):return int(medals.get(s,0))==7).size()
	var raw:=(1.0+int(up.get("echo_focus",0))*.015)*(1.0+mini(5,full)*.01)*(1.0+float(t.get("damage",0)))
	return {"damage":raw if raw<=4.5 else 4.5+5.0*(1.0-exp(-(raw-4.5)/5.0)),"hp":minf(4.0,(1.0+int(up.get("echo_vitality",0))*.02)*(1.0+float(t.get("max_hp",0)))*float(B.camp.get(str(get_("r87.active_campfire_buff","")),1.0))),
		"crit":minf(.75,float(t.get("crit",0))),"speed":minf(1.65,1.0+float(t.get("move_speed",0))),"pickup":minf(260.0,int(up.get("echo_magnetism",0))*6.0+float(t.get("pickup",0)))}

# ---- 搬 ----
## w 裝備、p 配點、g 數值總匯。回傳給歡迎頁看的總結；要存檔的都已經放進 w 和 p，其他原樣放在 keep。
func move(w:RefCounted,p:RefCounted,g:RefCounted,now:int) -> Dictionary:
	rows.clear()
	claims.clear()
	money()
	due(now)
	var sum:=[0,0,0,0]
	for r in rows:
		for i in 4:sum[i]+=int(r[3+i])
	w.purse.gold+=sum[0]
	w.purse.sand+=sum[1]
	w.purse.ticket=int(w.purse.get("ticket",0))+sum[2]
	w.purse.moon=int(w.purse.get("moon",0))+sum[3]
	var level:=maxi(1,num("r90.persistent_hero_level"))
	var need:=maxi(1,num("r90.persistent_hero_xp_required"))
	p.load_from({"level":mini(level,p.TOP),"part":clampf(float(num("r90.persistent_hero_xp"))/need,0,.99)*(.35+.016*mini(level,p.TOP)),"glow":maxi(0,level-p.TOP)})
	w.now_level=ilv(p.level)
	# 裝備：一件不少，背包、倉庫、信件、買得回來的、沒開的袋子都算
	var inv:Dictionary=get_("armory.inventory",{})
	var key:={}
	var lost:=[]
	var list:Array=inv.get("items",{}).values()+inv.get("buyback",[])+inv.get("bags",[]).map(func(b):return b.get("item",{}))
	for i in list:
		if not i is Dictionary or not i.has("definition_id"):continue
		var q:={"tier":str(i.get("tier","fine")),"level":clampi(int(i.get("level",1)),1,30),"plus":maxi(0,int(i.get("rank",0))),"aff":(i.get("affixes",[]) as Array).map(func(f):return [str(f.id),float(f.value)]),"holes":(i.get("sockets",[]) as Array).filter(func(h):return h is Dictionary and h.size()).map(func(h):return [str(h.id),int(h.rank)])}
		var k:String=w.adopt(str(i.definition_id),q,level)
		if k=="":
			lost.append(i.definition_id)
			continue
		key[str(i.get("uid",""))]=k
		if bool(i.get("favorite",false)):w.locked[k]=true
	var gear_n:int=w.owned.size()
	# 抽到的神裝、聖物、超武、首領收藏、專屬戰利品：變成真的裝備
	var cards:Dictionary=get_("r56.relic_levels",{})
	var card_n:=0
	var looks:=[]
	var card_key:={}
	var special:Array=(get_("r77.unlocked_evolutions",[]) as Array)+(get_("r67.special_drop_levels",{}) as Dictionary).keys().filter(func(d):return int(get_("r67.special_drop_levels",{})[d])>0)
	var pieces:Variant=(get_("captain.mastery",{}) as Dictionary).get("pieces",{})
	if pieces is Dictionary:
		for s in pieces:
			if int(pieces[s])>0 and BOSS.has(s):special.append(BOSS[s])
	for id in cards.keys().filter(func(i):return int(cards[i])>0)+special:
		if not w.items.has(id):continue
		if w.items[id].has("look_only"):      # 外觀收藏：不進背包，能力已經在底子裡
			looks.append(id)
			continue
		card_key[id]=w.adopt(id,{"tier":"legendary","level":ilv(mini(level,120)),"stars":clampi(int(cards.get(id,1)),1,5)},level)
		card_n+=1
	# 身上那一套
	var path:=str(get_("captain.path","captain"))
	var jobs:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	if jobs.get(path,{}).get("view","")=="res://art/r3/adapter/class_view.gd":
		w.active_job=str(jobs[path].job_tag)
	var on:Dictionary=(inv.get("builds",{}) as Dictionary).get(path,{})
	for slot in on:
		if key.has(str(on[slot])) and w.can_wear(key[str(on[slot])]):w.wear(key[str(on[slot])],null,slot if slot in w.EXTRA else "")
	for id in get_("r60.gacha_gear_equipped",[]):
		if card_key.has(str(id)) and not w.worn.has(w.items[id].slot):w.wear(card_key[str(id)],null)
	var where:=["relic","relic2","relic3"]
	for id in get_("r56.relic_equipped",[]):
		if card_key.has(str(id)) and w.items[id].slot=="relic" and where.size():w.wear(card_key[str(id)],null,where.pop_front())
	# 推薦配點先套上，隨時免費重來
	if p.unused()>0:p.take(p.book.styles[0])
	# 老隊長的底子：照現在真的算得出來的數字補，不夠強一成五就補到夠
	var old:=power()
	var hit:=func() -> float:return (g.val("atk1.power",1.0)*34+g.val("atk2.power",1.0)*38+g.val("atk3.power",1.0)*70)/142.0*(1.0+minf(1.0,g.val("crit",.05))*.6)/1.03
	var oa:float=old.damage*(1.0+minf(.75,.18+old.crit)*.75)/(1.0+.18*.75)
	var oh:float=old.hp*(1.0+clampf(.015*(level-1),0,.45))
	var na:float=hit.call()
	var nh:float=g.val("hp",100.0)/100.0
	var base:={"atk":maxf(1.0,oa*UP/na),"hp":maxf(1.0,oh*UP/nh),"pickup":old.pickup/100.0}
	apply_base(g,base)
	var pity:={"lamp_sr":mini(4,maxi(num("r98.shard_pity_sr"),num("r56.gacha_pity_sr"))),"lamp_ssr":mini(9,num("r56.gacha_pity_ssr")),"moon":mini(4,num("r73.ad_limited_pity_ssr"))}
	return {"level":level,"points":p.level-1,"glow":maxi(0,level-p.TOP),"gear":gear_n,"cards":card_n,"all_cards":cards.size(),"cards_kept":cards.duplicate(),"looks":looks,"worn":w.worn.size(),"lost":lost,"rows":rows,"sum":sum,"base":base,"pity":pity,"path":path,"old_atk":oa,"new_atk":hit.call(),"old_hp":oh,"new_hp":g.val("hp",100.0)/100.0,
		"clears":c.get_value("campaign","clears",[]) if c else [],"gift":{"days":7 if bool(get_("r61.newbie_pack_claimed",false)) else mini(7,num("r94c.login_gift_days")),"last":int(get_("r94c.login_gift_last_day",-1))},"teams":get_("pet_party.teams",{}),"skins":{"own":get_("r58.skins_owned",[]),"on":str(get_("r58.skin_equipped","skin_default")),"oath":get_("oath.wardrobe",{})},"name":str(get_("r63.player_callsign","")),"lamps":(get_("r79.story_chapters_cleared",[]) as Array).size()}

## 舊版自動升級與網頁備份匯入共用同一組欄位。
func make_keep(news:Dictionary) -> Dictionary:
	return {"looks":news.looks,"gift":news.gift,"teams":news.teams,"skins":news.skins,"from_old":int(Time.get_unix_time_from_system()),"cards":news.cards_kept,"pity":news.pity,"path":news.path,"clears":news.clears,"name":news.name,"base":news.base,"rows":news.rows}

static func apply_base(g:RefCounted,b:Dictionary) -> void:
	g.put("base",{"atk.power":["x",float(b.get("atk",1))],"skill.power":["x",float(b.get("atk",1))],"hp":["x",float(b.get("hp",1))],"pickup":["+",float(b.get("pickup",0))]} if b.size() else {})
