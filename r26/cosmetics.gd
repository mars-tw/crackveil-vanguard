extends RefCounted
## 專屬搭配沿用已綁定的衣裝骨架和職業動作，不改裝備欄或能力。
# 冠、背飾、衣裝、衣染、輪廓光、提燈
const LOOKS := {
	"碎月肩甲":["","oath_wings_0","suit_luna","789ad4","b6dcfc","faedbc"],
	"冰焰提燈":["","","","b5def5","408eeb","57e8f6"],
	"倒影冠":["oath_crown_2","","","98bbc8","d6c2ff","ad80f9"],
	"餘燼披風":["","oath_wings_1","suit_crow","b43e27","fc682a","ffb75a"]
}

static func select(state: Dictionary, skin: String, title: String, commit: Callable) -> bool:
	if skin!="" and (not LOOKS.has(skin) or not state.get("skins",{}).get(skin,false)): return false
	if title!="" and not state.get("titles",{}).get(title,false): return false
	var old: Dictionary = state.get("outfit",{})
	state.outfit = {"skin":skin,"title":title}
	if commit.is_valid() and commit.call()==true: return true
	state.outfit = old
	return false

static func apply(g) -> String:
	var state: Dictionary = g.keep.get("r26",{})
	var pick: Dictionary = state.get("outfit",{})
	var skin: String = pick.get("skin","")
	var title: String = pick.get("title","")
	var actor = g.hero.look
	if actor.has_meta("lamp26") and actor.get("core_tone")!=null:
		actor.core_tone = actor.get_meta("lamp26")
		actor.remove_meta("lamp26")
	if LOOKS.has(skin) and state.get("skins",{}).get(skin,false):
		var v: Array = LOOKS[skin]
		var parts := []
		for i in 3:
			parts.append(v[i] if v[i]!="" else g.mates.part(["head","back","suit"][i]))
		actor.style(parts[0],parts[1],parts[2])
		actor.dye(Color(v[3]))
		actor.halo(Color(v[4]))
		if actor.get("core_tone")!=null:
			actor.set_meta("lamp26",actor.core_tone)
			actor.core_tone = Color(v[5])
	return title if state.get("titles",{}).get(title,false) else ""
