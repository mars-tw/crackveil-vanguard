extends RefCounted
## 物種用圖集代號，存檔仍沿用原本的戰鬥代號。房間限定的變種在大地圖也保有自己的外觀。
const SKINS := {
	"r9_m01_hound":["hound","碎瓦獵犬",{"leap":3.8}],
	"r9_m02_crab":["crab","銅甲撞城蟹",{"ram":8.0}],
	"r9_m03_bearer":["bearer","報喪鐘僕",{"rest":4.1}],
	"r9_m04_crow":["crow","偷燈鴉",{"far":5.1}],
	"r9_m05_puppet":["puppet","燈籠門將",{"reach":2.0}],
	"r4_m04_crystal":["crab","晶刺蟹",{"back":2.35}],
	"r4_m05_sunken":["crow","潮霧夜梟",{"rest":2.9}],
	"r4_m06_forge":["bearer","催爐鐘手",{"tell":.86}],
	"r4_m07_skyisle":["crow","引雷飛羽",{"far":5.45}],
	"r4_m08_astro":["puppet","逆行星衛",{"rest":2.1}],
	"r4_m09_mirror":["crow","霜翅",{"speed":3.95}],
	"moon_oni":["r9_e02_rhino","撞破月門的老鬼",{"tell":.92,"ram":8.8}],
	"lamp_warden":["r9_e02_rhino","不肯熄燈的守將",{"tell":1.12,"ram":7.6}]
}
## 每關依序為前排、遠攻、支援、藍名候選、黃名首領與稱號。首領沿用原版戰鬥資料。
const STAGES := [
	[["hound","r9_m01_hound","r9_m06_scorpion"],["crow","r9_m07_moth"],["r11_m04"],["r9_e01_mantis","r11_m01"],"moon_oni","撞破月門的老鬼"],
	[["crab","r9_m02_crab","r9_m08_lizard"],["r9_m04_crow","r9_m09_ballista"],["r11_m25"],["r9_e02_rhino","r11_m03"],"lamp_warden","不肯熄燈的守將"],
	[["r9_m10_viper","r9_m05_puppet","r11_m05"],["r9_m11_owl","r11_m02"],["r9_m03_bearer","r11_m06"],["r9_e03_monk","r11_m01"],"r11_m24","鐘樓討債人"],
	[["r4_m04_crystal","r11_m07","r11_m08"],["r9_m09_ballista","r11_m13"],["r11_m15","r11_m09"],["r11_m12","r9_e01_mantis"],"r11_m07","吃光山頭的老豬"],
	[["r11_m20","crab","r11_m18"],["r4_m05_sunken","r11_m13"],["r11_m21","r11_m15"],["r11_m20","r9_e02_rhino"],"r11_m23","沉船引路人"],
	[["r11_m10","r11_m12","r11_m16"],["r11_m02","r9_m09_ballista"],["r4_m06_forge","r11_m11"],["r11_m03","r11_m12"],"r11_m11","爐心裡的蜂王"],
	[["r11_m14","r11_m08","r9_m08_lizard"],["r4_m07_skyisle","r11_m19"],["r11_m17","r11_m15"],["r11_m14","r9_e01_mantis"],"r11_m17","追雷的瘋旋風"],
	[["r4_m08_astro","r11_m18","r11_m22"],["r11_m19","r9_m11_owl"],["r11_m21","r11_m23"],["r11_m18","r11_m24"],"r9_e03_monk","把星星敲落的僧人"],
	[["r11_m24","r11_m20","puppet"],["r4_m09_mirror","r11_m13"],["r11_m25","r11_m21"],["r11_m03","r11_m01"],"r11_m19","鏡子後的千眼"],
	[["r11_m26","r11_m24","heap"],["r11_m02","r9_m09_ballista"],["bearer","r11_m27"],["r9_e03_monk","r9_e02_rhino"],"r11_m27","吹停時鐘的蛇使"]
]
const BLUE := ["夜巡","斷路","奪燈","斷後","追魂","封門"]
# 一般路段只放兩排，廣場留一隊後援。離場、倒下及跨層都不能卡住下一次接戰。
const STREET_CAP := 22
const CAP := 36
const PLAZA_SQUAD := 12

static func register(book:Dictionary) -> void:
	if book.is_empty():book.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/foes.json")))
	if not book.has("r11_m01"):book.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/r11/foes.json")))

static func base(id:String) -> String:
	return SKINS[id][0] if SKINS.has(id) else id

static func _marks(rng:RandomNumberGenerator,low:int) -> Array:
	var options:=range(16)
	var ids:=[]
	for i in rng.randi_range(low,low+2):
		ids.append(options.pop_at(rng.randi_range(0,options.size()-1)))
	return ids

static func _wave(stage:int,kind:String,num:int,ordinal:int,group:int,rng:RandomNumberGenerator) -> Array:
	var row:Array=STAGES[stage-1]
	var front:Array=row[0]
	var back:Array=row[1]
	var aid:Array=row[2]
	var champs:Array=row[3]
	var a:String=front[ordinal%front.size()]
	var b:String=back[ordinal%back.size()]
	var mix:=[a,b]
	if ordinal%3!=1:mix.append(aid[ordinal%aid.size()])
	if ordinal%3==2:mix.append(front[(ordinal+1)%front.size()])
	var rank:="elite" if kind=="elite" else "rare" if kind=="mini" else "normal"
	var ids:=_marks(rng,1 if kind=="elite" else 2) if rank!="normal" else []
	var name_:String=BLUE[rng.randi_range(0,BLUE.size()-1)] if kind=="elite" else row[5] if kind=="mini" else ""
	var wave:=[]
	for i in num:
		var guard:=kind=="mini" and i>0
		var pos:=i-1 if guard else i
		# 每群一隻支援，剩下由近戰頂前、遠攻殿後。
		var unit:String=mix[pos] if pos<mix.size() else b if pos%4==0 else a
		if kind=="elite":unit=champs[ordinal%champs.size()]
		elif kind=="mini" and not guard:unit=row[4]
		var spec:={"unit":unit,"rank":"normal" if guard else rank,"ids":[] if guard else ids,"group":group,"title":"" if guard else name_}
		wave.append({"foe":base(unit),"spec":spec})
	return wave

## 只依關卡種子建立群組。不改地形、節點編號、已清除旗標或地圖亂數。
static func arrange(route:Dictionary,run_seed:int) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=run_seed ^ (int(route.stage)*101 + 2401)
	var ord:={"pack":0,"elite":0,"mini":0}
	var total:=0
	var packs:=[]
	for n:Dictionary in route.nodes:
		if not ord.has(n.kind):continue
		var sizes:=[]
		match n.kind:
			"pack":
				packs.append(n)
				if n.has("slots"):sizes=[PLAZA_SQUAD,PLAZA_SQUAD,PLAZA_SQUAD,PLAZA_SQUAD]
				else:sizes=[16 if ord.pack==0 else rng.randi_range(17,21)]
			"elite":sizes=[rng.randi_range(3,5)]
			"mini":sizes=[rng.randi_range(15,17)]
		n.pack24=[]
		n.energy24=0
		for count:int in sizes:
			var group:int=int(n.id)*64+n.pack24.size()
			var wave:=_wave(int(route.stage),n.kind,count,int(ord[n.kind]),group,rng)
			ord[n.kind]+=1
			n.pack24.append_array(wave)
			n.energy24+=count*3 if n.kind=="elite" else count+2 if n.kind=="mini" else count
		# 只補護衛。精英的數量、詞綴、三倍能量與稀有掉落仍按原本的藍名數計算。
		if n.kind=="elite":
			var escort:=_wave(int(route.stage),"pack",11,int(n.id),int(n.id)*64+n.pack24.size(),rng)
			n.pack24.append_array(escort)
			n.energy24+=escort.size()
		n.count=n.pack24.size()
		total+=int(n.count)
	# 短圖只補在既有怪點，分批進場，不增加主路必經節點。
	var extra:=0
	while total<200 and not packs.is_empty():
		var n:Dictionary=packs[(packs.size()-1-extra%packs.size())]
		var num:=clampi(200-total,6,12)
		n.pack24.append_array(_wave(int(route.stage),"pack",num,ord.pack,int(n.id)*64+n.pack24.size(),rng))
		n.energy24+=num
		n.count=n.pack24.size()
		ord.pack+=1
		total+=num
		extra+=1

static func place(map:Node,n:Dictionary) -> Array:
	var slots:=PackedVector2Array()
	for xy:Array in n.get("slots",[]):
		var at:=Vector2(xy[0],xy[1])
		if map._slot_free(at,slots):slots.append(at)
		if slots.size()>=n.count:break
	var center:Vector2=map.point(n)
	for ring in 7:
		if slots.size()>=n.count:break
		var points:=maxi(1,ring*6)
		for j in points:
			var at:Vector2=center+Vector2.from_angle(TAU*float(j)/points+.28*ring)*1.68*ring
			if map._slot_free(at,slots):slots.append(at)
			if slots.size()>=n.count:break
	if slots.is_empty():slots.append(map.nav.nearest(center,.72))
	var result:Array=n.pack24
	for i in result.size():
		var at:=slots[i%slots.size()]
		result[i].at=[at.x,at.y]
	return result

## 不讓讀檔的文字直接成為素材路徑。舊版沒有 spec23 時仍用原來的規格與怪物數量。
func check_spec(spec:Dictionary,k:String) -> bool:
	if not spec.has("unit"):return true
	if not spec.unit is String or base(spec.unit)!=k:return false
	if not spec.get("title") is String or not spec.get("ids") is Array:return false
	if not spec.get("group") is int and not spec.get("group") is float:return false
	var rank:String=str(spec.get("rank",""))
	if rank not in ["normal","elite","rare"]:return false
	var minimum:=0 if rank=="normal" else 1 if rank=="elite" else 2
	if spec.ids.size()<minimum or spec.ids.size()>(0 if minimum==0 else minimum+2):return false
	var unique:={}
	for id in spec.ids:
		if not (id is int or id is float) or id!=int(id) or id<0 or id>15 or unique.has(int(id)):return false
		unique[int(id)]=true
	return true

func configure(f:Node2D,spec:Dictionary) -> void:
	if f.kind.begins_with("r11_"):f.set_meta("r11",true)
	if not spec.has("unit") or not check_spec(spec,f.kind):return
	f.data=f.data.duplicate()
	if SKINS.has(spec.unit):
		var profile:Array=SKINS[spec.unit]
		f.data.merge(profile[2],true)
		f.data.art="res://art/monsters/"+str(spec.unit)
		f.data.name=profile[1]
	var rank:String=spec.rank
	if rank=="elite":f.data.name=str(spec.title)+str(f.data.name)
	elif rank=="rare":f.data.name=spec.title
	f.set_meta("spec23",spec)
	f.set_meta("r24_rank",rank)
	# 新手區的大群不能沿用單隻重甲怪的耐久。裂度與職業強化仍由原本的 tier_patch 計算。
	var stage:=int(f.room.game.run_n)
	if rank=="normal":
		f.data.hp=minf(float(f.data.hp),44.+stage*13.)
		f.data.power=minf(float(f.data.power),4.+stage*1.2)
	elif rank=="elite":
		f.data.hp=clampf(float(f.data.hp),105.+stage*18.,120.+stage*34.)
		f.data.power=minf(float(f.data.power),7.+stage*1.2)
	else:f.data.hp=maxf(float(f.data.hp),200.+stage*30.)

func activate(g:Node2D,f:Node2D) -> void:
	if not f.has_meta("spec23"):return
	var spec:Dictionary=f.get_meta("spec23")
	if spec.unit in ["moon_oni","lamp_warden"]:
		# 舊王只有 ready／charge／down。僅在這隻怪的本地查表加入別名，原圖集與大王不受影響。
		var local:Dictionary=f.look.book.duplicate()
		var alias:={"tell":"ready","strike":"charge","death":"down"}
		for key in ["cells","clips"]:
			local[key]=local[key].duplicate()
			for clip in alias:local[key][clip]=local[key][alias[clip]]
		local.points=local.get("points",{}).duplicate()
		for part in local.points:
			local.points[part]=local.points[part].duplicate()
			for clip in alias:
				if local.points[part].has(alias[clip]):local.points[part][clip]=local.points[part][alias[clip]]
		f.look.book=local
	if spec.rank=="normal":return
	var ids:=[]
	for raw in spec.ids:ids.append(int(raw))
	g.marks24.attach(g,f,str(spec.rank),ids,int(spec.group))

## 同一張圖不一次生成全部敵人。沿用 coming 與 specs23/delays23，換層時不讓另一層的排隊怪卡住隊首。
## 一步最多一隻。昂貴的圖集與戰鬥物件不在同一幀整群建立，廣場三隊先佔位，後援逐隻遞補。
func admit(g:Node2D) -> void:
	if not is_instance_valid(g.trail.field):
		g._spawn(g.coming.pop_front())
		return
	var below:bool=g.room.map.below()
	var threshold:float=g.room.map.route.depth_x
	var count:=0
	for f in g.foes:
		if f.alive and (f.spot.x>threshold)==below:count+=1
	if count>=CAP:return
	for i in g.coming.size():
		var q:Array=g.coming[i]
		if (q[1].x>threshold)!=below or float(q[3])>g.clock or q[1].distance_squared_to(g.hero.spot)>1225:continue
		if count>=STREET_CAP:
			var point:=int(q[4]) if q.size()>4 else -1
			if point<0 or not g.room.map.route.nodes[point].has("slots"):continue
		g._spawn(g.coming.pop_at(i))
		return
