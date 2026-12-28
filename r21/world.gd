extends Node2D
## 持續的一趟探索。事件與獎勵交回現有戰鬥，不在這裡改存檔或發資源。
signal request(point: Dictionary)
signal travel(destination: String, stone: int, state: Dictionary)
signal changed
signal entered_zone(index: int, title: String)
signal camp_reached(id: int, at: Vector2)

const NAV := preload("res://r21/nav.gd")
const LAND := preload("res://r21/landscape.gd")
const SCALE := Vector2(40,-29)
const HEIGHT := 27.5499546
const MARGIN := Vector2(1900,1500)
const CAMP_REACH := 2.45
const ENCOUNTER_REACH := 10.0
const WADE_SPEED := .82
var loader: Callable
var nav := NAV.new()
var land := LAND.new()
var ground := Node2D.new()
var stage := Node2D.new()
var air := Node2D.new()
var route: Dictionary
var player := Vector2.ZERO
var size := Vector2.ZERO
var origin := Vector2.ZERO
var seen := {}
var visited := {}
var crossed := {}
var done := {}
var pending := {}
var broken := {}
var boss_ready := false
var energy := 0
var unlocked := false
var in_village := false
var stone := -1
var near_camp := -1
var checkpoint := -1
var wading := false
var here := -1
var active_zone := -1
var gate: Dictionary
var seed_value := 0
var _neighbors := {}
var _edge_ids := {}

static func prepare_route(data:Dictionary,run_seed:int) -> void:
	preload("res://r23/layout.gd").arrange(data,run_seed)
	preload("res://r23/catacomb.gd").append_to(data,run_seed)
	preload("res://r24/packs.gd").arrange(data,run_seed)

func below() -> bool:
	return player.x>float(route.depth_x)

func transfer_id() -> int:
	if here<0 or player.distance_to(point(route.nodes[here]))>2.55:return -1
	match route.nodes[here].kind:
		"stairs":return int(route.under)
		"ascent":return int(route.stairs)
		"exit":return int(route.stairs) if done.has(int(route.under)+4) else -1
	return -1

func jump_to(id:int) -> bool:
	if id<0 or id>=route.nodes.size():return false
	var n:Dictionary=route.nodes[id]
	if id!=transfer_id():
		if n.kind!="portal" or not done.has(id) or not done.has(here) or here==id:return false
		if route.nodes[here].kind!="portal" or player.distance_to(point(route.nodes[here]))>2.55:return false
	player=nav.nearest(point(n)+Vector2(0,-1.45),.6)
	wading=is_water(player)
	here=id
	near_camp=-1
	_encountering=-1
	_source=-1
	_visit(id)
	changed.emit()
	return true
var _centers := PackedVector2Array()
var _water: Array[Rect2] = []
var _encountering := -1
var _last_mark := Vector2.INF
var _thumbs := {}
var _font: Font
var _source := -1

func tex(path: String) -> Texture2D:
	return loader.call(path) if loader.is_valid() else load(path)

func font_face() -> Font:
	if not _font:
		_font = load("res://fonts/sans.ttf") if ResourceLoader.exists("res://fonts/sans.ttf") else ThemeDB.fallback_font
	return _font

func thumb(path: String) -> Texture2D:
	if not _thumbs.has(path):
		_thumbs[path] = tex("res://r21/thumbs/" + path.get_file())
	return _thumbs[path]

func setup(level: int, run_seed: int, previous := -1, fixed := -1) -> int:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://r21/stages/%02d.json" % level))
	if not data is Dictionary or data.get("schema") != 1 or data.routes.size()!=3:
		push_error("R21 missing stage %d" % level)
		return -1
	seed_value = run_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var pick := rng.randi_range(0,2)
	if pick == previous: pick = (pick + rng.randi_range(1,2)) % 3
	if fixed in [0,1,2]: pick = fixed
	if data.routes[pick].get("revision") != 2:
		push_error("R21 requires continuous terrain for stage %d" % level)
		return -1
	route = data.routes[pick]
	prepare_route(route,run_seed)
	for bag: Dictionary in [visited,seen,crossed,done,pending,broken,_neighbors,_thumbs]:
		bag.clear()
	_centers.resize(route.nodes.size())
	_water.clear()
	for a in route.get("water",[]):
		_water.append(Rect2(a[0],a[2],a[1]-a[0],a[3]-a[2]))
	_source = -1
	_encountering = -1
	here = -1
	active_zone = -1
	stone = -1
	near_camp = -1
	checkpoint = -1
	wading = false
	_last_mark = Vector2.INF
	in_village = false
	unlocked = false
	boss_ready = false
	energy = 0
	var bounds := Rect2()
	# 每趟依種子移動落點，同一局讀回則完全一致。房型與路線不隨幀數改變。
	rng.seed = run_seed ^ (level*971 + pick)
	for n: Dictionary in route.nodes:
		var id := int(n.id)
		var p := center(n)
		_centers[id] = p
		_neighbors[id] = []
		bounds = bounds.expand(p*SCALE)
		if n.kind not in ["boss","spawn","mini","camp"] and not n.has("slots"):
			n.at[0] += rng.randf_range(-.45,.45)
			n.at[1] += rng.randf_range(-.45,.45)
	_edge_ids.clear()
	for i in route.edges.size():
		var e:Dictionary=route.edges[i]
		_edge_ids[Vector2i(int(e.a),int(e.b))]=i
		_edge_ids[Vector2i(int(e.b),int(e.a))]=i
		_neighbors[int(e.a)].append(int(e.b))
		_neighbors[int(e.b)].append(int(e.a))
		if e.get("gate",false): gate=e
	for a in route.rects:
		bounds=bounds.expand(Vector2(a[0],a[2])*SCALE).expand(Vector2(a[1],a[3])*SCALE)
	origin = MARGIN-bounds.position
	size = bounds.size + MARGIN*2
	if not stage.get_parent():
		ground.z_index=2
		stage.z_index=4
		stage.y_sort_enabled=true
		air.z_index=6
		add_child(ground)
		add_child(stage)
		add_child(air)
	player = center(route.nodes[0])
	wading = is_water(player)
	_rebuild()
	land.bind(self)
	return pick

func _rebuild() -> void:
	var blocks: Array = route.blocks.duplicate()
	if not unlocked: blocks.append([gate.x,gate.y,3.1])
	if not boss_ready:
		var door:=Vector2(route.boss_gate[0],route.boss_gate[1])
		var across:=door.direction_to(point(route.nodes[int(route.boss)])).orthogonal()
		for i in range(-5,6):
			var at:=door+across*float(i)
			blocks.append([at.x,at.y,.84])
	for col: Dictionary in route.nodes[int(route.boss)].columns:
		if not broken.has(col.name): blocks.append([col.at[0],col.at[1],col.r])
	nav.setup({"rects":route.rects,"blocks":blocks})

func break_column(key: String) -> bool:
	if broken.has(key):return false
	for col: Dictionary in route.nodes[int(route.boss)].columns:
		if col.name==key:
			broken[key]=true
			_rebuild()
			land.invalidate(int(route.boss))
			return true
	return false

func center(n: Dictionary) -> Vector2:
	return Vector2(n.x,n.y)

func point(n: Dictionary) -> Vector2:
	return Vector2(n.at[0],n.at[1])

func to_px(p: Vector2,z:=0.0) -> Vector2:
	return origin + p*SCALE - Vector2(0,z*HEIGHT)

func from_px(p: Vector2) -> Vector2:
	return (p-origin)/SCALE

func metre(_p:=Vector2.ZERO) -> float:
	return 40.0

func bearing(_p: Vector2,d: Vector2) -> float:
	return (d*SCALE).angle()

func keep_inside(p: Vector2,r:=.42) -> Vector2:
	return nav.nearest(p,r)

func is_water(p: Vector2) -> bool:
	for area in _water:
		if area.has_point(p):return true
	return false

func speed_multiplier() -> float:
	return WADE_SPEED if wading else 1.0

func nearest_camp(p: Vector2) -> int:
	var id := -1
	var best := INF
	for fire: Dictionary in route.camps:
		var d := p.distance_squared_to(point(fire))
		if d<best:
			best=d
			id=int(fire.id)
	return id

func _locate(p: Vector2) -> int:
	# 王門前的營火在通往王場的路上，可能已經跨過兩個地標的中線。
	var camp := nearest_camp(p)
	if camp>=0 and p.distance_to(point(route.nodes[camp]))<=CAMP_REACH:
		return camp
	var id := -1
	var best := INF
	for i in _centers.size():
		if not unlocked and i==int(route.vault):continue
		var d := p.distance_squared_to(_centers[i])
		if d<best:
			best=d
			id=i
	return id

func _visit(id: int) -> void:
	seen[id]=true
	visited[id]=true
	for j: int in _neighbors[id]:
		if j!=int(route.vault) or unlocked:seen[j]=true
	# 迴路不一定以子節點作索引，雙向都記同一條邊。
	if _source>=0 and _source in _neighbors[id]:
		crossed[_edge_ids[Vector2i(id,_source)]]=true
	_source=id
	var zone := int(route.nodes[id].zone)
	if active_zone!=zone:
		active_zone=zone
		entered_zone.emit(zone,route.zones[zone])

func tick(spot: Vector2,eye_px: Vector2,view_px: Vector2) -> void:
	if in_village:return
	player = spot
	var wet := is_water(spot)
	var id := _locate(spot)
	var refresh := _last_mark.distance_squared_to(spot)>.0625 or wading!=wet or here!=id
	wading=wet
	here=id
	var n: Dictionary=route.nodes[id]
	var distance := spot.distance_to(point(n))
	# 在兩個地標之間移動只更新位置，抵達附近才揭霧、留下足跡。
	if _source!=id and (spot.distance_to(_centers[id])<=18.0 or distance<=ENCOUNTER_REACH):
		_visit(id)
		refresh=true
	if near_camp>=0 and spot.distance_to(point(route.nodes[near_camp]))>CAMP_REACH+.4:
		near_camp=-1
		refresh=true
	if n.kind=="camp" and distance<=CAMP_REACH and near_camp!=id:
		near_camp=id
		checkpoint=id
		done[id]=true
		land.invalidate(id)
		camp_reached.emit(id,point(n))
		refresh=true
	if _encountering!=id or distance>ENCOUNTER_REACH:_encountering=-1
	if distance<=ENCOUNTER_REACH:_encounter(id)
	land.stream(Rect2(eye_px-view_px*.5,view_px))
	if refresh:
		_last_mark=spot
		changed.emit()

func _encounter(id: int) -> void:
	if _encountering==id or done.has(id) or pending.has(id):return
	var n: Dictionary=route.nodes[id]
	if n.kind in ["pack","elite","mini"] or (n.kind=="boss" and boss_ready):
		var delta := point(n)-player
		if delta.length()>ENCOUNTER_REACH or nav._hit(player,delta,.05).x<1.0:return
		_encountering=id
		_issue(id)

func _slot_free(q: Vector2, occupied: PackedVector2Array) -> bool:
	if not nav.contains(q,.72):return false
	for other in occupied:
		if q.distance_squared_to(other)<1.44*1.44:return false
	return true

func _plaza_group(n: Dictionary) -> Array:
	# 廣場欄位是絕對公尺。障礙剛好擋住一格時，沿用其餘落點再補空位。
	var spots := PackedVector2Array()
	var count := int(n.count)
	for pair in n.slots:
		var q := Vector2(pair[0],pair[1])
		if _slot_free(q,spots):spots.append(q)
		if spots.size()==count:break
	if spots.size()<count:
		for y in range(-6,7):
			for x in range(-6,7):
				var q := point(n)+Vector2(x,y)*1.55
				if _slot_free(q,spots):spots.append(q)
				if spots.size()==count:break
			if spots.size()==count:break
	var group := []
	for q in spots:
		group.append({"foe":n.foe,"at":[q.x,q.y]})
	return group

func _issue(id: int) -> void:
	if pending.has(id) or done.has(id):return
	var n: Dictionary=route.nodes[id].duplicate(true)
	n.group=[]
	if n.has("pack24"):
		n.group=preload("res://r24/packs.gd").place(self,n)
	elif n.has("slots") and n.has("foe"):
		n.group=_plaza_group(n)
		if n.group.size()!=int(n.count):
			push_error("R21 insufficient plaza slots at %d" % id)
			return
	elif n.has("foe"):
		var offsets := [Vector2.ZERO,Vector2(-1.55,0),Vector2(1.55,0),Vector2(-.78,-1.4),Vector2(.78,-1.4),Vector2(0,1.5)]
		for i in int(n.count):
			var q:=nav.nearest(point(n)+Vector2(offsets[i]),.72)
			n.group.append({"foe":n.foe,"at":[q.x,q.y]})
	pending[id]=true
	request.emit(n)

func release_point(id: int) -> void:
	pending.erase(id)

func resolve(id: int) -> bool:
	if not pending.has(id):return false
	pending.erase(id)
	done[id]=true
	land.invalidate(id)
	changed.emit()
	return true

func set_energy(value: int) -> void:
	energy=clampi(value,0,100)
	changed.emit()

func next_target() -> Vector2:
	var id := maxi(_source,0)
	if id==int(route.boss):return point(route.nodes[id])
	var dest:=id+1 if id<int(route.boss) else int(route.nodes[id].parent)
	return center(route.nodes[dest])

func action_hint() -> String:
	if in_village:return ""
	if not unlocked and player.distance_to(center(gate))<=4.85:
		return "用鑰匙開門" if done.has(int(route.key)) else "先找寶庫鑰匙"
	if here<0 or pending.has(here):return ""
	var n: Dictionary=route.nodes[here]
	if n.kind=="camp":return "傳回村莊" if near_camp==here and player.distance_to(point(n))<=CAMP_REACH else ""
	if player.distance_to(point(n))>2.55:return ""
	if n.kind=="stairs":return "走下地下階梯"
	if n.kind=="ascent":return "沿樓梯回地面"
	if n.kind in ["exit","chest"] and here in [int(route.under)+5,int(route.under)+7] and not done.has(int(route.under)+4):return "先清掉精英巢"
	if n.kind=="exit":return "穿過光門回地面"
	if n.kind=="portal":return "選擇傳送地點" if done.has(here) else "啟動傳送石"
	if done.has(here):return ""
	return {"event":"查看事件","key":"拿取寶庫鑰匙","chest":"打開寶箱","vault":"領取寶庫藏品"}.get(n.kind,"")

func interact() -> bool:
	if action_hint().is_empty() or action_hint()=="先清掉精英巢":return false
	if not unlocked and player.distance_to(center(gate))<=4.85:
		if not done.has(int(route.key)):return false
		unlocked=true
		seen[int(route.vault)]=true
		_rebuild()
		land.invalidate(-int(route.vault))
		land.invalidate(int(route.vault))
	elif route.nodes[here].kind in ["portal","camp"]:
		stone=here
		if done.has(here):
			in_village=true
			travel.emit("village",stone,snapshot())
		else:
			done[here]=true
			land.invalidate(here)
	elif route.nodes[here].kind=="key":
		done[here]=true
		land.invalidate(here)
	else:
		_issue(here)
	changed.emit()
	return true

func return_from_village() -> bool:
	if not in_village or stone<0 or not done.has(stone):return false
	player=nav.nearest(point(route.nodes[stone])+Vector2(0,-1.52))
	wading=is_water(player)
	in_village=false
	_source=stone
	_encountering=-1
	near_camp=-1
	here=-1
	travel.emit("field",stone,snapshot())
	return true

func snapshot() -> Dictionary:
	return {"schema":1,"revision":2,"stage":int(route.stage),"variant":int(route.variant),"seed":str(seed_value),
		"player":[player.x,player.y],"energy":energy,"stone":stone,"village":in_village,
		"checkpoint":checkpoint,"near_camp":near_camp,
		"seen":seen.keys(),"visited":visited.keys(),"crossed":crossed.keys(),"done":done.keys(),
		"broken":broken.keys(),"unlocked":unlocked,"source":_source}

func restore(s: Dictionary) -> bool:
	if s.get("schema")!=1 or s.get("revision")!=2 or int(s.variant) not in [0,1,2]:return false
	if setup(int(s.stage),int(s.seed),-1,int(s.variant))<0:return false
	for key in ["seen","visited","crossed","done"]:
		var bag: Dictionary=get(key)
		for id in s[key]:bag[int(id)]=true
	for key in s.broken:broken[key]=true
	stone=int(s.stone)
	checkpoint=int(s.get("checkpoint",-1))
	near_camp=int(s.get("near_camp",-1))
	in_village=s.village
	unlocked=s.unlocked
	_source=int(s.source)
	if _source>=0:active_zone=int(route.nodes[_source].zone)
	_rebuild()
	player=nav.nearest(Vector2(s.player[0],s.player[1]))
	wading=is_water(player)
	set_energy(int(s.energy))
	return true
