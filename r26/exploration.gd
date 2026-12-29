extends RefCounted
const Secrets := preload("res://r26/secrets.gd")
const Traces := {
	"lamps":"燈罩上有一層新蠟。","fresco":"牆面有一塊沒淋到雨。","rain":"鐵門後傳來滴答聲。",
	"pages":"紙的斷邊剛好對上桌角。","wall":"空磚縫裡掉出一撮灰。","letter":"有人把樹洞當信箱。",
	"mercy":"石板上有幾個濕腳印。","echo":"前面那口鐘又響了。","ember":"炭灰底下還有火星。",
	"cargo":"秤桿歪到一邊。","stars":"兩根指針都鬆了。","mirror":"鏡面有幾道刮痕。"
}
var sites := {}
var props := {}
var level: int
var puzzles: RefCounted
var close := ""
var flank := ""
var _run := ""
var guide_animal: Node2D

func _init(shared: Dictionary) -> void:
	puzzles = Secrets.new(shared)

func locate(route: Dictionary, nav) -> Dictionary:
	sites.clear()
	props.clear()
	guide_animal = null
	level = int(route.stage)
	close = ""
	flank = ""
	_run = str(puzzles.state.get("gates",{}).get(str(level),{}).get("run",""))
	for id in Secrets.BOOK:
		var d: Array = Secrets.BOOK[id]
		if level not in d[0] or (id=="pages" and level!=4): continue
		var zone: int = 0 if id=="letter" and level==7 else Secrets.ZONES[id]
		var pool := []
		for n in route.nodes:
			if int(n.zone)==zone and n.kind in ["pack","elite","mini"] and n.id<route.boss:
				pool.append(n)
		if pool.is_empty(): continue
		var node: Dictionary = pool[int(pool.size()/2)]
		var center := Vector2(node.at[0],node.at[1])
		var at: Vector2 = nav.nearest(center+Vector2(-4.1,2.0),.55)
		var end: Vector2 = nav.nearest(center+Vector2(4.1,2.0),.55)
		var art: String = d[1]
		if id=="letter" and level==4: art="archive"
		elif id=="ember" and level==9: art="beacon"
		elif id=="mercy": art="well"
		sites[id]={"at":at,"end":end,"art":"res://r13/art/"+art+".webp","zone":route.zones[zone],"node":int(node.id)}
	return sites

func mount(field) -> void:
	var w = field.map
	locate(w.route,w.nav)
	_run=str(field.locks26.keys.gate.run)
	for id in sites:
		var s: Dictionary = sites[id]
		_prop(w,id,s.art,s.at)
		if id=="echo": _prop(w,"bell","res://r13/art/bell.webp",s.end)
		if id=="mercy":
			_prop(w,"bank","res://r13/art/beacon.webp",s.end)
			guide_animal = load("res://scripts/actors/pet.gd").new()
			w.stage.add_child(guide_animal)
			guide_animal.setup(field,s.at,"res://art/pets/spirit_rabbit",{"radius":.32})
			guide_animal.quick = 2.8
		if id=="echo": props.echo.texture = w.tex("res://r13/art/d01.webp")
	refresh_props()

func _prop(w, key: String, path: String, p: Vector2) -> void:
	var node := Sprite2D.new()
	node.texture = w.tex(path)
	node.position = w.to_px(p)
	node.offset.y = -node.texture.get_height()*.43
	node.scale = Vector2.ONE * 85.0 / node.texture.get_height()
	w.stage.add_child(node)
	props[key] = node

func _live(id: String) -> bool:
	if not puzzles.complete(id): return true
	if id=="pages": return true
	if Secrets.HIDDEN.get(level)==id:
		return not puzzles.state.get("hell",{}).get("claimed",{}).has("hidden/%d/%s"%[level,_run])
	return false

func refresh_props() -> void:
	if is_instance_valid(guide_animal): guide_animal.visible = _live("mercy")
	for key in props:
		var id: String = {"bell":"echo","bank":"mercy"}.get(key,key)
		if is_instance_valid(props[key]): props[key].visible = _live(id)

func advance(p: Vector2, dt: float) -> Dictionary:
	close = ""
	if dt<=0: return {}
	puzzles.tick(level,dt)
	var next := ""
	if sites.has("echo") and _live("echo"):
		if p.distance_to(sites.echo.at)<1.65: next="door"
		elif p.distance_to(sites.echo.end)<1.65: next="bell"
	if not next.is_empty() and next!=flank:
		flank = next
		var echo: Dictionary = puzzles.walk(level,next)
		if not echo.is_empty(): return echo
	if sites.has("mercy") and _live("mercy") and p.distance_to(sites.mercy.end)<1.7:
		if is_instance_valid(guide_animal) and guide_animal.spot.distance_to(sites.mercy.end)>.6: return {}
		var rescue: Dictionary = puzzles.white_tail(level,"crossed")
		if not rescue.is_empty(): return rescue
	for id in sites:
		if not _live(id): continue
		var distance: float = p.distance_to(sites[id].at)
		if distance<=2.4: close = id
	return {}

func inspect() -> Dictionary:
	return {} if close=="" else puzzles.inspect(level,close)

func press(label: String) -> Dictionary:
	if close=="": return {}
	var panel := inspect()
	if label not in panel.get("options",[]): return {}
	if panel.has("exit"): return {"exit":panel.exit,"id":close}
	return puzzles.choose(level,close,label)

func strike(p: Vector2, serial: String) -> Dictionary:
	if is_instance_valid(guide_animal) and p.distance_to(guide_animal.spot)<1.6:
		return puzzles.white_tail(level,"hurt")
	if not sites.has("wall"): return {}
	return puzzles.wall_hit(level,_run+"/"+serial,p.distance_to(sites.wall.at))

func spell(p: Vector2, element: String) -> Dictionary:
	if not sites.has("ember"): return {}
	return puzzles.cast(level,element,p.distance_to(sites.ember.at))

func tick(field, dt: float) -> Dictionary:
	var g = field.game
	if dt<=0 or g.mode!="room" or g.ui.page!="" or g.hero.dead() or field.map.in_village: return {}
	if field.map.has_method("below") and field.map.below():
		close = ""
		return {}
	if is_instance_valid(guide_animal) and guide_animal.visible:
		var moving: bool = puzzles.progress.get("mercy",{}).get("step",0)==1
		guide_animal.move(dt,sites.mercy.end if moving else sites.mercy.at,.2)
	var out := advance(g.hero.spot,dt)
	if not out.is_empty():
		refresh_props()
		g.fervor.message(out.text,2.)
		g.trail.interrupt(g)
	for id in sites:
		if not _live(id): continue
		var trace: String = Traces[id]
		if id=="letter" and level==7: trace="有人在帆上縫了一個「滿」字。"
		puzzles.hints.play_near(g,id,sites[id].at,trace)
	return out
