extends RefCounted

const Gates := preload("res://r26/gates.gd")
const Combat := preload("res://r26/combat.gd")
var combat := Combat.new()
var keys: RefCounted
var active := {}
var panel: Node2D
var slots := []
var door_sprite: Sprite2D
var count_text: Label
var last_have := -1
var rumours := ["舊市打烊了，還有人在換燈芯。","城牆上有人沿著壁畫巡夜。","鐘樓下的石頭，敲起來有兩種聲音。"]

func bind(field, saved: Dictionary) -> void:
	var g = field.game
	var w = field.map
	keys = Gates.new(g.keep,g.home_lamp)
	var request = keys.state.get("challenge",false)
	var replay: bool = saved.is_empty() and (request == true if request is bool else int(request)==int(w.route.stage))
	if not keys.begin(w.route,w.seed_value,replay):
		push_error("R26 無法安排守鑰者")
		return
	if replay: keys.state.erase("challenge")
	if saved.get("legacy_boss26",false): keys.gate.bypass = true
	keys.charge(int(w.energy))
	w.set_meta("chapter26",self)
	_mount(w)
	_sync(w)

func _mount(w) -> void:
	panel = Node2D.new()
	w.stage.add_child(panel)
	var mark: Array = w.route.boss_gate
	panel.position = w.to_px(Vector2(mark[0],mark[1]))
	door_sprite = Sprite2D.new()
	panel.add_child(door_sprite)
	door_sprite.position.y = -113
	door_sprite.scale = Vector2.ONE*0.50
	var n: int = keys.door().need
	for i in n:
		var shard := Sprite2D.new()
		shard.texture = w.tex("res://r26/art/shard.png")
		shard.scale = Vector2.ONE*0.098
		shard.position = Vector2((i-(n-1)*.5)*48,-105)
		panel.add_child(shard)
		slots.append(shard)
	count_text = Label.new()
	count_text.position = Vector2(-140,-188)
	count_text.size = Vector2(280,40)
	count_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_text.add_theme_font_override("font",w.font_face())
	count_text.add_theme_font_size_override("font_size",25)
	count_text.add_theme_constant_override("outline_size",7)
	count_text.add_theme_color_override("font_outline_color",Color("180f18"))
	panel.add_child(count_text)

func _sync(w) -> void:
	var d: Dictionary = keys.door()
	if d.have == last_have: return
	last_have = d.have
	door_sprite.texture = w.tex("res://r26/art/gate_open.png" if d.ready else "res://r26/art/gate_closed.png")
	for i in slots.size():
		slots[i].visible = not d.ready
		slots[i].modulate = Color.WHITE if i < d.have else Color(.26,.33,.44,.9)
	count_text.text = "王門已開" if d.ready else "還缺 %d 塊鑰匙" % d.missing
	w.boss_ready = d.ready
	w._rebuild()
	w.land.invalidate(int(w.route.boss))
	w.changed.emit()

func tick(field,dt: float) -> void:
	var w = field.map
	var g = field.game
	if g.mode != "room" or dt <= 0 or g.hero.dead() or g.trail.restoring: return
	var pct: int = g.energy.percent()
	if w.energy != pct: w.set_energy(pct)
	var fresh: Array = keys.charge(pct)
	for spec in keys.living():
		if active.has(spec.id) and is_instance_valid(active[spec.id]): continue
		var pos := Vector2(spec.at[0],spec.at[1])
		if spec.has("pos"): pos = Vector2(spec.pos[0],spec.pos[1])
		if pos.distance_squared_to(g.hero.spot)>144: continue
		g._spawn([spec.kind,field.keep_inside(pos,1.28),"field",g.clock,-1])
		var f = g.foes.back()
		combat.attach(g,f,spec)
		f.set_meta("keeper26",spec.id)
		if spec.has("health"): f.hp = clampf(float(spec.health),.01,f.hp_max)
		active[spec.id] = f
	if not fresh.is_empty():
		g.trail.interrupt(g)
		w.changed.emit()

func save_live() -> void:
	for spec in keys.living():
		if active.has(spec.id):
			var f = active[spec.id]
			if is_instance_valid(f):
				spec.health = maxf(.01,f.hp)
				spec.pos = [f.spot.x,f.spot.y]

func defeat(field,f) -> bool:
	if not f.has_meta("keeper26"): return false
	var uid := str(f.get_meta("keeper26"))
	if keys.defeated(uid):
		active.erase(uid)
		_sync(field.map)
		var d: Dictionary = keys.door()
		field.game.fervor.message("鑰匙湊齊了，王門已開！" if d.ready else "拿到一塊鑰匙，還缺 %d 塊。" % d.missing,2.)
		field.game.trail.interrupt(field.game)
	return true

func guide(field,e) -> void:
	keys.hints.guide(e,keys.level,keys.door())
	if field.game.boss: e.hint = "躲開預警，打倒首領。"
	elif not field.game.loot.is_empty(): e.hint = "先撿起裝備，再繼續走。"

func status() -> String:
	return keys.hints.status(keys.door())

func objective() -> String:
	return keys.hints.objective(keys.level,keys.door())

func rumour() -> String:
	if keys.hints.mode() == "關" or keys.level > rumours.size(): return "走過的路會亮起來。"
	return "傳聞　" + rumours[keys.level-1]
