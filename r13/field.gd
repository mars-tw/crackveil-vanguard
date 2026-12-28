extends RefCounted


const Props := "res://r13/props.json"
const Relics := preload("res://r13/relics.gd")
const Secrets := preload("res://r13/secrets.gd")
const Events := preload("res://r13/events.gd")
const FRAME_SEC := 0.0667
const USE_RADIUS := 1.65
static var book: Dictionary = {}

var card: Dictionary
var relics: RefCounted
var secret: RefCounted
var event: RefCounted
var spots := {}
var sprites := {}
var drops := {}
var bursts := {}
var health := {}
var used := {}
var _seed: int
var _index := 0
var _parent: Node2D
var _project: Callable
var _ppm: Callable
var _cache := {}
var _kills := {}

func _init(plan: Dictionary, room_seed: int) -> void:
	if book.is_empty():
		book = JSON.parse_string(FileAccess.get_file_as_string(Props))
	card = plan.duplicate(true)
	_seed = room_seed
	relics = Relics.new(room_seed)
	event = Events.new(card.event, room_seed)
	secret = Secrets.new(card.door)

func tex(id: String) -> Texture2D:
	if not _cache.has(id):
		var path := "res://r13/art/%s.webp" % id
		if ResourceLoader.exists(path, "Texture2D"):
			_cache[id] = load(path)
		else:
			# 尚未經編輯器匯入的本機無頭測試。
			var image := Image.load_from_file(path)
			if image == null or image.is_empty():
				push_error("R13 缺圖 " + id)
				return null
			_cache[id] = ImageTexture.create_from_image(image)
	return _cache[id]

func _place(id: String, at: Vector2, metres: float, by_width := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	_parent.add_child(sprite)
	sprite.position = _project.call(at)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_set_art(sprite, id, metres * float(_ppm.call(at)), by_width)
	return sprite

func _set_art(sprite: Sprite2D, id: String, extent: float, by_width := false) -> void:
	sprite.texture = tex(id)
	var size := sprite.texture.get_size()
	sprite.scale = Vector2.ONE * extent / (size.x if by_width else maxf(size.x, size.y))
	sprite.offset = Vector2(0, 4 - size.y * 0.5)
	sprite.self_modulate = Color(0.92, 0.89, 0.89, 1)

func mount(stage: Node2D, positions: Dictionary, project: Callable, px_per_m: Callable) -> void:
	assert(_parent == null, "每房只掛載一次")
	_parent = stage
	_project = project
	_ppm = px_per_m
	for key in positions:
		var v = positions[key]
		var at := Vector2(v[0], v[1])
		var id: String = card.get(key, key)
		var span := 1.34
		match key:
			"door": span = 2.03
			"shrine": span = 1.56
			"chest": span = 1.04
			"event": span = 1.40
			_:
				if not book.has(id) or id not in card.props:
					continue
				health[id] = int(book[id].hp)
				span = float(book[id].size_cm) / 100.0
		spots[key] = at
		sprites[key] = _place(id, at, span, key == "chest")

func nearby(key: String, at: Vector2) -> bool:
	return spots.has(key) and at.distance_to(spots[key]) <= USE_RADIUS

func _reward(id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed ^ id.hash()
	var r: Dictionary = book[id]
	return {"gold":rng.randi_range(int(r.gold[0]), int(r.gold[1])), "sand":int(rng.randi_range(1,100) <= int(r.sand_pct))}

func hit(id: String, force := 1) -> Dictionary:
	if force <= 0 or int(health.get(id, 0)) <= 0 or inside():
		return {}
	health[id] = maxi(0, int(health[id]) - force)
	var sprite: Sprite2D = sprites[id]
	if health[id] > 0:
		sprite.self_modulate = Color(1.12, 0.74, 0.55)
		return {"broken":false, "hp":health[id]}
	var at: Vector2 = spots[id]
	sprite.texture = tex("break_" + str(book[id].material))
	sprite.hframes = 5
	sprite.frame = 0
	sprite.scale = Vector2.ONE * clampf(float(book[id].size_cm) * 0.014, 1.35, 1.76) * float(_ppm.call(at)) / 160.0
	sprite.offset = Vector2(0, -45)
	sprite.self_modulate = Color.WHITE
	var loot := _reward(id)
	bursts[id] = {"age":0.0, "loot":loot, "paid":false}
	_gate("break")
	return {"broken":true, "hp":0, "loot":loot.duplicate()}

## 與 game._strike 的 cone 同義，命中幀才呼叫一次。
func strike(at: Vector2, direction: Vector2, reach: float, cone: float, force := 1) -> Array:
	var results := []
	if reach <= 0 or direction.is_zero_approx():
		return results
	for id in health:
		var gap: Vector2 = spots[id] - at
		if gap.length() <= reach and (gap.length() < 0.6 or gap.normalized().dot(direction.normalized()) > cone):
			var result := hit(id, force)
			if not result.is_empty():
				result.id = id
				results.append(result)
	return results

func scatter(at: Vector2, loot: Dictionary) -> void:
	for key in ["gold", "sand"]:
		var amount := int(loot.get(key, 0))
		if amount <= 0:
			continue
		_index += 1
		var point := at + Vector2(-0.22 if key == "gold" else 0.22, -0.14)
		var item := _place(key, point, 0.48)
		item.self_modulate = Color.WHITE
		drops[_index] = {"spot":point, "type":key, "amount":amount, "sprite":item}

func collect(at: Vector2, wallet: Dictionary) -> Dictionary:
	var gain := {"gold":0, "sand":0}
	if inside():
		return gain
	var buff: Dictionary = relics.stats()
	for idx in drops.keys():
		var d: Dictionary = drops[idx]
		if at.distance_to(d.spot) > 0.98 * float(buff.pickup):
			continue
		var amount := int(d.amount * float(buff.gold)) if d.type == "gold" else int(d.amount)
		wallet[d.type] = int(wallet.get(d.type, 0)) + amount
		gain[d.type] += amount
		d.sprite.queue_free()
		drops.erase(idx)
	return gain

func activate(key: String, hero: Vector2) -> Dictionary:
	if key not in ["shrine","chest"] or inside() or not nearby(key, hero):
		return {}
	var result: Dictionary = relics.use(card[key])
	if result.ok:
		used[key] = true
		if key == "chest":
			_set_art(sprites[key], card.chest + "_open", 1.04 * float(_ppm.call(spots[key])), true)
			scatter(spots[key], result.loot)
		else:
			sprites[key].self_modulate = Color(0.48, 0.51, 0.58)
		_gate(key)
	return result

func encounter(action: String, at: Vector2, wallet: Dictionary) -> Dictionary:
	if inside() or (action not in ["hurt","skip"] and not nearby("event", at)):
		return {}
	if action not in ["hurt","skip"] and not event.view().options.any(func(o): return o.id == action):
		return {}
	return event.act(action, wallet)


func defeated(source: String, token: int, wallet: Dictionary) -> Dictionary:
	if source not in ["chest","event"] or _kills.has(token) or inside():
		return {}
	_kills[token] = true
	if source == "event":
		return event.act("kill", wallet)
	var result: Dictionary = relics.curse_kill()
	if not result.loot.is_empty():
		scatter(spots.chest, result.loot)
	return result

func _gate(action: String) -> Dictionary:
	var previous: String = secret.view().status
	var info: Dictionary = secret.act(action)
	if previous == "hidden" and info.status == "open" and sprites.has("door"):
		_set_art(sprites.door, card.door + "_open", 2.03 * float(_ppm.call(spots.door)))
	return info

func inside() -> bool:
	return secret.view().status == "inside"

func door(action: String, at: Vector2, wallet: Dictionary) -> Dictionary:
	if not inside() and not nearby("door", at):
		return {}
	var view: Dictionary = secret.view()
	if not (inside() and action in view.props) and not view.options.any(func(o): return o.id == action):
		return {}
	var result := _gate(action)
	for key in ["gold","sand"]:
		if int(result.loot.get(key, 0)) > 0:
			wallet[key] = int(wallet.get(key, 0)) + int(result.loot[key])
	return result

func advance(dt: float, at: Vector2, wallet: Dictionary) -> Dictionary:
	if inside() or dt <= 0.0 or not is_finite(dt):
		return {}
	for id in bursts.keys():
		var b: Dictionary = bursts[id]
		b.age += dt
		var frame := mini(4, floori(float(b.age) / FRAME_SEC))
		var s: Sprite2D = sprites[id]
		s.frame = frame
		if frame >= 3 and not b.paid:
			scatter(spots[id], b.loot)
			b.paid = true
		if b.age >= 0.62:
			s.visible = false
			bursts.erase(id)
	var output := {"pulse":relics.tick(dt)}
	if event.view().status == "active":
		output.event = event.tick(dt, wallet, nearby("event", at))
	return output

func dispose() -> void:
	for s in sprites.values():
		if is_instance_valid(s):
			s.queue_free()
	for d in drops.values():
		if is_instance_valid(d.sprite):
			d.sprite.queue_free()
	drops.clear()
	bursts.clear()
	sprites.clear()
	_cache.clear()
	_project = Callable()
	_ppm = Callable()
	_parent = null
