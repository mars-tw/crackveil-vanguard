extends Node2D

@export var squad_data: Resource = preload("res://resources/squads/default_squad.tres")
@export var slot_spacing_x: float = 46.0
@export var row_spacing_y: float = 58.0
@export var row_spacing_x_growth: float = 16.0

var members: Array[Node] = []
var member_ids: Dictionary = {}
var recruited_once: Dictionary = {}
var dead_ids: Dictionary = {}
var leader: Node = null
var active_bonds: Dictionary = {}

const NUMERIC_UPGRADE_MAX_LEVELS: Dictionary = {
	"weapon_damage": 5,
	"weapon_cooldown": 4,
	"weapon_projectiles": 3
}
const LEADER_WEAPON_WEIGHT_MULTIPLIER := 1.35
const FOLLOWER_WEAPON_WEIGHT_MULTIPLIER := 0.82
const RECRUIT_LEVEL_GATES: Dictionary = {
	4: 2,
	5: 3,
	6: 4,
	7: 5,
	8: 6,
	9: 8
}
const FORMATION_OFFSETS: Array[Vector2] = [
	Vector2.ZERO,
	Vector2(-46.0, 58.0),
	Vector2(46.0, 58.0),
	Vector2(-92.0, 106.0),
	Vector2(0.0, 116.0),
	Vector2(92.0, 106.0),
	Vector2(-68.0, 170.0),
	Vector2(0.0, 184.0),
	Vector2(68.0, 170.0)
]

# R42 陣形戰術：玩家即時切換小隊站位，站位與數值同時改變，羈絆與四名英雄
# 的被動會依陣形產生共鳴。這是本作與一般自動射擊生存遊戲最大的差異。
const FORMATION_ORDER: Array[String] = ["wedge", "ring", "scatter"]
const FORMATION_SWITCH_COOLDOWN := 4.0
const FORMATION_GUARD_COOLDOWN_MULTIPLIER := 0.6
const FORMATION_INDICATOR_DURATION := 1.4
const SWITCH_FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const FORMATION_DEFINITIONS: Dictionary = {
	"wedge": {
		"name": "楔形突擊",
		"short": "楔形",
		"summary": "隊友前壓到兩翼：全隊傷害 +15%，受到傷害 +8%",
		"effect": "傷害 +15%｜受傷 +8%",
		"tactic": "前方優先集火，集中突破",
		"damage": 1.15,
		"incoming": 1.08,
		"pickup": 1.0,
		"speed": 1.0,
		"color": Color(1.0, 0.46, 0.24)
	},
	"ring": {
		"name": "圓陣護衛",
		"short": "圓陣",
		"summary": "隊友圍住隊長：受到傷害 -10%，全隊傷害 -8%",
		"effect": "受傷 -10%｜傷害 -8%",
		"tactic": "護圈內再減傷 8%，靠攏就位",
		"damage": 0.92,
		"incoming": 0.90,
		"pickup": 1.0,
		"speed": 1.0,
		"color": Color(0.36, 0.78, 1.0)
	},
	"scatter": {
		"name": "散兵游擊",
		"short": "散兵",
		"summary": "隊友大範圍散開：拾取範圍 +60%、移動 +8%，全隊傷害 -5%",
		"effect": "拾取 +60%｜移動 +8%｜傷害 -5%",
		"tactic": "分散回收，腳下虛線為拾取範圍",
		"damage": 0.95,
		"incoming": 1.0,
		"pickup": 1.6,
		"speed": 1.08,
		"color": Color(0.52, 1.0, 0.56)
	}
}
const WEDGE_OFFSETS: Array[Vector2] = [
	Vector2.ZERO,
	Vector2(-76.0, -62.0),
	Vector2(76.0, -62.0),
	Vector2(-148.0, -18.0),
	Vector2(148.0, -18.0),
	Vector2(-46.0, -132.0),
	Vector2(46.0, -132.0),
	Vector2(-212.0, 34.0),
	Vector2(212.0, 34.0)
]
# R55: inner 96 / outer 158 stay the frost-wall and cover radii (R35, R42, R51).
# Countability comes from the high foot dots and a small follower push, not a
# wider ring.
const RING_INNER_RADIUS := 96.0
const RING_OUTER_RADIUS := 158.0
const SCATTER_RADIUS := 236.0
# 羈絆 × 陣形共鳴：羈絆成立且處在對應陣形時才生效。
const BOND_FORMATION_RESONANCE: Dictionary = {
	"bond_ember_pulse": {"formation": "wedge", "damage": 1.08, "text": "燼脈聯爆 × 楔形：傷害 +8%", "short": "燼脈 傷害+8%"},
	"bond_void_rail": {"formation": "scatter", "damage": 1.08, "text": "縫獵協議 × 散兵：傷害 +8%", "short": "縫獵 傷害+8%"},
	"bond_guard_echo": {"formation": "ring", "regen": 1.5, "text": "星盾和聲 × 圓陣：每秒回復 1.5 HP", "short": "星盾 回復1.5/秒"},
	"bond_captain_shepherd": {"formation": "ring", "damage": 1.08, "text": "牧長裂約 × 圓陣：傷害 +8%", "short": "牧長 傷害+8%"}
}

var formation_id: String = "wedge"
var formation_cooldown: float = 0.0
var formation_switch_count: int = 0
var formation_indicator_timer: float = 0.0
var _resonance_regen_accumulator: float = 0.0
var tactical_draw_clock := 0.0
var bond_reveal_timer := 0.0
var bond_reveal_text := ""
var bond_flash_timer := 0.0
var bond_flash_text := ""
var bond_flash_bond_id := ""
var bond_flash_line: Line2D = null
const BOND_TEXT_Z := 104
# R55: above member sprites, under the captain crown (z 95) and elite plates (z 96).
const FOOT_MARKER_Z := 94
const CLARITY_R52 := preload("res://scripts/vfx/combat_clarity.gd")
var bond_text_layer: Node2D = null
var bond_text_at := Vector2.ZERO
var bond_text_alpha := 0.0
func _ensure_bond_text_layer() -> void:
	if is_instance_valid(bond_text_layer):
		return
	bond_text_layer = Node2D.new()
	bond_text_layer.name = "BondTextLayer"
	bond_text_layer.z_as_relative = false
	bond_text_layer.z_index = BOND_TEXT_Z
	bond_text_layer.draw.connect(_draw_bond_text)
	add_child(bond_text_layer)

func _draw_bond_text() -> void:
	CLARITY_R52.begin_covers(bond_text_layer)
	if bond_text_alpha <= 0.0 or bond_flash_text == "":
		return
	var width := SWITCH_FONT.get_string_size(bond_flash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var plate := Rect2(bond_text_at + Vector2(160.0 - width * 0.5 - 10.0, -21.0), Vector2(width + 20.0, 28.0))
	# R52: the bond words sit between the two members; they step off every
	# member's body (and the HUD) instead of lying across one.
	var off := CLARITY_R52.local_off_bodies(bond_text_layer, plate, Enemy.hud_areas(), Rect2(Vector2.ZERO, get_viewport_rect().size))
	if not off.is_finite():
		return
	plate.position += off
	CLARITY_R52.rec_rect(bond_text_layer, plate, "text")
	CLARITY_R52.note_word(bond_text_layer, get_viewport().get_canvas_transform() * bond_text_layer.get_global_transform() * plate, "bond_words")
	# R53: opaque plate and words for the whole flash, gone over the last
	# WORD_EXIT_SECONDS (R52 faded them with the 0.9 s link; 19 caught
	# 「全隊減傷 5%」 half-read on the grass).
	var shown := CLARITY_R52.word_alpha(bond_flash_timer)
	bond_text_layer.draw_rect(plate, Color("08121f", shown), true)
	bond_text_layer.draw_rect(plate, Color(1.0, 0.92, 0.55, shown), false, 1.5)
	bond_text_layer.draw_string(SWITCH_FONT, bond_text_at + off, bond_flash_text, HORIZONTAL_ALIGNMENT_CENTER, 320, 19, Color(1.0, 0.95, 0.70, shown))

func _ensure_bond_flash_line() -> Line2D:
	if bond_flash_line == null or not is_instance_valid(bond_flash_line):
		bond_flash_line = Line2D.new()
		bond_flash_line.name = "BondFlashLine"
		bond_flash_line.width = 5.0
		bond_flash_line.default_color = Color(1.0, 0.92, 0.55, 1.0)
		bond_flash_line.texture = preload("res://assets/ui/r10_vector/bond_flash.svg")
		bond_flash_line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		bond_flash_line.z_index = 6
		bond_flash_line.visible = false
		add_child(bond_flash_line)
	return bond_flash_line
func trigger_bond_flash(bond_id: String) -> void:
	for definition in BOND_DEFINITIONS:
		if str(definition.get("id", "")) == bond_id:
			var effect_text: String = str(BOND_FORMATION_RESONANCE.get(bond_id, {}).get("text", ""))
			bond_flash_timer = BOND_FLASH_SECONDS
			bond_flash_bond_id = bond_id
			bond_flash_text = "%s・%s" % [str(definition.get("name", bond_id)), effect_text if effect_text != "" else "羈絆成立"]
			_ensure_bond_flash_line().visible = true
			queue_redraw()
			return
func bond_flash_node() -> Line2D:
	return _ensure_bond_flash_line()
const BOND_FLASH_SECONDS := 0.9
func bond_flash_active() -> bool:
	return bond_flash_timer > 0.0
func bond_flash_alpha() -> float:
	return clampf(bond_flash_timer / BOND_FLASH_SECONDS, 0.0, 1.0)
func formation_link_alpha() -> float:
	return 1.0 if formation_indicator_timer > FORMATION_INDICATOR_DURATION - 1.0 else 0.22
func scatter_ring_alpha() -> float:
	return 0.7 if formation_indicator_timer > FORMATION_INDICATOR_DURATION - 1.0 else 0.3
var nearest_threat: Node2D

# What each bond does from the moment it forms (the formation resonance above
# is extra). Only 星盾和聲 needs incoming damage before it shows any gain.
const BOND_BASE_EFFECT: Dictionary = {"bond_guard_echo":"全隊減傷 5%", "bond_ember_pulse":"爆裂範圍 +8%", "bond_void_rail":"緩速目標貫槍 +12%", "bond_captain_shepherd":"裂傀強化"}
const BOND_DEFINITIONS: Array[Dictionary] = [
	{"id": "bond_ember_pulse", "name": "燼脈聯爆", "hero_ids": ["ember_grenadier", "pulse_artificer"]},
	{"id": "bond_void_rail", "name": "縫獵協議", "hero_ids": ["void_weaver", "rift_sniper"]},
	{"id": "bond_guard_echo", "name": "星盾和聲", "hero_ids": ["orbit_guard", "echo_singer"]},
	{"id": "bond_captain_shepherd", "name": "牧長裂約", "hero_ids": ["rift_captain", "rift_shepherd"]},
]

const QUALITATIVE_UPGRADES: Dictionary = {
	"linear": [
		{
			"upgrade_kind": "riftline_fork",
			"name": "裂線分叉",
			"description": "命中後裂出 ±20° 碎彈，裂片傷害 50%"
		}
	],
	"orbit": [
		{
			"upgrade_kind": "orbit_resonance",
			"name": "星環共鳴",
			"description": "星環命中使敵人短暫易傷 +20%"
		}
	],
	"explosion": [
		{
			"upgrade_kind": "pulse_embers",
			"name": "脈衝餘燼",
			"description": "爆炸留下 1.2 秒低傷燃燒區"
		}
	],
	"chain_lightning": [
		{
			"upgrade_kind": "chain_overload",
			"name": "雷鏈過載",
			"description": "雷鏈末跳引發小範圍爆裂"
		},
		{
			"upgrade_kind": "magnetic_reclaim",
			"name": "磁暴回收",
			"description": "擊殺時短距吸引附近 XP"
		}
	],
	"boomerang": [
		{
			"upgrade_kind": "boomerang_rebound",
			"name": "返刃共振",
			"description": "迴旋鏢返場可二次命中；每級提高返場傷害與穿透"
		}
	],
	"homing_missile": [
		{
			"upgrade_kind": "missile_guidance",
			"name": "獵隙導引",
			"description": "飛彈轉向更快；第 2 級提高重取目標頻率與鎖定距離"
		}
	],
	"grenade_lob": [
		{
			"upgrade_kind": "grenade_cluster",
			"name": "分裂燼彈",
			"description": "榴彈落地後追加小範圍連爆。"
		}
	],
	"void_net": [
		{
			"upgrade_kind": "void_anchor",
			"name": "虛空錨點",
			"description": "力場持續更久，減速更強。"
		}
	],
	"rail_lance": [
		{
			"upgrade_kind": "rail_focus",
			"name": "裂光校準",
			"description": "狙擊線更寬，貫通傷害更穩定。"
		}
	],
	"echo_hymn": [
		{
			"upgrade_kind": "echo_crescendo",
			"name": "漸強和聲",
			"description": "治療量與增傷光環持續時間提升。"
		}
	],
	"rift_construct": [
		{
			"upgrade_kind": "construct_anchor",
			"name": "裂錨定駐",
			"description": "第 1 級：壽命 +1.2 秒、半徑 +8；第 2 級：每次並肩投放 2 具，單具傷害 ×0.85。"
		}
	]
}


func start_squad() -> Node:
	clear_squad()
	if squad_data != null:
		squad_data = squad_data.duplicate(true)
	if squad_data == null:
		return null

	var starting_heroes: Array = squad_data.get("starting_heroes")
	for index in range(starting_heroes.size()):
		var hero_data: Resource = starting_heroes[index]
		if hero_data == null:
			continue
		_spawn_member(hero_data, index == 0)
	recompute_bonds()
	_ensure_ground_template()

	return leader


# R51: the formation's shape drawn on the ground under the squad
# (formation_ground_template.gd): V, circle or spread dots, morphing on a switch.
const GROUND_TEMPLATE := preload("res://scripts/heroes/formation_ground_template.gd")
const LINES := preload("res://scripts/vfx/combat_lines.gd")
var ground_template: Node2D = null

func _ensure_ground_template() -> void:
	if is_instance_valid(ground_template):
		return
	ground_template = GROUND_TEMPLATE.new()
	add_child(ground_template)
	ground_template.setup(self)


func clear_squad() -> void:
	for member in members:
		if member != null and is_instance_valid(member):
			member.queue_free()
	members.clear()
	member_ids.clear()
	recruited_once.clear()
	dead_ids.clear()
	active_bonds.clear()
	leader = null
	bond_reveal_timer = 0.0
	bond_reveal_text = ""
	nearest_threat = null
	formation_id = FORMATION_ORDER[0]
	formation_cooldown = 0.0
	formation_switch_count = 0
	formation_indicator_timer = 0.0
	_resonance_regen_accumulator = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_ensure_foot_layer()
	tactical_draw_clock += delta
	bond_reveal_timer = maxf(0.0, bond_reveal_timer - delta)
	bond_flash_timer = maxf(0.0, bond_flash_timer - delta)
	if bond_flash_line != null and is_instance_valid(bond_flash_line):
		if bond_flash_timer > 0.0 and bond_flash_bond_id != "":
			for definition in BOND_DEFINITIONS:
				if str(definition.get("id", "")) == bond_flash_bond_id:
					var fa: Node = get_member_by_id(str(definition.hero_ids[0]))
					var fb: Node = get_member_by_id(str(definition.hero_ids[1]))
					if fa is Node2D and fb is Node2D and is_instance_valid(fa) and is_instance_valid(fb):
						bond_flash_line.points = PackedVector2Array([to_local(fa.global_position), to_local(fb.global_position)])
						bond_flash_line.default_color = Color(1.0, 0.92, 0.55, bond_flash_alpha())
						bond_flash_line.visible = true
		else:
			bond_flash_line.visible = false
	if tactical_draw_clock >= 0.05:
		tactical_draw_clock = 0.0
		if is_instance_valid(leader) and GameManager.game_running:
			nearest_threat = EntityFactory.find_nearest_enemy(leader.global_position,420.0)
		queue_redraw()
		if is_instance_valid(foot_layer):
			foot_layer.queue_redraw()
	if formation_cooldown > 0.0:
		formation_cooldown = maxf(0.0, formation_cooldown - delta)
	if formation_indicator_timer > 0.0:
		formation_indicator_timer = maxf(0.0, formation_indicator_timer - delta)
		queue_redraw()
	_tick_formation_resonance(delta)


func _tick_formation_resonance(delta: float) -> void:
	var regen := get_formation_regen_per_second()
	if regen <= 0.0 or not GameManager.game_running or get_tree().paused:
		_resonance_regen_accumulator = 0.0
		return
	_resonance_regen_accumulator += delta
	if _resonance_regen_accumulator >= 1.0:
		_resonance_regen_accumulator -= 1.0
		var before := 0.0
		for member in get_members():
			before += member.current_hp
		for member in get_members():
			if GameManager.active_starting_node=="bond_harmony" and member.global_position.distance_to(leader.global_position)>RING_INNER_RADIUS: continue
			var previous: float=member.current_hp
			member.heal(regen)
			var restored: float=member.current_hp-previous
			GameManager.record_support("echo_singer",restored,0)
			if GameManager.active_starting_node=="bond_harmony": GameManager.starting_benefits.healing+=maxf(0,restored-maxf(0,regen-1.0))
		var after := 0.0
		for member in get_members():
			after += member.current_hp
		if after > before:
			GameManager.bond_benefits.healing += after-before
			GameManager.bond_benefits.triggers += 1


# ---------------------------------------------------------------- 陣形戰術

const FOOT_GLOW_RADIUS := 13.0
const FOOT_GLOW_ALPHA := 0.18
var foot_layer: Node2D = null

func foot_glow_radius() -> float:
	return FOOT_GLOW_RADIUS

# R55: one pale-cyan disc with a white-gold rim per living member, drawn above
# the sprites so a packed ring can be counted in a glance. The ground dots in
# _draw stay (they sit under bodies). Radii 96 / 158 are not involved.
func _ensure_foot_layer() -> void:
	if is_instance_valid(foot_layer):
		return
	foot_layer = Node2D.new()
	foot_layer.name = "FootMarkers"
	foot_layer.z_as_relative = false
	foot_layer.z_index = FOOT_MARKER_Z
	foot_layer.draw.connect(_draw_foot_markers)
	add_child(foot_layer)

func _draw_foot_markers() -> void:
	if leader == null or not is_instance_valid(leader) or not GameManager.game_running:
		return
	for member in get_members():
		if not is_instance_valid(member) or not bool(member.get("is_alive")):
			continue
		var foot: Vector2 = foot_layer.to_local(member.global_position) + Vector2(0, 18)
		var radius := 13.0 if member == leader else 10.0
		foot_layer.draw_circle(foot, radius + 3.2, Color(0.02, 0.04, 0.07, 0.96))
		foot_layer.draw_arc(foot, radius, 0.0, TAU, 28, Color("f6e7b8"), 2.8, true)
		foot_layer.draw_circle(foot, radius - 2.2, Color("e8fbff", 0.98))

func get_formation_id() -> String:
	return formation_id


func get_formation_definition(id: String = "") -> Dictionary:
	return FORMATION_DEFINITIONS.get(formation_id if id == "" else id, FORMATION_DEFINITIONS["wedge"])


func get_formation_name() -> String:
	return str(get_formation_definition().get("name", ""))


func get_formation_switch_cooldown_duration() -> float:
	var duration := FORMATION_SWITCH_COOLDOWN
	if has_living_passive("guard"):
		duration *= FORMATION_GUARD_COOLDOWN_MULTIPLIER
	if GameManager.active_starting_node=="spec_step": duration*=1.75
	return duration


func get_formation_cooldown_remaining() -> float:
	return formation_cooldown


func can_switch_formation() -> bool:
	return formation_cooldown <= 0.0 and leader != null and is_instance_valid(leader)


func cycle_formation() -> bool:
	var index := FORMATION_ORDER.find(formation_id)
	return set_formation(FORMATION_ORDER[(index + 1) % FORMATION_ORDER.size()])


func set_formation(new_id: String, force: bool = false) -> bool:
	if not FORMATION_DEFINITIONS.has(new_id) or new_id == formation_id:
		return false
	if not force and not can_switch_formation():
		return false
	formation_id = new_id
	formation_switch_count += 1
	if GameManager.active_starting_node=="spec_step": GameManager.starting_step_timer=2.0
	formation_cooldown = get_formation_switch_cooldown_duration()
	formation_indicator_timer = FORMATION_INDICATOR_DURATION
	var resonance_ids := get_active_resonance_ids()
	if not resonance_ids.is_empty():
		trigger_bond_flash(str(resonance_ids[0]))
	if has_living_passive("guard"):
		apply_temporary_shield(14.0, 2.5)
	if AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("recruit", false, -6.0, 0.88 + 0.08 * float(FORMATION_ORDER.find(new_id)))
	if GameManager.has_signal("toast_requested"):
		var text := "%s：%s" % [get_formation_name(), str(get_formation_definition().get("effect", ""))]
		var shorts := PackedStringArray()
		for bond_id in get_active_resonance_ids():
			shorts.append(str(BOND_FORMATION_RESONANCE[bond_id].get("short", bond_id)))
		if not shorts.is_empty():
			text += "\n共鳴：" + "、".join(shorts)
		GameManager.show_toast(text,"formation")
	if AchievementProgress != null and AchievementProgress.has_method("record_formation_switch"):
		AchievementProgress.record_formation_switch()
	queue_redraw()
	GameManager.queue_stats_emit()
	return true


func has_living_passive(passive: String) -> bool:
	for member in members:
		if member != null and is_instance_valid(member) and bool(member.get("is_alive")) and str(member.get("passive_id")) == passive:
			return true
	return false


func _living_passive_value(passive: String) -> float:
	for member in members:
		if member != null and is_instance_valid(member) and bool(member.get("is_alive")) and str(member.get("passive_id")) == passive:
			var hero_data_value: Variant = member.get("hero_data")
			if hero_data_value is Resource:
				return float((hero_data_value as Resource).get("passive_value"))
	return 0.0


func get_active_resonance_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for bond_id in BOND_FORMATION_RESONANCE.keys():
		if active_bonds.has(bond_id) and str(BOND_FORMATION_RESONANCE[bond_id].get("formation", "")) == formation_id:
			ids.append(str(bond_id))
	return ids


func get_active_resonance_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for bond_id in get_active_resonance_ids():
		texts.append(str(BOND_FORMATION_RESONANCE[bond_id].get("text", bond_id)))
	return texts


func get_formation_damage_multiplier() -> float:
	var multiplier := float(get_formation_definition().get("damage", 1.0))
	for bond_id in get_active_resonance_ids():
		multiplier *= float(BOND_FORMATION_RESONANCE[bond_id].get("damage", 1.0))
	if formation_id == "wedge":
		multiplier *= 1.0 + _living_passive_value("blast")
	if is_instance_valid(GameManager.tactical_director) and is_instance_valid(GameManager.tactical_director.relay) and GameManager.tactical_director.relay.counter_timer > 0:
		multiplier *= 1.2
	return multiplier


func get_formation_incoming_multiplier() -> float:
	return float(get_formation_definition().get("incoming", 1.0))


func get_formation_pickup_multiplier() -> float:
	return float(get_formation_definition().get("pickup", 1.0)) * (1.0 + _living_passive_value("support")) * (1.35 if GameManager.active_starting_node=="spec_collect" and formation_id=="scatter" else 1.0)


func get_formation_speed_multiplier() -> float:
	var multiplier := float(get_formation_definition().get("speed", 1.0))
	if GameManager.active_starting_node=="crew_scout": multiplier*=1.12
	if GameManager.active_starting_node=="spec_escort" and GameManager.run_mode=="campaign": multiplier*=0.88
	if GameManager.active_starting_node=="spec_step" and GameManager.starting_step_timer>0: multiplier*=1.25
	return multiplier


func get_follower_speed_multiplier() -> float:
	return get_formation_speed_multiplier() * (1.0 + _living_passive_value("scout"))


func get_formation_regen_per_second() -> float:
	var regen := 0.0
	for bond_id in get_active_resonance_ids():
		regen += float(BOND_FORMATION_RESONANCE[bond_id].get("regen", 0.0))
	if GameManager.active_starting_node=="bond_harmony" and has_active_bond("bond_guard_echo") and formation_id=="ring": regen+=1.0
	return regen


func get_formation_debug_state() -> Dictionary:
	return {
		"formation": formation_id,
		"switches": formation_switch_count,
		"cooldown": formation_cooldown,
		"damage": get_formation_damage_multiplier(),
		"incoming": get_formation_incoming_multiplier(),
		"pickup": get_formation_pickup_multiplier(),
		"speed": get_formation_speed_multiplier(),
		"regen": get_formation_regen_per_second(),
		"resonance": get_active_resonance_ids()
	}


func _draw() -> void:
	bond_text_alpha = 0.0
	_ensure_bond_text_layer()
	bond_text_layer.queue_redraw()
	if leader == null or not is_instance_valid(leader) or not GameManager.game_running:
		return
	# R53 (B1): the marks on the ground take the ground template's colour (the
	# wedge's pale lemon, not the HUD's orange-red), so nothing of ours on the
	# field shares the enemy cues' red family (combat_lines.gd).
	var color: Color = GROUND_TEMPLATE.COLORS.get(formation_id, get_formation_definition().get("color", Color.WHITE))
	var origin := to_local(leader.global_position)
	var forward: Vector2 = leader.get_locomotion_facing_direction()
	# R54: while the bud's "走N秒" hint is up, it is the only direction mark.
	if is_instance_valid(nearest_threat) and nearest_threat.is_active and not LINES.bloom_walk_hint_up(self):
		var point := to_local(nearest_threat.global_position)
		draw_arc(point,22,0,TAU,28,Color("ff586f"),2.0,true)
		draw_polyline(PackedVector2Array([point+Vector2(-9,-42),point+Vector2(0,-32),point+Vector2(9,-42)]),Color("ff8999"),3,true)
	if formation_id == "ring":
		# This boundary is the exact spatial cover test below.
		draw_circle(origin, RING_INNER_RADIUS, Color(color, 0.055))
		draw_arc(origin, RING_INNER_RADIUS, 0, TAU, 64, Color(color, formation_link_alpha()), 2.2, true)
		for angle in range(8):
			var point := origin + Vector2.from_angle(angle * TAU / 8) * RING_INNER_RADIUS
			draw_line(point - Vector2(4, 0), point + Vector2(4, 0), color, 2, true)
	# R53 (B1): no second wedge V here. The R42 thin V (tip 135 px ahead, the
	# captain at its open end) doubled the ground template's V; the template
	# now draws the wedge as a small V with the captain at its point. The small
	# chevrons at each member's feet went too (more arrows); foot rings stay.
	for member in get_members():
		if not is_instance_valid(member) or not member.is_alive:
			continue
		var point := to_local(member.global_position)
		var foot := point + Vector2(0, 14)
		draw_arc(foot, 14.5, 0, TAU, 24, Color(0.01, 0.03, 0.06, 0.92), 3.5, true)
		draw_circle(foot, 13.0, Color(color, 0.18))
		draw_arc(foot, 13.0, 0, TAU, 24, Color(color, 0.75), 1.8, true)
		# R54: one pale dot per member, so a packed ring still counts.
		draw_circle(foot, 5.5, Color(0.02, 0.05, 0.08, 0.96))
		draw_circle(foot, 3.2, Color("e8fbff", 0.96))
		# Captain uses a double diamond, companions a small formation ring.
		if member == leader:
			var diamond := PackedVector2Array([point + Vector2(0,-17),point + Vector2(23,0),point + Vector2(0,13),point + Vector2(-23,0),point + Vector2(0,-17)])
			draw_polyline(diamond, Color("dcf9ff"), 2.2, true)
		else:
			draw_arc(point, 16, 0, TAU, 24, Color(color,0.85), 1.8, true)
		if formation_id == "scatter" and member == leader:
			# R11: only the captain shows the pickup radius; eight overlapping dashed
			# rings filled the artillery stage with green strokes.
			var radius: float = member.get_pickup_radius()
			for segment in range(12):
				draw_arc(point, radius, segment * TAU / 12, (segment + 0.55) * TAU / 12, 4, Color(color, scatter_ring_alpha()), 1.8, true)
	if formation_indicator_timer > 0.0:
		_draw_formation_switch(origin, forward, color)
	if bond_reveal_timer > 0:
		for definition in active_bonds.values():
			var a: Node = get_member_by_id(definition.hero_ids[0])
			var b: Node = get_member_by_id(definition.hero_ids[1])
			if is_instance_valid(a) and is_instance_valid(b):
				draw_line(to_local(a.global_position),to_local(b.global_position),Color("e4b7ff"),2,true)
	if bond_flash_timer > 0.0 and bond_flash_bond_id != "":
		for definition in BOND_DEFINITIONS:
			if str(definition.get("id", "")) != bond_flash_bond_id:
				continue
			var fa: Node = get_member_by_id(str(definition.hero_ids[0]))
			var fb: Node = get_member_by_id(str(definition.hero_ids[1]))
			if fa is Node2D and fb is Node2D and is_instance_valid(fa) and is_instance_valid(fb):
				var flash_a := bond_flash_alpha()
				draw_line(to_local(fa.global_position), to_local(fb.global_position), Color(0.05, 0.02, 0.10, 0.85 * flash_a), 9, true)
				draw_line(to_local(fa.global_position), to_local(fb.global_position), Color(1.0, 0.92, 0.55, flash_a), 4.5, true)
				for member in [fa, fb]:
					draw_arc(to_local(member.global_position), 30.0 + (1.0 - flash_a) * 14.0, 0, TAU, 28, Color(1.0, 0.92, 0.55, flash_a), 3.5, true)
				var mid := (to_local(fa.global_position) + to_local(fb.global_position)) * 0.5 + Vector2(-160, -34)
				# R16: the bond line yields to the switch card and seal badges that
				# fire on the same formation switch; the gold link still shows.
				var text_screen := get_viewport().get_canvas_transform() * get_global_transform() * (mid + Vector2(160, -8))
				if bond_flash_text != "" and not Enemy.label_area_reserved(text_screen, 40.0):
					# R39: the words go to a layer above the heroes, on a dark plate,
					# so a member walking past no longer cuts the line in half.
					bond_text_at = mid
					bond_text_alpha = flash_a
				for member in [fa, fb]:
					draw_arc(to_local(member.global_position),23,0,TAU,28,Color("e4b7ff"),2.5,true)


# Switch moment: the ground motif of the new formation spreads from the
# captain, each living companion gets a tether to its real new slot and the
# formation name rises once. Presentation only; slots and stats are unchanged.
func _draw_formation_switch(origin: Vector2, forward: Vector2, color: Color) -> void:
	var t := clampf(1.0 - formation_indicator_timer / FORMATION_INDICATOR_DURATION, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.55, 1.0, t)
	var reach := lerpf(40.0, 150.0, smoothstep(0.0, 0.6, t))
	var ink := Color("08121f", 0.75 * fade)
	match formation_id:
		"wedge":
			# R54: those three chevrons are a second direction while the bud hint is up.
			if not LINES.bloom_walk_hint_up(self):
				for i in range(3):
					var tip := origin + forward * (reach - i * 34.0)
					var side := forward.orthogonal() * (26.0 + i * 8.0)
					var chevron := PackedVector2Array([tip - forward * 22 + side, tip, tip - forward * 22 - side])
					draw_polyline(chevron, ink, 7, true)
					draw_polyline(chevron, Color(color, 0.95 * fade), 3.5, true)
		"ring":
			for i in range(2):
				var radius := reach * (0.72 + i * 0.28)
				draw_arc(origin, radius, 0, TAU, 48, ink, 7, true)
				draw_arc(origin, radius, 0, TAU, 48, Color(color, 0.9 * fade), 3, true)
		_:
			for i in range(10):
				var point := origin + Vector2.from_angle(i * TAU / 10.0 + t) * reach
				draw_circle(point, 7, ink)
				draw_circle(point, 4.5, Color(color, 0.95 * fade))
	for member in get_members():
		if not is_instance_valid(member) or member == leader or not member.is_alive:
			continue
		var from := to_local(member.global_position)
		var slot := to_local(get_formation_world_position(member.formation_index))
		if from.distance_to(slot) > 12.0:
			draw_dashed_line(from, slot, Color(color, 0.8 * fade), 2.0, 8.0, true)
			draw_circle(slot, 5, Color(color, 0.9 * fade))
	var label := get_formation_name()
	var at := origin + Vector2(-120, -96 - 18.0 * smoothstep(0.0, 0.4, t))
	draw_string_outline(SWITCH_FONT, at, label, HORIZONTAL_ALIGNMENT_CENTER, 240, 26, 8, Color("08121f", 0.9 * fade))
	draw_string(SWITCH_FONT, at, label, HORIZONTAL_ALIGNMENT_CENTER, 240, 26, Color(color.lightened(0.25), fade))


func select_formation_target(owner: Node2D, max_range: float) -> Node2D:
	var nearest := EntityFactory.find_nearest_enemy(owner.global_position, max_range)
	if formation_id != "wedge" or not is_instance_valid(leader):
		return nearest
	var forward: Vector2 = leader.get_locomotion_facing_direction()
	var best: Node2D = null
	var distance := INF
	for enemy in EntityFactory.get_enemies_in_radius(owner.global_position,max_range):
		var offset: Vector2 = enemy.global_position - leader.global_position
		if offset.normalized().dot(forward) < 0.35:
			continue
		var candidate: float = owner.global_position.distance_squared_to(enemy.global_position)
		if candidate < distance:
			distance = candidate
			best = enemy
	return best if best != null else nearest


func get_spatial_cover_multiplier(target: Node) -> float:
	if formation_id != "ring" or not is_instance_valid(leader) or not is_instance_valid(target) or not target is Node2D:
		return 1.0
	return 0.92 if leader.global_position.distance_to(target.global_position) <= RING_INNER_RADIUS else 1.0


func _spawn_member(hero_data: Resource, leader_flag: bool) -> Node:
	if hero_data == null:
		return null

	var slot_index: int = members.size()
	var spawn_position := Vector2.ZERO
	if leader != null and is_instance_valid(leader):
		spawn_position = get_formation_world_position(slot_index)

	var hero := EntityFactory.spawn_hero(hero_data, spawn_position, leader_flag, self, slot_index)
	members.append(hero)
	var hero_id: String = str(hero_data.get("id"))
	member_ids[hero_id] = true
	recruited_once[hero_id] = true
	if leader_flag:
		leader = hero
	return hero


func build_upgrade_pool(base_pool: Array) -> Array:
	var pool: Array = base_pool.duplicate(true)
	_append_recruit_options(pool)
	_append_weapon_upgrade_options(pool)
	return pool


func _append_recruit_options(pool: Array) -> void:
	if squad_data == null:
		return
	if get_member_count() >= int(squad_data.get("max_members")):
		return
	var next_slot := get_member_count() + 1
	if not _can_offer_recruit_for_slot(next_slot):
		return
	var recruit_weight := _recruit_option_weight(next_slot)

	var available_heroes: Array = squad_data.get("available_heroes")
	for hero_data in available_heroes:
		if hero_data == null:
			continue
		var hero_id: String = str(hero_data.get("id"))
		if member_ids.has(hero_id) or recruited_once.has(hero_id) or dead_ids.has(hero_id):
			continue
		if not _starting_recruit_allowed(hero_id): continue
		var recruit_description: String = str(hero_data.get("description"))
		var hero_quote_value = hero_data.get("quote")
		var hero_quote: String = str(hero_quote_value) if hero_quote_value != null else ""
		if not hero_quote.is_empty():
			recruit_description = "「%s」\n%s" % [hero_quote, recruit_description]
		pool.append({
			"id": "recruit_hero",
			"hero_id": hero_id,
			"name": "招募：" + str(hero_data.get("display_name")),
			"description": recruit_description,
			"weight": recruit_weight
		})


func _append_weapon_upgrade_options(pool: Array) -> void:
	for member in members:
		if member == null or not is_instance_valid(member):
			continue
		var hero_name: String = str(member.get("display_name"))
		var weapon_order: Array = member.get("weapon_order")
		var weapons: Dictionary = member.get("weapons")
		for weapon_id in weapon_order:
			var weapon: Node = weapons.get(weapon_id)
			if weapon == null or not is_instance_valid(weapon):
				continue
			var weapon_data: Resource = weapon.get("data")
			if weapon_data == null:
				continue
			var numeric_weight: float = _numeric_upgrade_weight(member, weapon_data)
			pool.append({
				"id": "upgrade_hero_weapon",
				"hero_id": str(member.get("hero_id")),
				"weapon_id": str(weapon_id),
				"upgrade_kind": "weapon_damage",
				"name": hero_name + "：" + str(weapon_data.get("display_name")) + "增幅",
				"description": "+%s 傷害" % _format_number(float(weapon_data.get("damage_upgrade"))),
				"weight": numeric_weight,
				"max_level": int(NUMERIC_UPGRADE_MAX_LEVELS.get("weapon_damage", 5)),
				"level_key": _weapon_level_key(member, weapon_id, "weapon_damage")
			})
			if _weapon_has_meaningful_cooldown_upgrade(weapon_data):
				pool.append({
					"id": "upgrade_hero_weapon",
					"hero_id": str(member.get("hero_id")),
					"weapon_id": str(weapon_id),
					"upgrade_kind": "weapon_cooldown",
					"name": hero_name + "：" + str(weapon_data.get("display_name")) + "冷卻",
					"description": "冷卻 -%d%%" % int(round((1.0 - float(weapon_data.get("cooldown_upgrade_multiplier"))) * 100.0)),
					"weight": numeric_weight,
					"max_level": int(NUMERIC_UPGRADE_MAX_LEVELS.get("weapon_cooldown", 4)),
					"level_key": _weapon_level_key(member, weapon_id, "weapon_cooldown")
				})
			pool.append({
				"id": "upgrade_hero_weapon",
				"hero_id": str(member.get("hero_id")),
				"weapon_id": str(weapon_id),
				"upgrade_kind": "weapon_projectiles",
				"name": hero_name + "：" + str(weapon_data.get("display_name")) + "擴張",
				"description": _get_count_upgrade_description(weapon_data),
				"weight": numeric_weight,
				"max_level": int(NUMERIC_UPGRADE_MAX_LEVELS.get("weapon_projectiles", 3)),
				"level_key": _weapon_level_key(member, weapon_id, "weapon_projectiles")
			})
			_append_qualitative_upgrade_options(pool, member, weapon_id, weapon_data, hero_name)
			_append_evolution_upgrade_option(pool, member, weapon_id, weapon_data, hero_name)


func _append_qualitative_upgrade_options(pool: Array, member: Node, weapon_id: String, weapon_data: Resource, hero_name: String) -> void:
	var behavior_id := str(weapon_data.get("behavior_id"))
	var definitions: Array = QUALITATIVE_UPGRADES.get(behavior_id, [])
	if weapon_data.has_method("get_qualitative_upgrade_definitions"):
		definitions = weapon_data.call("get_qualitative_upgrade_definitions")
	for definition in definitions:
		var upgrade_kind := str(definition.get("upgrade_kind", ""))
		if weapon_data.has_method("can_apply_upgrade") and not weapon_data.can_apply_upgrade(upgrade_kind):
			continue
		var max_level := 1
		if weapon_data.has_method("get_modifier_max_level"):
			max_level = int(weapon_data.get_modifier_max_level(upgrade_kind))
		pool.append({
			"id": "upgrade_hero_weapon",
			"hero_id": str(member.get("hero_id")),
			"weapon_id": str(weapon_id),
			"upgrade_kind": upgrade_kind,
			"name": hero_name + "：" + str(definition.get("name", "質變升級")),
			"description": str(definition.get("description", "")),
			"weight": 4 if bool(member.get("is_leader")) else 3,
			"max_level": max_level,
			"level_key": _weapon_level_key(member, weapon_id, upgrade_kind),
			"upgrade_category": "qualitative"
		})


func _append_evolution_upgrade_option(pool: Array, member: Node, weapon_id: String, weapon_data: Resource, hero_name: String) -> void:
	if weapon_data == null or not weapon_data.has_method("can_offer_evolution"):
		return
	if not weapon_data.can_offer_evolution(int(GameManager.get("level"))):
		return
	var definition: Dictionary = weapon_data.get_evolution_definition()
	var evolution_id := str(definition.get("evolution_id", ""))
	if evolution_id == "":
		return
	pool.append({
		"id": "upgrade_hero_weapon",
		"hero_id": str(member.get("hero_id")),
		"weapon_id": str(weapon_id),
		"upgrade_kind": evolution_id,
		"name": hero_name + "：" + str(definition.get("name", "武器進化")),
		"description": str(definition.get("description", "武器進化為新形態。")),
		"weight": 9 if bool(member.get("is_leader")) else 8,
		"max_level": 1,
		"level_key": _weapon_level_key(member, weapon_id, evolution_id),
		"upgrade_category": "evolution"
	})


func _weapon_has_meaningful_cooldown_upgrade(weapon_data: Resource) -> bool:
	if float(weapon_data.get("cooldown")) <= 0.0:
		return false
	return float(weapon_data.get("cooldown_upgrade_multiplier")) < 0.999


func _numeric_upgrade_weight(member: Node, weapon_data: Resource) -> float:
	var weight := LEADER_WEAPON_WEIGHT_MULTIPLIER if member != null and bool(member.get("is_leader")) else FOLLOWER_WEAPON_WEIGHT_MULTIPLIER
	if weapon_data != null and weapon_data.has_method("is_evolved") and weapon_data.is_evolved():
		weight *= 0.35
	return weight


func _weapon_level_key(member: Node, weapon_id: String, upgrade_kind: String) -> String:
	return "%s|%s|%s" % [str(member.get("hero_id")), str(weapon_id), upgrade_kind]


func apply_upgrade(upgrade: Dictionary) -> void:
	var upgrade_id: String = upgrade.get("id", "")
	match upgrade_id:
		"recruit_hero":
			recruit_hero(str(upgrade.get("hero_id", "")))
		"upgrade_hero_weapon":
			var hero := get_member_by_id(str(upgrade.get("hero_id", "")))
			var upgrade_kind := str(upgrade.get("upgrade_kind", "weapon_damage"))
			if hero != null and hero.has_method("upgrade_weapon"):
				var applied: bool = hero.upgrade_weapon(str(upgrade.get("weapon_id", "")), upgrade_kind)
				if applied and upgrade_kind == "magnetic_reclaim" and GameManager.has_method("enable_magnetic_reclaim"):
					GameManager.enable_magnetic_reclaim()
				if applied and str(upgrade.get("upgrade_category", "")) == "evolution" and AchievementProgress != null and AchievementProgress.has_method("record_evolution"):
					AchievementProgress.record_evolution()
		_:
			if leader != null and is_instance_valid(leader) and leader.has_method("apply_personal_upgrade"):
				leader.apply_personal_upgrade(upgrade)

	GameManager.emit_stats()


func heal_members(amount: float) -> bool:
	var applied := false
	for member in get_members():
		if member == null or not is_instance_valid(member):
			continue
		if member.has_method("heal"):
			applied = member.heal(amount) or applied
	return applied


func can_heal_members() -> bool:
	for member in get_members():
		if member == null or not is_instance_valid(member):
			continue
		if bool(member.get("is_alive")) == false:
			continue
		if float(member.get("current_hp")) < float(member.get("max_hp")):
			return true
	return false


func apply_temporary_shield(amount: float, duration: float) -> bool:
	var applied := false
	for member in get_members():
		if member == null or not is_instance_valid(member):
			continue
		if member.has_method("add_temporary_shield"):
			member.add_temporary_shield(amount, duration)
			applied = true
	return applied


func apply_random_qualitative_upgrade() -> bool:
	var options: Array = _collect_available_qualitative_options()
	if options.is_empty():
		return false
	var option: Dictionary = options[randi() % options.size()]
	return apply_qualitative_upgrade(
		str(option.get("hero_id", "")),
		str(option.get("weapon_id", "")),
		str(option.get("upgrade_kind", ""))
	)


func has_available_qualitative_upgrade() -> bool:
	return not _collect_available_qualitative_options().is_empty()


func get_available_qualitative_shop_options() -> Array:
	return _collect_available_qualitative_options()


func can_apply_qualitative_upgrade(hero_id: String, weapon_id: String, upgrade_kind: String) -> bool:
	var hero := get_member_by_id(hero_id)
	if hero == null or not is_instance_valid(hero):
		return false
	var weapons: Dictionary = hero.get("weapons")
	var weapon: Node = weapons.get(weapon_id)
	if weapon == null or not is_instance_valid(weapon):
		return false
	var weapon_data: Resource = weapon.get("data")
	if weapon_data == null or not weapon_data.has_method("can_apply_upgrade"):
		return false
	return weapon_data.can_apply_upgrade(upgrade_kind)


func apply_qualitative_upgrade(hero_id: String, weapon_id: String, upgrade_kind: String) -> bool:
	if not can_apply_qualitative_upgrade(hero_id, weapon_id, upgrade_kind):
		return false
	var hero := get_member_by_id(hero_id)
	if hero == null or not hero.has_method("upgrade_weapon"):
		return false
	var applied: bool = hero.upgrade_weapon(weapon_id, upgrade_kind)
	if applied and upgrade_kind == "magnetic_reclaim" and GameManager.has_method("enable_magnetic_reclaim"):
		GameManager.enable_magnetic_reclaim()
	return applied


func _collect_available_qualitative_options() -> Array:
	var options: Array = []
	for member in members:
		if member == null or not is_instance_valid(member):
			continue
		var hero_name: String = str(member.get("display_name"))
		var weapon_order: Array = member.get("weapon_order")
		var weapons: Dictionary = member.get("weapons")
		for weapon_id in weapon_order:
			var weapon: Node = weapons.get(weapon_id)
			if weapon == null or not is_instance_valid(weapon):
				continue
			var weapon_data: Resource = weapon.get("data")
			if weapon_data == null:
				continue
			_append_qualitative_upgrade_options(options, member, str(weapon_id), weapon_data, hero_name)
	return options


func has_weapon_modifier(modifier_id: String) -> bool:
	for member in members:
		if member == null or not is_instance_valid(member):
			continue
		var weapons: Dictionary = member.get("weapons")
		for weapon_id in weapons.keys():
			var weapon: Node = weapons.get(weapon_id)
			if weapon == null or not is_instance_valid(weapon):
				continue
			var weapon_data: Resource = weapon.get("data")
			if weapon_data != null and weapon_data.has_method("has_modifier") and weapon_data.has_modifier(modifier_id):
				return true
	return false


func recruit_hero(hero_id: String) -> bool:
	if not _starting_recruit_allowed(hero_id): return false
	if squad_data == null or hero_id == "" or member_ids.has(hero_id) or recruited_once.has(hero_id) or dead_ids.has(hero_id):
		return false
	if get_member_count() >= int(squad_data.get("max_members")):
		return false

	var hero_data: Resource = squad_data.get_hero_data(hero_id)
	if hero_data == null:
		return false

	var hero := _spawn_member(hero_data, false)
	if hero != null and GameManager.has_method("apply_current_meta_progress_to_member"):
		GameManager.apply_current_meta_progress_to_member(hero)
	if hero != null and AchievementProgress != null and AchievementProgress.has_method("record_squad_size"):
		AchievementProgress.record_squad_size(get_member_count(), int(squad_data.get("max_members")))
	if hero != null and AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("recruit", false, -3.0, 1.06)
	recompute_bonds()
	return true


func member_died(member: Node) -> void:
	members.erase(member)
	if member != null:
		var hero_id: String = str(member.get("hero_id"))
		member_ids.erase(hero_id)
		dead_ids[hero_id] = true
	_reindex_formation()
	recompute_bonds()


func recompute_bonds() -> void:
	# Bond timing specification (DESIGN §3.2 / GROK §3.3 closure):
	# - membership events (start/recruit/death/reset) are the only flag recompute
	#   triggers; there is no per-frame roster scan;
	# - weapon modifiers are pull-based and read active_bonds at cast/tick time,
	#   so qualitative upgrades, evolutions, and runtime rebuilds cannot cache a
	#   stale radius/damage/heal modifier;
	# - growth changes still rebuild each WeaponData stats cache normally;
	# - a bond cap decrease is exceptional and eagerly syncs runtime limits in
	#   this same event cycle;
	# - excess constructs are reclaimed oldest-first (FIFO), shattering only
	#   while their shepherd owner remains alive; owner death releases all with
	#   trigger_shatter=false from Hero._die().
	var previous := active_bonds.keys()
	active_bonds.clear()
	for definition in BOND_DEFINITIONS:
		var enabled := true
		for hero_id_value in definition.get("hero_ids", []):
			var member := get_member_by_id(str(hero_id_value))
			if member == null or not is_instance_valid(member) or not bool(member.get("is_alive")):
				enabled = false
				break
		if enabled:
			active_bonds[str(definition.get("id", ""))] = definition
	_sync_dynamic_bond_limits()
	if active_bonds.is_empty():
		bond_reveal_text = ""
		bond_reveal_timer = 0.0
	for id in active_bonds:
		if not previous.has(id):
			var definition: Dictionary = active_bonds[id]
			var names := PackedStringArray()
			for hero_id in definition.hero_ids:
				var member := get_member_by_id(hero_id)
				var data: Variant = member.get("hero_data")
				names.append(str(data.get("display_name")) if data is Resource else str(hero_id))
			var effect: String = str(BOND_BASE_EFFECT.get(id,""))
			if id == "bond_guard_echo" and formation_id == "ring":
				effect += "・圓陣回復 1.5 HP／秒"
			bond_reveal_text = "%s｜%s\n%s" % [definition.name, "＋".join(names), effect]
			bond_reveal_timer = 4.0
			bond_flash_timer = BOND_FLASH_SECONDS
			bond_flash_bond_id = id
			bond_flash_text = "%s・%s" % [str(definition.name), effect]
			_ensure_bond_flash_line().visible = true
			GameManager.show_toast(bond_reveal_text,"bond")
	if OS.is_debug_build():
		print("BONDS_ACTIVE=%s" % str(active_bonds.keys()))
	GameManager.queue_stats_emit()


func _sync_dynamic_bond_limits() -> void:
	for member in members:
		if member == null or not is_instance_valid(member):
			continue
		var weapons_value: Variant = member.get("weapons")
		if typeof(weapons_value) != TYPE_DICTIONARY:
			continue
		for weapon in (weapons_value as Dictionary).values():
			if weapon != null and is_instance_valid(weapon) and weapon.has_method("sync_dynamic_limits"):
				weapon.sync_dynamic_limits(true)


func has_active_bond(bond_id: String) -> bool:
	return active_bonds.has(bond_id)


func get_active_bond_names() -> PackedStringArray:
	var names := PackedStringArray()
	for definition in BOND_DEFINITIONS:
		var bond_id := str(definition.get("id", ""))
		if active_bonds.has(bond_id):
			names.append(str(definition.get("name", bond_id)))
	return names


func get_active_bond_count() -> int:
	return active_bonds.size()


func get_member_count() -> int:
	var count := 0
	for member in members:
		if member != null and is_instance_valid(member):
			count += 1
	return count


func get_member_by_id(hero_id: String) -> Node:
	for member in members:
		if member != null and is_instance_valid(member) and str(member.get("hero_id")) == hero_id:
			return member
	return null


func get_members() -> Array[Node]:
	return members


func _reindex_formation() -> void:
	var live_members: Array[Node] = []
	for member in members:
		if member != null and is_instance_valid(member):
			live_members.append(member)
	members = live_members
	for index in range(members.size()):
		var member := members[index]
		if member == null or not is_instance_valid(member):
			continue
		member.set("formation_index", index)
		for child in member.get_children():
			if child.name == "FollowerController" and child.has_method("setup"):
				child.setup(member, self, index)


func get_formation_world_position(slot_index: int) -> Vector2:
	if leader == null or not is_instance_valid(leader):
		return Vector2.ZERO
	if slot_index <= 0:
		return leader.global_position

	var local_offset := get_formation_local_offset(slot_index)
	# Formation follows travel, independently of a locked melee aim.
	var forward: Vector2 = leader.get_locomotion_facing_direction() if leader.has_method("get_locomotion_facing_direction") else leader.get_facing_direction() if leader.has_method("get_facing_direction") else Vector2.RIGHT
	var right: Vector2 = forward.rotated(PI * 0.5)
	return leader.global_position + right * local_offset.x - forward * local_offset.y


func get_formation_local_offset(slot_index: int) -> Vector2:
	if slot_index <= 0:
		return Vector2.ZERO
	# Local offsets are (lateral, back); a negative back value is ahead of the captain.
	match formation_id:
		"wedge":
			if slot_index < WEDGE_OFFSETS.size():
				return WEDGE_OFFSETS[slot_index]
		"ring":
			var inner_count := 6
			var on_inner := slot_index <= inner_count
			var ring_count := inner_count if on_inner else 8
			var ring_index := slot_index - 1 if on_inner else slot_index - inner_count - 1
			var angle := TAU * float(ring_index) / float(ring_count) + (0.0 if on_inner else PI / 8.0)
			var radius := RING_INNER_RADIUS if on_inner else RING_OUTER_RADIUS
			return Vector2(cos(angle), sin(angle)) * radius
		"scatter":
			var spread_angle := TAU * float(slot_index - 1) / 8.0 + PI / 8.0
			var spread_radius := SCATTER_RADIUS * (0.78 if slot_index % 2 == 0 else 1.0)
			return Vector2(cos(spread_angle), sin(spread_angle)) * spread_radius
	if slot_index < FORMATION_OFFSETS.size():
		return FORMATION_OFFSETS[slot_index]

	var row: int = int((slot_index - 1) / 2) + 1
	var side: float = -1.0 if slot_index % 2 == 1 else 1.0
	var lateral: float = side * (slot_spacing_x + float(row - 1) * row_spacing_x_growth)
	var back: float = row_spacing_y * float(row)
	return Vector2(lateral, back)


func _can_offer_recruit_for_slot(slot_count: int) -> bool:
	var required_level := int(RECRUIT_LEVEL_GATES.get(slot_count, 8))
	if GameManager.active_starting_node=="bond_reserve": required_level=maxi(1,required_level-1)
	return int(GameManager.get("level")) >= required_level

func _starting_recruit_allowed(id: String) -> bool:
	if GameManager.active_starting_node!="bond_reserve": return true
	var family: String=GameManager.STARTING_BUILD.family(id)
	for member in get_members():
		if GameManager.STARTING_BUILD.family(member.hero_id)==family: return false
	return true


func _recruit_option_weight(slot_count: int) -> float:
	var level_value: int = int(GameManager.get("level"))
	var max_members: int = int(squad_data.get("max_members")) if squad_data != null else 9
	var curve_target: int = int(clamp(3 + int(floor(float(max(0, level_value - 1)) / 1.15)), 3, max_members))
	if get_member_count() < curve_target:
		return 4.2 if slot_count <= 6 else 3.4
	return 2.5 if slot_count <= 6 else 1.9


func get_weapon_trigger_counts() -> Dictionary:
	var counts: Dictionary = {}
	for member in get_members():
		if member == null or not member.has_method("get_weapon_trigger_counts"):
			continue
		var hero_counts: Dictionary = member.get_weapon_trigger_counts()
		for weapon_id in hero_counts.keys():
			counts[str(member.get("hero_id")) + ":" + str(weapon_id)] = int(hero_counts[weapon_id])
	return counts


func _get_count_upgrade_description(weapon_data: Resource) -> String:
	if weapon_data.has_method("get_count_upgrade_description"):
		var custom: String = weapon_data.call("get_count_upgrade_description")
		if not custom.is_empty():
			return custom
	match str(weapon_data.get("behavior_id")):
		"linear":
			return "+%d 發投射物，+%d 穿透" % [int(weapon_data.get("projectile_count_upgrade")), int(weapon_data.get("pierce_upgrade"))]
		"orbit":
			return "+%d 環繞飛刀，+%d 穿透" % [int(weapon_data.get("projectile_count_upgrade")), int(weapon_data.get("pierce_upgrade"))]
		"explosion":
			return "+%s 爆炸半徑" % _format_number(float(weapon_data.get("area_radius_upgrade")))
		"chain_lightning":
			return "+%d 連鎖，+%s 跳躍距離" % [int(weapon_data.get("chain_count_upgrade")), _format_number(float(weapon_data.get("range_upgrade")))]
		"boomerang":
			return "+%d 迴旋鏢，+%d 穿透，+%s 射程" % [int(weapon_data.get("projectile_count_upgrade")), int(weapon_data.get("pierce_upgrade")), _format_number(float(weapon_data.get("range_upgrade")))]
		"homing_missile":
			return "+%d 追蹤飛彈，+%d 穿透" % [int(weapon_data.get("projectile_count_upgrade")), int(weapon_data.get("pierce_upgrade"))]
		"grenade_lob":
			return "+%d 榴彈，爆炸半徑 +%s" % [int(weapon_data.get("projectile_count_upgrade")), _format_number(float(weapon_data.get("area_radius_upgrade")))]
		"void_net":
			return "力場半徑 +%s，施放距離 +%s" % [_format_number(float(weapon_data.get("area_radius_upgrade"))), _format_number(float(weapon_data.get("range_upgrade")))]
		"rail_lance":
			return "+%d 貫通，射程 +%s" % [int(weapon_data.get("pierce_upgrade")), _format_number(float(weapon_data.get("range_upgrade")))]
		"echo_hymn":
			return "+%d 和聲層，脈衝半徑 +%s" % [int(weapon_data.get("projectile_count_upgrade")), _format_number(float(weapon_data.get("area_radius_upgrade")))]
		"rift_construct":
			return "裂傀壽命 +0.4 秒"
		_:
			return "強化武器參數"


func _format_number(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return "%.1f" % value
