extends RefCounted
## 在原本換裝與能力配色之後呼叫。只動角色實例上的材質，保留裝備與幻化紀錄。
const BASE := ["set_cinder_back","set_ice_back","set_dusk_back","set_vine_back"]
const SWATCH := ["#ed6230","#75d9ff","#c58aff","#50d791"]
const SKINS := ["燼羽","霜帆","暮星","森誓"]

static func restore(look: Variant) -> void:
	var a: Variant = look.avatar
	if not a.has_meta("r15_cover"):
		return
	var old: Dictionary = a.get_meta("r15_cover")
	a.remove_meta("r15_cover")
	if not a.worn.has("back") or not a.worn.back.node.has_meta("r15_fabric"):
		return # 主線已重新穿上裝備
	look.wear("back",old.back)
	if old.extra != "":
		a.equip(old.extra)

static func apply(look: Variant, s: Dictionary, w: Variant, forge: Variant, strongest: Dictionary, bright: float) -> String:
	var j: Dictionary = s.get("journey",{})
	var index := SKINS.find(j.get("worn",""))
	if index >= 0 and not j.get("owned",[]).has(SKINS[index]):
		index = -1
	var a: Variant = look.avatar
	if a.has_method("equip") and "worn" in a:
		if index < 0:
			restore(look)
		elif not a.worn.has("back") or a.worn.back.node.get_meta("r15_fabric",-1) != index:
			restore(look)
			var key: String = BASE[index]
			var texture := "res://r15/art/cloth_%d.webp"%index
			if not ResourceLoader.exists(texture) or not ResourceLoader.exists("res://art/hero/gear/"+key+".glb"):
				forge.light_slots(w,a,w.PART)
				return "unavailable"
			var previous := {"back":look.worn("back"),"extra":look.worn("back_look")}
			a.equip(key)
			if not a.worn.has("back") or a.worn.back.id != key:
				return "unavailable"
			a.set_meta("r15_cover",previous)
			a.worn.back.node.set_meta("r15_fabric",index)
			# 使用現有披風布料骨鏈，不替換身體或物品。四款表布各自按需載入。
			var cloth: Texture2D = load(texture)
			for m in a.worn.back.mats:
				m.set_shader_parameter("col_tex",cloth)
				m.set_shader_parameter("use_nrm",0.0)
				m.set_shader_parameter("use_orm",0.0)
				m.set_shader_parameter("emi_power",0.0)
				m.set_shader_parameter("dye",Color(1,1,1,0))
		forge.light_slots(w,a,w.PART)
		return "cloth" if index >= 0 else "gear"

	if index >= 0 and look.has_method("halo"):
		look.halo(Color.from_string(SWATCH[index],Color.WHITE))
	if not strongest.is_empty() and look.has_method("paint"):
		var c := Color.from_string(strongest.color,Color.WHITE)
		var strength := clampf(float(strongest.power)*bright,0.0,1.5)
		look.paint({"ab_primary":Vector3(c.r,c.g,c.b),"ab_power":strength,"vfx_bright":bright})
		if "_aura" in look and is_instance_valid(look._aura):
			look._aura.light_color = c
			look._aura.light_energy = strength * 1.4
			look._aura.visible = strength > 0.05
	return "halo" if index >= 0 else "gear"
