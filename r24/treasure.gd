extends RefCounted

var table:=preload("res://r24/loot_table.gd").new()
var pickup:=preload("res://r24/pickup.gd").new()

func state(g:Node) -> Dictionary:
	if not g.keep.get("r24") is Dictionary:
		var veteran:bool=g.wardrobe.owned.any(func(k):return g.wardrobe.tier_of(k)==6)
		g.keep.r24={"legend":veteran,"dry":0.0,"dusk":0.0,"wins":{}}
	return g.keep.r24

func rates(g:Node) -> void:
	var u:CanvasLayer=g.ui
	u.open("pause",{"r24":true})
	var c:Vector2=u.view*.5
	u.put(u.plate("panel",u.sheet,Vector2(770,640)),c)
	var s:=state(g)
	u.put(u.word(table.details(s,g.rift_tier),u.sheet,23,u.sans),c+Vector2(0,-89))
	var summary:="背包 %d／%d　寄放 %d 件，有空位就會補進來。"%[g.wardrobe.owned.size(),pickup.CAPACITY,s.get("waiting",[]).size()]
	u.put(u.word(summary,u.sheet,21,u.sans,u.GOLD),c+Vector2(0,125))
	u.put(u.word("只賣接下來掉的廢物，不會動到背包裡的裝備。",u.sheet,21,u.sans),c+Vector2(0,164))
	u.button("r24_filter","btn_side",c+Vector2(-154,232),Vector2(292,72),u.sheet,"自動賣廢物　"+("開" if s.get("sell",false) else "關"),24)
	u.button("pause_back","btn_main",c+Vector2(154,232),Vector2(254,72),u.sheet,"回到暫停選單",24)

func press(g:Node,id:String) -> void:
	if id=="r24_filter" and g.ui.page=="pause":
		var s:=state(g)
		s.sell=not bool(s.get("sell",false))
		rates(g)
	elif id=="r24_pick" and g.ui.page=="":
		pickup.collect(g)
	else:return
	if not g._save():g.ui.tip("gem_on","尚未存好，請確認儲存空間。")

func _grant(w:RefCounted, d:Dictionary) -> String:
	var id:String=d.id
	var proto:Dictionary=table.catalog[id]
	var t:int=d.tier
	var lv:=maxi(1,int(d.get("level",w.now_level)))
	var n:=1
	var key:=id+"#r24_1"
	while w.items.has(key) or w.inst.has(key) or key in w.owned:
		n+=1
		key=id+"#r24_"+str(n)
	# 同名舊裝可能帶著強化、轉檔階級與外觀。新件不抄舊件屬性。
	var q:={"tier":table.TIER[t],"tier_num":t,"level":lv,"plus":0,"stars":1,"holes":[],"aff":[]}
	for field in ["look","pants_look","ability","accent","hidden_id"]:
		q[field]=proto.get(field,"")
	if t<4:q.aff=w._roll_affixes(t,lv).aff
	w.inst[key]=q
	w._merge(key)
	w.owned.append(key)
	if t>=4:w.unid[key]=true
	else:w._unlock_look_of(key)
	w.changed.emit()
	return key

func roll_at(g:Node,source:String,at:Vector2) -> void:
	var bid:=""
	if source=="boss":
		var b:Dictionary=g.plan.final
		bid=str(b.get("guardian",{}).get("folder",b.get("boss_name","stage"+str(g.run_n)))).get_file()
	for d in table.roll(state(g),source,g.run_n,g.rift_tier,g.wardrobe.active_job,bid):
		d.level=g.wardrobe.now_level
		pickup.drop(g,d,at)

func defeated(g:Node,f:Node2D) -> void:
	if g.done_room or f.has_meta("r24_echo") or f.has_meta("r13_source"):return
	var source:=str(f.get_meta("r24_rank",""))
	if source.is_empty():
		source="elite" if f.kind in g.ELITE_MARKS or f.data.has("elite_affix") else "normal"
		var k:=int(f.get_meta("point23",-1))
		if k>=0 and is_instance_valid(g.trail.field):
			var kind:String=g.room.map.route.nodes[k].kind
			if kind=="elite":source="elite"
			elif kind=="mini" and int(g.room.groups.get(k,0))==1:source="rare"
	roll_at(g,source,f.spot)

## 舊地上單件存檔仍走舊領取流程。新房獎結算後只推進一次原關卡狀態。
func room_reward(g:Node,at:Vector2) -> void:
	if not g.loot.is_empty() or g.paid_win:return
	var boss:bool=g.mode=="boss"
	if not boss and g.trail.took_loot:return
	roll_at(g,"boss" if boss else "chest",at)
	if boss:pickup.collect(g,true,0.,true)
	g.loot={"resolved24":true}
	g._loot_done()
