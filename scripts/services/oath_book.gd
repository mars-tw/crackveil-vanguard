extends RefCounted

# Separate bonus deck. It never changes ordinary pool weights, pity or ticket costs.
const ART := preload("res://assets/art/r103/oaths.png")
const SET_ART := preload("res://assets/art/r103/regalia.png")
const NAMES := ["銀月劍士", "熔岩戰將", "幽夜鴉使", "星翼雪狼", "燼羽鳳凰", "靈火貓"]
const TRAITS := ["月刃　每三秒追加一次穿擊", "重擊　每四秒震擊周圍", "幽燈　每四秒命中回復生命", "追獵　優先撲向菁英", "焰羽　命中後引爆附近敵人", "靈火　每三次命中替隊長加盾"]
const FORMS := ["hero_orbit_guard","hero_solar_lancer","hero_shadow_ronin"]
const THEMES := ["銀月","燼火","夜羽"]
const COLORS := [Color("a4e6ff"),Color("ff854a"),Color("71fbd1")]
const DYES := [Color.WHITE,Color("93d2ff"),Color("ffaf91"),Color("c5a4ff"),Color("98ffcd")]
const DYE_NAMES := ["原色","冰藍","赤銅","暮紫","翡翠"]
const ROLES := ["captain","necromancer","storm"]

static func card(i: int) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = ART
	tex.region = Rect2((i%3)*512+4, (i/3)*512+4, 504, 504)
	return tex

static func piece(i: int, wing: bool) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = SET_ART
	tex.region = Rect2((i%3)*512+2, (512 if wing else 0)+2, 508, 508)
	return tex

static func clean(raw: Variant) -> Dictionary:
	var data := {"owned": [], "styles": {}}
	if raw is Dictionary and raw.get("owned") is Array:
		for k in raw.owned:
			if typeof(k) == TYPE_INT and k >= 0 and k < 6 and not data.owned.has(k):
				data.owned.append(k)
	for role in ROLES:
		var value: Variant = raw.styles.get(role) if raw is Dictionary and raw.get("styles") is Dictionary else null
		var suit := {"hero":-1,"pet":-1,"crown":-1,"wings":-1,"dye":0,"weapon":0}
		if value is Dictionary:
			for slot in suit:
				if typeof(value.get(slot))!=TYPE_INT:
					continue
				var n := int(value[slot])
				match slot:
					"hero","pet":
						if data.owned.has(n) and ((slot=="hero" and n<3) or (slot=="pet" and n>=3)):
							suit[slot]=n
					"crown","wings":
						if n>=0 and n<=2 and (data.owned.has(n) or data.owned.has(n+3)):
							suit[slot]=n
					"dye":suit.dye=clampi(n,0,DYES.size()-1)
					"weapon":suit.weapon=clampi(n,0,4)
		data.styles[role]=suit
	return data

static func available(data: Dictionary, pets: bool) -> Array:
	var ids := []
	for i in (range(3,6) if pets else range(3)):
		if not data.owned.has(i):
			ids.append(i)
	return ids

static func credits(data: Dictionary, pets: bool, draws: int) -> int:
	var left := available(data,pets).size()
	return clampi(1+int(maxi(0,draws)/10)-(3-left),0,left)
