extends Node2D

# A world-space objective: a formation button alone cannot close a seal.
# The captain must reach the anchor and two living followers must settle into
# their real formation slots. All combat, collision and animation keep running.
const ORDER := ["wedge", "ring", "scatter"]
const NAMES := ["楔形", "圓陣", "散兵"]
const COLORS := [Color("ffae78"), Color("91dafa"), Color("b2ec9b")]
const HOLD_SECONDS := 6.0
const OPEN_TIMES := [12.0, 46.0, 84.0]
const CAPTAIN_RADIUS := 54.0
const FOLLOWER_TOLERANCE := 66.0
const FONT := preload("res://assets/fonts/NotoSansCJKtc-Regular-UI-Subset.otf")
const BADGES := {"wedge": preload("res://assets/art/r86/badge_wedge.webp"), "ring": preload("res://assets/art/r86/badge_ring.webp"), "scatter": preload("res://assets/art/r86/badge_scatter.webp")}
const SEAL_EMBLEM := preload("res://assets/ui/r8_vector/seal_emblem.svg")
const SEAL_STAGE_MARK := preload("res://assets/ui/r10_vector/seal_stage_mark.svg")
const GUIDE_ARROW := preload("res://assets/ui/r10_vector/guide_arrow.svg")
var anchor := Vector2.ZERO
var step := 0
var hold := 0.0
# R52: members standing in their formation spot while the captain is on the
# seal's centre. With the captain away nobody counts (R51 counted members in
# formation anywhere on the map, so the bar read 到位 7 人 far from the seal).
var settled := 0
# R52: people on the seal: the captain on its centre plus the members above.
# SEAL_NEED of them (the captain and two members) fill the seal.
var on_seal := 0
var captain_on := false
const SEAL_NEED := 3
# R52: during the first-seal lesson no enemy (the seal guards included) comes
# this close to the captain or the seal and the captain takes no damage. The
# wave itself keeps its R51 timing, so every later wave runs as before.
const LESSON_CLEAR_RADIUS := 170.0
# Set when the lesson starts with its own early warning (the real first wave).
var lesson_safe := false
var completed := false
var reward_saved := false
var retry_timer := 0.0
var lesson_until := -1.0
# R51: when the first-seal lesson started (game time) and how much of the
# warning was left at that moment, for the lesson probe and its test.
var lesson_started_at := -1.0
var lesson_warning_left := -1.0
# R51: the lesson stays up this long, through the strike and its verdict.
const LESSON_SECONDS := 6.0
# R94.1（體驗試玩手 014、022、064；橫 020）：這堂課就是第一次「陣形不對」的帶領：上方白話寫
# 「這道要換成圓陣：點右下「陣形」」、陣形鈕上有脈動框，站進封隙不扣血（帶領期）。陣形不對時課程
# 不在 6 秒結束，一直留到換成可用的陣形（最多 FORMATION_GUIDE_MAX 秒），換好後再留
# FORMATION_GUIDE_AFTER 秒讓玩家看到「陣形對了」。無敵與清場仍只在原本的 6 秒（LESSON_SECONDS）。
const FORMATION_GUIDE_MAX := 30.0
const FORMATION_GUIDE_AFTER := 2.5
var lesson_fixed_at := -1.0
var lesson_was_wrong := false
var guide_reminders := 0
var _guide_remind_timer := 0.0
# R51: the first-ever seal wave starts its warning this much before the seal
# opens, so the lesson appears with WARNING + LESSON_LEAD left to read it.
# Only the zone, countdown and lesson come early: the guards still spawn and
# the strike still lands when they always did (open time, open time + WARNING).
# R52: while the lesson is up the captain is safe (lesson_shield_active).
const LESSON_LEAD := 2.0
# R51: resolved seal waves already sent to the battle report (戰報).
var reported_waves := 0
var history: Array[Dictionary] = []
var pressure: Node2D
var wrong_timer := 0.0
var wrong_penalties := 0
# R13: real time the squad faced an attack wave, and how much of it in an
# accepted formation; the result screen reports this as the formation read.
var pressure_seconds := 0.0
var matched_seconds := 0.0
# R20: squad synergy. While a warned or active wave is answered by the held
# formation, members (not the captain) deal FORMATION_SYNERGY_MEMBER damage.
const FORMATION_SYNERGY_MEMBER := 1.8
var synergy_active := false
# R21: damage the synergy added, measured when member hits are recorded.
var synergy_damage := 0.0
# R21: seconds since the synergy last switched on (drives its pulse).
const SYNERGY_PULSE_SECONDS := 0.8
var synergy_pulse_time := 99.0
var synergy_active_last := false
var counter_timer := 0.0
var feedback_timer := 0.0
# Seal-success presentation at the closed anchor; never feeds combat.
var seal_flash_time := 99.0
var seal_flash_at := Vector2.ZERO
var seal_flash_text := ""
# R35: the member who held the seal longest is named over their head when it closes.
var last_settled_members: Array = []
var member_callout := ""
var member_callout_hero: Node2D = null
var member_callout_time := 99.0
const MEMBER_CALLOUT_SECONDS := 2.2
const SEAL_FLASH_SECONDS := 2.6
var label_layer: CanvasLayer
var marker_label: Label
var verdict_bounds := Rect2()
var text_layer: Node2D
# R32: absolute, above the squad floor halos (95) and pace tags (97), below
# the hazard status marks (120), so no halo covers a verdict plate.
const TEXT_LAYER_Z := 105
var equipment_details: Control
# R41: where the edge pointer was drawn (HUD layout units), or (-1, -1).
var pointer_layout := Vector2(-1, -1)
# R43: a thin line from the 第N道 marker to its seal when the marker had to sit
# away from it, in viewport pixels; empty when the marker is beside the seal.
var marker_link := PackedVector2Array()
var _hud_buttons: Array[Control] = []
# R51: the seal frame, slot rings, foot rings and guide lines are ground decals
# under the units (CombatClarity.GROUND_Z); the edge pointer, which must stay
# readable over enemies at the screen edge, is laid out in _draw and painted on
# the text layer. pointer_marks holds that layout for the text layer's draw.
const CLARITY := preload("res://scripts/vfx/combat_clarity.gd")
# R53 (B2): one walk-to hint at a time. While a bud or a gear core is up, the
# seal's edge pointer, the line from the 第N道 marker and the arrow beside the
# captain wait (layouts unchanged; only those three marks are not drawn).
const LINES := preload("res://scripts/vfx/combat_lines.gd")
var guides_wait := false
var pointer_marks := {}
# R94：第一次封隙的帶領步驟（新存檔的第一道封隙）。地面箭頭、發光圈、白話說明；
# 只要隊長站上去 GUIDE_HOLD 秒就完成（不看陣形、不需隊友、不扣血）。完成後記在 first_run_flags.gd。
const FIRST_RUN_FLAGS := preload("res://scripts/services/first_run_flags.gd")
const STAGE_FINALE := preload("res://scripts/services/stage_finale.gd")
const GUIDE_RADIUS := 84.0
const GUIDE_HOLD := 2.0
const GUIDE_SHIELD_MAX := 40.0
const GUIDE_LINE := "走到發光的圈裡，隊友會跟上"
var guide_started_at := -1.0
var guide_hold := 0.0
var guide_completed_at := -1.0
var guide_time := 0.0
# R94：封隙完成的震動由 A2 線的 haptics.gd 提供；檔案不在時不呼叫。
const HAPTICS_PATH := "res://scripts/services/haptics.gd"
# R94：封隙標記的距離（世界單位換成公尺）。
const UNITS_PER_METER := 40.0

func guide_mode() -> bool:
	return step == 0 and not completed and GameManager.run_mode == "campaign" and not FIRST_RUN_FLAGS.is_done(FIRST_RUN_FLAGS.SEAL_GUIDE)

func guide_open_time() -> float:
	return float(OPEN_TIMES[0]) - LESSON_LEAD

func guide_active() -> bool:
	return guide_mode() and GameManager.elapsed_time >= guide_open_time()

# 帶領期間敵人不會站進發光圈裡（最多 GUIDE_SHIELD_MAX 秒），站上去的那 2 秒不會被圍住；
# 隊長照常會受傷（不像 R52 教學那樣無敵），其他戰鬥規則不變。
func guide_shield_active() -> bool:
	return guide_active() and GameManager.elapsed_time < maxf(guide_started_at, guide_open_time()) + GUIDE_SHIELD_MAX

const GUIDE_CLEAR_RADIUS := GUIDE_RADIUS + 40.0
func _keep_guide_clear() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node2D) or not is_instance_valid(enemy) or enemy.get("is_active") == false or enemy.get("is_boss") == true:
			continue
		var body := enemy as Node2D
		var offset: Vector2 = body.global_position - anchor
		if offset.length() < GUIDE_CLEAR_RADIUS:
			var away: Vector2 = offset.normalized() if offset.length() > 0.5 else Vector2.RIGHT.rotated(float(body.get_instance_id() % 628) / 100.0)
			body.global_position = anchor + away * GUIDE_CLEAR_RADIUS

func guide_on_seal() -> bool:
	return is_instance_valid(GameManager.player) and GameManager.player.global_position.distance_to(anchor) <= GUIDE_RADIUS

func guide_second_line() -> String:
	if guide_on_seal():
		return "站好了・再 %d 秒完成" % maxi(1, ceili(GUIDE_HOLD - guide_hold))
	return "跟著地上的箭頭走・站上去 %d 秒就完成" % int(GUIDE_HOLD)

func guide_probe() -> Dictionary:
	return {"mode": guide_mode(), "active": guide_active(), "shield": guide_shield_active(), "hold": guide_hold, "started_at": guide_started_at, "completed_at": guide_completed_at, "on_seal": guide_on_seal(), "radius": GUIDE_RADIUS}

# R94：第一道封隙的位置。直拿時放在隊長上方（原本 +140 在右邊，正好落在右側按鈕列旁，
# 一走動就跑到下方按鈕區）；橫拿照舊放在右邊。
static func first_seal_offset(layout: Vector2) -> Vector2:
	return Vector2(-30, -150) if layout.y > layout.x else Vector2(140, 0)

func distance_meters() -> int:
	if not is_instance_valid(GameManager.player):
		return 0
	return maxi(1, roundi(GameManager.player.global_position.distance_to(anchor) / UNITS_PER_METER))

static func pulse_seal_haptic() -> bool:
	Haptics.pulse("seal")
	return true

func required_formation() -> String:
	if is_instance_valid(pressure):
		if GameManager.active_starting_node=="spec_escort" and pressure.kind=="front": return "ring"
		if GameManager.active_starting_node=="spec_collect" and pressure.kind=="pincer": return "scatter"
	return str(pressure.COUNTERS[pressure.kind]) if is_instance_valid(pressure) else ORDER[mini(step,2)]

func accepted_formations() -> Array[String]:
	var accepted: Array[String] = []
	if not is_instance_valid(pressure):
		return accepted
	# R15: the primary (fast-seal) answer is always listed first.
	var primary := str(GameManager.STARTING_BUILD.PRIMARY.get(pressure.kind, ""))
	if GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,primary):
		accepted.append(primary)
	for id in ORDER:
		if id != primary and GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,id):
			accepted.append(id)
	return accepted

# R94.1：白話寫哪個陣形最快（體驗試玩：「快封圓陣／慢封散兵」看不懂）：「圓陣最快／散兵也行」。
func fastest_text() -> String:
	var names := PackedStringArray()
	for id in accepted_formations():
		names.append(NAMES[ORDER.find(id)])
	if names.is_empty():
		return "要換%s" % NAMES[maxi(0, ORDER.find(required_formation()))]
	return "%s最快／%s也行" % [names[0], names[1]] if names.size() > 1 else "要換%s" % names[0]

# R94.1：反噬的白話（上方任務列與提示同一句，提示不會重複跳出）：「陣形不對，扣血了・圓陣最快／散兵也行・點陣形鈕」。
func backlash_text() -> String:
	return "陣形不對，扣血了・%s・%s" % [fastest_text(), switch_hint()]

func accepted_text() -> String:
	var names := PackedStringArray()
	for id in accepted_formations():
		names.append(NAMES[ORDER.find(id)])
	return "可用：%s" % "／".join(names) if names.size() > 1 else "需%s" % (names[0] if names.size() == 1 else NAMES[ORDER.find(required_formation())])

func seal_stage_tint(stage_index: int) -> Color:
	match clampi(stage_index, 0, 2):
		0: return Color.from_hsv(185.0 / 360.0, 0.68, 0.88)
		1: return Color.from_hsv(45.0 / 360.0, 0.72, 0.92)
		_: return Color.from_hsv(280.0 / 360.0, 0.58, 0.90)

func seal_stage_edge(stage_index: int) -> Color:
	match clampi(stage_index, 0, 2):
		0: return Color.from_hsv(185.0 / 360.0, 0.55, 1.0)
		1: return Color.from_hsv(45.0 / 360.0, 0.65, 1.0)
		_: return Color.from_hsv(280.0 / 360.0, 0.52, 1.0)

const SEAL_STAGE_HUES := [185.0, 45.0, 280.0]
const SEAL_FLASH_MAX_ALPHA := 0.80
var formation_link_timer := 0.0
var _last_formation_id := ""
var _last_formation_switch_count := 0
static func seal_stage_hue(stage_index: int) -> float:
	return SEAL_STAGE_HUES[clampi(stage_index, 0, 2)]
static func seal_stage_mark_count(stage_index: int) -> int:
	return clampi(stage_index, 0, 2) + 1
func formation_link_alpha() -> float:
	return 1.0 if formation_link_timer > 0.0 else 0.22 # timer is set to exactly 1.0s on switch
func seal_ground_fill_alpha() -> float:
	return 0.20

func counts_on_seal(member: Node) -> bool:
	if member == GameManager.player:
		return captain_on
	return last_settled_members.has(member)

func member_zone_state(member_position: Vector2) -> String:
	var local := member_position - anchor
	return "inside" if absf(local.x) + absf(local.y) <= CAPTAIN_RADIUS else "outside"

# Beyond this range the off-screen pointer leads instead of a fan of lines.
const GUIDE_LINE_RANGE := 360.0
const GUIDE_ARROW_LENGTH := 24.0
static func guide_arrow_length() -> float:
	return GUIDE_ARROW_LENGTH

func guide_line_points(member_position: Vector2) -> PackedVector2Array:
	var direction := member_position.direction_to(anchor)
	var start := member_position + Vector2(0, 14)
	var tip := start + direction * GUIDE_ARROW_LENGTH
	return PackedVector2Array([start, tip])

func clear_wrong_if_correct() -> bool:
	if wrong_timer <= 0.0:
		return false
	if not is_instance_valid(pressure) or not is_instance_valid(GameManager.squad_manager):
		return false
	if GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node, pressure.kind, GameManager.squad_manager.get_formation_id()):
		wrong_timer = 0.0
		return true
	return false

func clear_wrong_notice() -> void:
	if is_instance_valid(GameManager.arena):
		var hud: Node = GameManager.arena.get_node_or_null("HUD")
		if hud != null and hud.has_method("clear_wrong_formation_notice"):
			hud.clear_wrong_formation_notice()
		elif hud != null:
			var inner: Node = hud.get_node_or_null("HUD")
			if inner != null and inner.has_method("clear_wrong_formation_notice"):
				inner.clear_wrong_formation_notice()

func switch_hint() -> String:
	return "點陣形鈕" if MobileTuning.has_confirmed_touch() else "按 Q 切換"

# R11: a correct formation that still took hits is amber, not the red of the
# wrong-formation verdict, so "散兵對陣・9/9 人中招" never reads as a mistake.
const VERDICT_AMBER := Color("ffbb33")
const SEAL_BADGE_CLEAR := 56.0
static func verdict_color(result: Dictionary) -> Color:
	if not bool(result.get("correct",false)):
		return Color("ffa0a8")
	if int(result.get("hit",0)) == 0 or int(result.get("protected",0)) > 0:
		return Color("bdf5a8")
	# R12: a saturated amber that still reads at thumbnail size (was ffd98a).
	return VERDICT_AMBER

func consequence_text(result: Dictionary) -> String:
	# R52: one word for the seal (封隙), no 封合.
	if bool(result.get("correct",false)):
		if int(result.get("hit",0)) > 0 and int(result.get("protected",0)) == 0:
			return "陣形正確・封隙照算・走位躲開落點"
		return "陣形正確・站進封隙累積進度"
	# The wave was lost to the wrong formation, but the squad may already have
	# switched; never tell the player to switch to what they already hold.
	var current: String = GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
	if current != "" and accepted_formations().has(current):
		return "已換%s・站進封隙重新累積" % NAMES[ORDER.find(current)]
	return "%s才能封隙・%s" % [accepted_text(),switch_hint()]

func is_open() -> bool:
	if guide_mode():
		return GameManager.elapsed_time >= guide_open_time()
	return not completed and GameManager.elapsed_time >= OPEN_TIMES[mini(step,2)]

# R52: 封隙上 counts what the ground shows: the captain on the seal's centre
# and the members lit in their spots around it (see on_seal).
func marker_text() -> String:
	if guide_active():
		return "第 1 道・隊長站上去就好"
	return "第 %d 道・%s" % [mini(step+1,3), "完成" if completed else "陣形不對" if wrong_timer > 0 else "封隙上 %d 人・需 %d" % [on_seal, SEAL_NEED]]

# R52: real seconds still to stand for the held formation (the seal only fills
# between attacks, so this is standing time, not wall time).
func _seal_meta_speed_mult() -> float:
	var m := 1.0
	if MetaProgress != null and MetaProgress.has_method("get_seal_speed_multiplier"):
		m *= maxf(1.0, float(MetaProgress.get_seal_speed_multiplier()))
	if GameManager != null and str(GameManager.get("story_choice_buff")) == "hp":
		m *= 1.20
	if GameManager != null and GameManager.has_method("get_dungeon_seal_speed_multiplier"):
		m *= maxf(1.0, float(GameManager.get_dungeon_seal_speed_multiplier()))
	return clampf(m, 1.0, 1.85)


func get_formation_switch_cooldown_duration(base_duration: float = -1.0) -> float:
	if base_duration < 0.0 and is_instance_valid(GameManager) and is_instance_valid(GameManager.squad_manager) and GameManager.squad_manager.has_method("get_formation_switch_cooldown_duration"):
		# SquadManager already applies MetaProgress formation cooldown reduction.
		return float(GameManager.squad_manager.get_formation_switch_cooldown_duration())
	var base := base_duration if base_duration >= 0.0 else 4.0
	var red := float(MetaProgress.get_talent_formation_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_formation_cd_reduction") else 0.0
	return maxf(0.35, base * (1.0 - clampf(red, 0.0, 0.35)))

func seal_seconds_left() -> int:
	var held: String = GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
	var kind: String = pressure.kind if is_instance_valid(pressure) else "front"
	var rate: float = GameManager.STARTING_BUILD.seal_rate(GameManager.active_starting_node, kind, held) * _seal_meta_speed_mult()
	return ceili(maxf(0.0, HOLD_SECONDS - hold) / rate) if rate > 0.0 else 0

func seal_counting() -> bool:
	return captain_on and settled >= SEAL_NEED - 1

# R52: where to stand, how many, how long, for the bar's second line between
# attacks. The seconds count only between attacks; the bar says so.
func seal_task_text() -> String:
	# R94：白話：攻擊空檔、發光的圈（原本「攻勢間隙・隊長走進封隙中心」）。
	var gap := "攻擊空檔・" if is_instance_valid(pressure) and pressure.started and pressure.phase == "recovery" else ""
	if not captain_on:
		return "%s隊長走進發光的圈，站滿 %d 秒" % [gap, seal_seconds_left()]
	if settled < SEAL_NEED - 1:
		return "%s隊員還差 %d 人站好・站滿 %d 秒" % [gap, SEAL_NEED - 1 - settled, seal_seconds_left()]
	return "%s封隙中・再站 %d 秒" % [gap, seal_seconds_left()]

func next_action() -> String:
	if guide_active():
		return guide_second_line()
	if not is_open():
		return "封隙 %d 秒後開啟" % ceili(OPEN_TIMES[mini(step,2)]-GameManager.elapsed_time)
	if wrong_timer > 0:
		var current: String=GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
		if is_instance_valid(pressure) and GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,current):
			return "陣形不對，扣血了・已換%s，再走進圈裡" % NAMES[maxi(0,ORDER.find(current))]
		return backlash_text()
	if is_instance_valid(pressure) and pressure.started and pressure.phase in ["warning","active"]:
		var needed:=required_formation()
		var selected: String=GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else "wedge"
		if GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,selected):
			var label: String = accepted_text() if accepted_formations().size() > 1 else "需%s" % NAMES[ORDER.find(needed)]
			# R16: always say which answer the squad holds: fast or slow seal.
			# R94.2：白話（原本「慢封 N 秒・反擊 N 秒」「快封 N 秒」）。
			var pace := ("要站 %d 秒・較慢" % GameManager.STARTING_BUILD.seal_seconds(GameManager.active_starting_node, pressure.kind, selected)) if GameManager.STARTING_BUILD.is_secondary(pressure.kind, selected) else ("要站 %d 秒" % GameManager.STARTING_BUILD.seal_seconds(GameManager.active_starting_node, pressure.kind, selected))
			# R18: with two answers the comparison sits on the top bar's first line
			# (see compare_line); this line keeps only the wave status.
			if accepted_formations().size() > 1:
				return "%s・陣形正確・隊員增傷 +80%%" % pressure.status_text()
			return "%s・%s・陣形正確・%s・隊員 +80%%" % [pressure.status_text(),label,pace]
		# R21: right after a seal the banner celebrates the old wave; name this one
		# as the next, so "可用" for a new formation does not read as a contradiction.
		return "%s%s・%s・%s" % ["下一道 " if seal_flash_time < SEAL_FLASH_SECONDS else "", pressure.status_text(),accepted_text(),switch_hint()]
	if hold > 0:
		# R16: the fast/slow tag stays visible while the seal fills.
		var held: String = GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
		# R94.2：白話（原本「・慢封」「・快封」）。
		var tag := ("・較慢的陣形" if is_instance_valid(pressure) and GameManager.STARTING_BUILD.is_secondary(pressure.kind, held) else "・最快的陣形")
		# R52: seconds still to stand instead of a percentage; off the seal the
		# banked seconds wait a moment for the squad to step back on.
		if seal_counting():
			return "封隙中・再站 %d 秒%s" % [seal_seconds_left(), tag]
		return "回到封隙・再站 %d 秒%s" % [seal_seconds_left(), tag]
	if counter_timer>0:
		# R94.3 整合：「對陣」不再用（結算改成「陣形對」），直接寫「反擊增傷」。
		var label: String="不回血・反擊增傷" if GameManager.active_starting_node=="spec_prepare" else "反擊增傷"
		return "%s +20%%・剩 %d 秒" % [label,ceili(counter_timer)]
	if is_instance_valid(pressure) and pressure.started and is_instance_valid(GameManager.squad_manager) and not GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,GameManager.squad_manager.get_formation_id()):
		return "%s・%s・%s" % [pressure.status_text(),accepted_text(),switch_hint()]
	return seal_task_text()

# R51: does the marker's line (layout units) cross a text area (pixels)? The
# last 40 px at the seal end are left out: that end sits on the seal or the
# pointer badge the line leads to.
static func link_crosses_text(link: PackedVector2Array, unit: float, text_areas: Array[Rect2]) -> bool:
	if link.size() != 2:
		return false
	var a: Vector2 = link[0] * unit
	var b: Vector2 = link[1] * unit
	b = b.move_toward(a, 40.0)
	for area in text_areas:
		if segment_hits_rect(a, b, area.grow(3.0)):
			return true
	return false

static func segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in range(4):
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false

static func marker_hits_text(pixel_rect: Rect2, text_areas: Array[Rect2]) -> bool:
	for area in text_areas:
		if pixel_rect.intersects(area.grow(4.0)):
			return true
	return false

# R18: "楔形快6秒回8血／圓陣慢9秒回16血" (R52: was 整補) for the top bar's first line, right
# after the held formation's name, while a wave the squad answers is running.
# Empty otherwise. (A second-line version did not fit the phone layout even at
# the 10 px floor, and ▶ is missing from the game font.)
# R51: the lesson starts with the first wave's warning (see advance) and stays
# LESSON_SECONDS whatever else the top bar shows; this is also the fallback
# start for a pressure begun elsewhere (QA fixtures), as in R49.
func first_seal_lesson() -> String:
	if completed or guide_mode() or not is_instance_valid(pressure) or not pressure.started:
		return ""
	if not is_open() and lesson_until < 0.0:
		return ""
	if not MetaProgress.seal_lesson_seen:
		_start_lesson(maxf(0.0, pressure.warning_seconds - pressure.clock) if pressure.phase == "warning" else 0.0)
	if GameManager.elapsed_time >= lesson_end():
		return ""
	return lesson_line()

# R52: the lesson line as the bar shows it, with where to switch; no side effects.
# R94.1：白話帶領。陣形不對：「這道要換成圓陣：點右下「陣形」」（名稱是快封的那個）；
# 陣形對了：「陣形對了：走進發光的圈」。原本的「圓陣封得快回8血，散兵封得慢回16血」（lesson_text）
# 留給說明頁與測試，戰鬥上方不再出現。
func lesson_line() -> String:
	if lesson_formation_wrong():
		return "這道要換成%s：%s" % [fast_formation_name(), guide_switch_words()]
	return "陣形對了：走進發光的圈"

# 這一波可用的陣形裡快封的那個（accepted_formations 第一個）。
func fast_formation_name() -> String:
	var accepted := accepted_formations()
	var id: String = accepted[0] if not accepted.is_empty() else required_formation()
	return NAMES[maxi(0, ORDER.find(id))]

func lesson_formation_wrong() -> bool:
	if not is_instance_valid(pressure) or not is_instance_valid(GameManager.squad_manager):
		return false
	return not GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node, pressure.kind, GameManager.squad_manager.get_formation_id())

# 課程結束的時間：至少原本的 6 秒；陣形不對就一直留著（最多 FORMATION_GUIDE_MAX 秒），
# 帶領中換對了再留 FORMATION_GUIDE_AFTER 秒。
func lesson_end() -> float:
	if lesson_until <= 0.0:
		return lesson_until
	var end := lesson_until
	if lesson_started_at >= 0.0 and lesson_was_wrong:
		if lesson_fixed_at < 0.0:
			end = maxf(end, minf(GameManager.elapsed_time + 0.5, lesson_started_at + FORMATION_GUIDE_MAX))
		else:
			end = maxf(end, minf(lesson_fixed_at + FORMATION_GUIDE_AFTER, lesson_started_at + FORMATION_GUIDE_MAX))
	return end

func lesson_active() -> bool:
	return not completed and lesson_until > 0.0 and GameManager.elapsed_time < lesson_end()

# 課程中記下陣形是否不對、何時換對（每格在 advance 開頭呼叫）。
func _track_lesson_formation() -> void:
	if lesson_started_at < 0.0 or completed or lesson_fixed_at >= 0.0:
		return
	if lesson_formation_wrong():
		if GameManager.elapsed_time < lesson_started_at + FORMATION_GUIDE_MAX:
			lesson_was_wrong = true
	else:
		lesson_fixed_at = GameManager.elapsed_time

# R94.1：帶領的換陣說明：觸控「點右下「陣形」」、鍵盤「按 Q 或點右下「陣形」」（陣形鈕上的字就是陣形名，
# 鈕在哪裡照實際位置）。
func guide_switch_words() -> String:
	var side := "右下"
	var button: Control = null
	if is_instance_valid(marker_label) and marker_label.get_parent() != null:
		button = marker_label.get_parent().get_node_or_null("FormationButton") as Control
	if is_instance_valid(button) and button.is_visible_in_tree() and is_inside_tree():
		var view := MobileTuning.ui_layout_size(get_viewport_rect().size)
		side = button_side(button.get_global_rect().get_center(), view)
	if MobileTuning.has_confirmed_touch():
		return "點%s「陣形」" % side
	return "按 Q 或點%s「陣形」" % side

# R52: the lesson names the formation button where it really is: bottom right
# on a phone held sideways, elsewhere on other layouts; Q on a keyboard.
func lesson_switch_words() -> String:
	var side := "右下"
	var button: Control = null
	if is_instance_valid(marker_label) and marker_label.get_parent() != null:
		button = marker_label.get_parent().get_node_or_null("FormationButton") as Control
	if is_instance_valid(button) and button.is_visible_in_tree() and is_inside_tree():
		var view := MobileTuning.ui_layout_size(get_viewport_rect().size)
		side = button_side(button.get_global_rect().get_center(), view)
	if MobileTuning.has_confirmed_touch():
		return "點%s陣形鈕換陣" % side
	return "按 Q 或點%s陣形鈕換陣" % side

static func button_side(center: Vector2, view: Vector2) -> String:
	return ("左" if center.x < view.x * 0.5 else "右") + ("上" if center.y < view.y * 0.5 else "下")

# R52: the first-ever seal wave keeps the captain safe while the lesson is up:
# no damage (hero.gd asks this), no backlash, and no enemy (guards included)
# within LESSON_CLEAR_RADIUS of the captain or the seal. Only the 6 s of that
# wave on a new save; the wave's timing and every other wave are unchanged.
# R94.1：無敵與清場只在原本的 6 秒（lesson_until）；帶領延長的時間只免反噬（advance）。
func lesson_shield_active() -> bool:
	return lesson_safe and not completed and lesson_until > 0.0 and GameManager.elapsed_time < lesson_until and GameManager.run_mode == "campaign"

func _keep_lesson_clear(captain: Node2D) -> void:
	var centres: Array[Vector2] = [captain.global_position, anchor]
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node2D) or not is_instance_valid(enemy) or enemy.get("is_active") == false:
			continue
		var body := enemy as Node2D
		for i in range(centres.size()):
			var centre: Vector2 = centres[i]
			var radius := lesson_clear_radius(enemy, i == 1)
			var offset: Vector2 = body.global_position - centre
			if offset.length() < radius:
				var away: Vector2 = offset.normalized() if offset.length() > 0.5 else Vector2.RIGHT.rotated(float(body.get_instance_id() % 628) / 100.0)
				body.global_position = centre + away * radius

# R53: a shield guard's red slam ring (SLAM_RING, enemy.gd) stays LESSON_RING_GAP
# clear of the seal's rim and of the captain during the lesson, so 「站進封隙」
# never sits beside 「躲出紅框」 (R52 review 22: the seal touched the ring).
const SLAM_RING := 145.0
const LESSON_RING_GAP := 40.0
static func lesson_clear_radius(enemy: Object, from_seal: bool) -> float:
	if enemy == null or str(enemy.get("special_skill")) != "shield_slam":
		return LESSON_CLEAR_RADIUS
	return maxf(LESSON_CLEAR_RADIUS, SLAM_RING + LESSON_RING_GAP + ((CAPTAIN_RADIUS + 9.0) if from_seal else 0.0))

# R53: the lesson's own count for the top bar's second line: who stands on the
# seal and how long is still to stand (the same numbers as the 人數牌).
# While the wave is warned or active the line starts with its live status
# (「重盾正面推進・預警 1.6 秒」, R21/R51: the countdown stays on the bar).
func lesson_seal_line() -> String:
	var count := "封隙上 %d 人・%s" % [on_seal, seal_wait_words()]
	if is_instance_valid(pressure) and pressure.started and pressure.phase in ["warning", "active"]:
		return "%s｜%s" % [pressure.status_text(), count]
	return count

# R94.2（第三次體驗試玩手 022；橫 010：沒人站在封隙上、陣形又不對時顯示「還要站 0 秒」，意思反了）：
# 陣形不對：「先換陣形」（第一行已經寫要換成哪個陣形）；隊長還沒站上去、也還沒開始累積：「站上去開始計時」；其他照舊「還要站 N 秒」。
func seal_wait_words() -> String:
	if seal_seconds_left() <= 0:
		return "先換陣形"
	if not captain_on and hold <= 0.0:
		return "站上去開始計時"
	return "還要站 %d 秒" % seal_seconds_left()

# Started before the pressure begins: its warning notice reaches the top bar
# inside begin(), and the bar must already show the lesson on that frame.
func _start_lesson(warning_left: float) -> void:
	lesson_started_at = GameManager.elapsed_time
	lesson_until = GameManager.elapsed_time + LESSON_SECONDS
	lesson_warning_left = warning_left
	lesson_fixed_at = -1.0
	lesson_was_wrong = false
	MetaProgress.seal_lesson_seen = true
	MetaProgress.save_progress()

# The HUD may already have drawn its bar this frame; the lesson shows on the
# frame it starts.
func _refresh_hud_bar() -> void:
	var hud: Node = GameManager.arena.get_node_or_null("HUD") if is_instance_valid(GameManager.arena) else null
	if hud != null and hud.has_method("_update_tactical_hint"):
		hud._update_tactical_hint()

# R51: plain words with this build's real heals. "封得快／封得慢" is the fast
# and slow seal.
# R52: 「選錯扣血重來」 is gone (it read as if one of the two answers was wrong);
# the line ends with where to switch (lesson_switch_words) instead.
static func lesson_text(kind: String, build: String, switch_words: String = "") -> String:
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	var fast: String = catalog.PRIMARY[kind]
	var slow: String = catalog.SECONDARY[kind]
	var line := "%s封得快%s，%s封得慢%s" % [
		NAMES[ORDER.find(fast)], heal_words(catalog.applied_seal_heal(build, kind, fast)),
		NAMES[ORDER.find(slow)], heal_words(catalog.applied_seal_heal(build, kind, slow))]
	return line + ("，" + switch_words if switch_words != "" else "")

static func heal_words(heal: int) -> String:
	return "回%d血" % heal if heal > 0 else "不回血"

func compare_line() -> String:
	if completed or not is_instance_valid(pressure) or not pressure.started or not is_instance_valid(GameManager.squad_manager):
		return ""
	# Open seal and a warned or active wave (or a backlash just landed). R19:
	# shown for a wrong formation too, so the fix and its trade are on one line.
	if not is_open() or not (pressure.phase in ["warning", "active"] or wrong_timer > 0) or accepted_formations().size() < 2:
		return ""
	return compare_text(pressure.kind)

static func compare_text(kind: String) -> String:
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	var parts := PackedStringArray()
	for id in [str(catalog.PRIMARY.get(kind, "")), str(catalog.SECONDARY.get(kind, ""))]:
		var slow: bool = catalog.is_secondary(kind, id)
		var seconds: int = catalog.seal_seconds(GameManager.active_starting_node if is_instance_valid(GameManager) else "", kind, id)
		var build := GameManager.active_starting_node if is_instance_valid(GameManager) else ""
		var heal: int = catalog.applied_seal_heal(build, kind, id)
		var source: String = catalog.seal_time_source(build, kind, id)
		# R52: 回血 like the lesson (was 整補), 不回血 for the prepare build.
		# R94.2（橫 030：「圓陣快6秒回8血」是縮寫）：白話「圓陣最快6秒回8血／散兵也行9秒回16血」（任務列放得下一行）。
		parts.append("%s%s%d秒%s%s" % [NAMES[ORDER.find(id)], "也行" if slow else "最快", seconds, heal_words(heal), source])
	return "／".join(parts)

func _update_label() -> void:
	if not is_instance_valid(marker_label) or not is_instance_valid(GameManager.player):
		return
	var picker := marker_label.get_parent().get_node_or_null("FormationPicker")
	var choosing: bool = is_instance_valid(picker) and picker.visible
	# The world verdict and seal-success lines take the marker's place while shown.
	var readout: bool = seal_flash_time < SEAL_FLASH_SECONDS or (is_instance_valid(pressure) and pressure.result_age < 2.4 and not pressure.last_result.is_empty())
	# An open equipment detail panel owns that screen area; the marker yields.
	if not is_instance_valid(equipment_details):
		equipment_details = marker_label.get_parent().find_child("EquipmentDetails", true, false) as Control
	if is_instance_valid(equipment_details) and equipment_details.is_visible_in_tree():
		readout = true
	marker_label.visible = GameManager.game_running and GameManager.run_mode=="campaign" and not completed and not get_tree().paused and not choosing and not readout
	if BattleLayout.compact_battle(get_viewport_rect().size):
		marker_label.visible = false
	if not marker_label.visible:
		return
	# Reassert the CSS font after the HUD's general accessibility pass.
	marker_label.add_theme_font_size_override("font_size",14)
	marker_label.text = marker_text()
	marker_label.reset_size()
	var view := MobileTuning.ui_layout_size(get_viewport_rect().size)
	var canvas := get_viewport().get_canvas_transform()
	var point: Vector2 = canvas * anchor
	var captain: Vector2 = canvas * GameManager.player.global_position
	var scale_factor: float = get_viewport_rect().size.x/maxf(1,view.x)
	point /= scale_factor
	captain /= scale_factor
	var width := 214.0
	var y := clampf(point.y+65,150.0,view.y-158)
	var x := clampf(point.x-width/2,12.0,view.x-width-90)
	# R41: with the seal hidden, the marker starts beside the pointer that shows it.
	if pointer_layout.x >= 0.0 and pointer_needed():
		x = clampf(pointer_layout.x + 56.0, 12.0, view.x - width - 90)
		y = clampf(pointer_layout.y - 15.0, 150.0, view.y - 158)
	# Label is independent of world depth, outside notices and character bounds.
	var reserved := BattleLayout.regions(view,MobileTuning.use_mobile_ui(view))
	var rect := Rect2(x,y,width,30)
	for key in ["notice","combo","minimap"]:
		if rect.intersects(reserved[key]):
			y = maxf(y,reserved[key].end.y+5)
	# R94：提示框讓開任務列時會比排給它的位置高（R93.5），照它實際的位置再往下讓。
	var toast := _hud_node(marker_label.get_parent(), "ToastPanel")
	if toast != null and toast.is_visible_in_tree() and Rect2(x, y, width, 30).intersects(toast.get_global_rect()):
		y = toast.get_global_rect().end.y + 5.0
	var formation_button_rect := Rect2()
	var formation_button := marker_label.get_parent().get_node_or_null("FormationButton") as Control
	if is_instance_valid(formation_button) and formation_button.is_visible_in_tree():
		formation_button_rect = formation_button.get_global_rect().grow(8.0)
	# R93.2：「第 N 道」封隙標籤也要讓開衝刺鍵（稽核看到標籤畫在衝刺鍵上）。
	var dash_button_rect := Rect2()
	var dash_button := marker_label.get_parent().get_node_or_null("DashButton") as Control
	if is_instance_valid(dash_button) and dash_button.is_visible_in_tree():
		dash_button_rect = dash_button.get_global_rect().grow(8.0)
	# R12: the marker also keeps clear of rule text other nodes reserved this
	# frame (the seal's "需：X" badge, verdict lines), in the same pixel space.
	Enemy.clear_label_areas(marker_label)
	var text_areas := Enemy.active_label_areas()
	var hud_rects := _hud_rects()
	# R51: where the line from the marker will lead, so a spot whose line would
	# run through another plate (the bloom verdict, a socket tag) is passed over.
	var link_goal: Vector2 = pointer_layout if pointer_layout.x >= 0.0 and pointer_needed() else point
	var other_text := Enemy.active_label_areas_except(self)
	var candidates: Array[Vector2] = [Vector2(x,y)]
	for row in range(4):
		for column in range(4):
			candidates.append(Vector2(12+column*(view.x-width-112)/3,maxf(140,y-36+row*32)))
	candidates = near_first(Vector2(x,y), width, candidates)
	# R45: a second pass lets the plate sit over squad members when a crowd
	# leaves no fully clear spot, instead of falling back onto answer badges.
	var found := false
	for avoid_members in [true, false]:
		for candidate in candidates:
			var candidate_rect := Rect2(candidate,Vector2(width,30))
			var clear := Rect2(8,136,view.x-96,view.y-284).encloses(candidate_rect) if view.x>view.y else Rect2(8,268,view.x-24,view.y-440).encloses(candidate_rect)
			for region in reserved.values():
				if candidate_rect.intersects(region):clear=false
			if formation_button_rect.size.x > 0.0 and candidate_rect.intersects(formation_button_rect):clear=false
			if dash_button_rect.size.x > 0.0 and candidate_rect.intersects(dash_button_rect):clear=false
			if covers_hud(candidate_rect, hud_rects):clear=false
			if marker_hits_text(Rect2(candidate_rect.position*scale_factor,candidate_rect.size*scale_factor),text_areas):clear=false
			if avoid_members and not CLARITY.r50_layout and link_crosses_text(link_points(candidate_rect, link_goal), scale_factor, other_text):clear=false
			if avoid_members:
				for member in GameManager.squad_manager.get_members():
					var member_screen: Vector2=canvas*member.global_position/scale_factor
					if candidate_rect.intersects(Rect2(member_screen-Vector2(26,55),Vector2(52,76))):clear=false
			if clear:
				x=candidate.x
				y=candidate.y
				found = true
				break
		if found:
			break
	marker_label.position = Vector2(x,y)
	marker_label.size = Vector2(width,30)
	marker_link = PackedVector2Array()
	# The line leads to the seal, or to the edge pointer standing in for it.
	var link_target: Vector2 = pointer_layout if pointer_layout.x >= 0.0 and pointer_needed() else point
	var link := link_points(Rect2(x,y,width,30), link_target)
	if link.size() == 2:
		marker_link = PackedVector2Array([link[0]*scale_factor, link[1]*scale_factor])
	# R51: a line that would still cut through other words (enemy name plates
	# included; the marker itself never moves for those) is left out; the
	# marker and the pointer then sit side by side without it.
	if not CLARITY.r50_layout and link.size() == 2:
		var crossed := other_text.duplicate()
		crossed.append_array(CLARITY.name_plate_rects(self))
		var plbl := str(pointer_marks.get("label", ""))
		if plbl != "" or pointer_marks.has("text_box"):
			var pxf := get_viewport().get_canvas_transform() * get_global_transform()
			# R94.1：箭頭旁的字照實際畫的範圍算（text_box）。
			crossed.append(pxf * (pointer_marks.get("text_box", Rect2()) as Rect2))
		if link_crosses_text(link, scale_factor, crossed):
			marker_link = PackedVector2Array()
	marker_label.text = marker_text()
	Enemy.reserve_label_area(marker_label.get_global_rect(), marker_label)
	# R45: a boss or elite plate under the marker steps aside this frame.
	var marker_area: Rect2 = marker_label.get_canvas_transform() * marker_label.get_global_rect()
	# R53: floating words keep off the marker too.
	CLARITY.keep_clear_begin(marker_label)
	CLARITY.keep_clear(marker_label, marker_area, "seal_marker")
	var marks: Array = [marker_area]
	# and off the marker's line to its seal (small squares along it)
	if marker_link.size() == 2 and not CLARITY.r50_layout:
		var a: Vector2 = marker_link[0]
		var b: Vector2 = marker_link[1].move_toward(marker_link[0], 40.0)
		var steps := maxi(1, ceili(a.distance_to(b) / 18.0))
		for k in range(steps + 1):
			var dot := Rect2(a.lerp(b, float(k) / float(steps)) - Vector2(5, 5), Vector2(10, 10))
			CLARITY.keep_clear(marker_label, dot, "seal_marker_link")
			marks.append(dot)
	refit_numbers(marks)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Enemy and enemy.special_label_wanted:
			enemy.reseat_label_off(marker_area)
	_prune_crossing_marker_link()


func _prune_crossing_marker_link() -> void:
	if CLARITY.r50_layout or marker_link.size() != 2 or not is_inside_tree():
		return
	var a: Vector2 = marker_link[0]
	var b: Vector2 = marker_link[1].move_toward(a, 40.0)
	var rects: Array[Rect2] = []
	rects.append_array(CLARITY.name_plate_rects(self))
	var vp := get_viewport()
	if vp != null:
		var canvas := vp.get_canvas_transform()
		for lance in get_tree().get_nodes_in_group("veil_lances"):
			if lance is Node2D and (lance as Node2D).is_visible_in_tree():
				var srect = lance.get("stamp_rect")
				if srect is Rect2 and (srect as Rect2).has_area():
					rects.append(canvas * (lance as Node2D).get_global_transform() * (srect as Rect2))
		var pxf := canvas * get_global_transform()
		var plbl := str(pointer_marks.get("label", ""))
		if plbl != "":
			var pw: float = FONT.get_string_size(plbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var pat: Vector2 = pointer_marks.get("label_at", Vector2.ZERO)
			var palign := int(pointer_marks.get("align", HORIZONTAL_ALIGNMENT_LEFT))
			var px := pat.x + 50.0 - pw * 0.5 if palign == HORIZONTAL_ALIGNMENT_CENTER else (pat.x if palign == HORIZONTAL_ALIGNMENT_LEFT else pat.x + 100.0 - pw)
			rects.append(pxf * Rect2(Vector2(px, pat.y - 15.0), Vector2(pw, 19.0)))
		if pointer_marks.has("text_box"):
			var tbox: Rect2 = pointer_marks.get("text_box", Rect2())
			if tbox.has_area():
				rects.append(pxf * tbox)
	if CLARITY.recording:
		for shape in CLARITY.recorded_shapes():
			if shape.kind == "rect" and shape.layer in ["text", "plate"]:
				rects.append(shape.rect as Rect2)
	for area in rects:
		if area.has_area() and segment_hits_rect(a, b, area.grow(3.0)):
			marker_link = PackedVector2Array()
			return


func clear_marker_link_if_hits(screen_rect: Rect2) -> void:
	if CLARITY.r50_layout or marker_link.size() != 2 or not screen_rect.has_area():
		return
	var a: Vector2 = marker_link[0]
	var b: Vector2 = marker_link[1].move_toward(a, 40.0)
	if segment_hits_rect(a, b, screen_rect.grow(3.0)):
		marker_link = PackedVector2Array()
		queue_redraw()


func _ready() -> void:
	add_to_group("formation_relay")
	if is_instance_valid(GameManager) and is_instance_valid(GameManager.squad_manager):
		_last_formation_switch_count = int(GameManager.squad_manager.get("formation_switch_count"))
	anchor = GameManager.player.global_position + first_seal_offset(MobileTuning.ui_layout_size(get_viewport_rect().size)) if is_instance_valid(GameManager.player) else Vector2.ZERO
	z_index = CLARITY.ground_z()
	pressure = preload("res://scripts/services/encounter_pressure.gd").new()
	add_child(pressure)
	pressure.configure(anchor,step)
	# R11: verdict lines and the seal reward banner draw on a layer above the
	# seal frames, elite halos and squad markers instead of underneath them.
	text_layer = Node2D.new()
	text_layer.name = "RuleTextLayer"
	text_layer.z_as_relative = false
	text_layer.z_index = TEXT_LAYER_Z
	add_child(text_layer)
	text_layer.draw.connect(_draw_text_layer)
	plate_layer = Node2D.new()
	plate_layer.name = "SealPlateLayer"
	plate_layer.z_as_relative = false
	plate_layer.z_index = PLATE_Z
	add_child(plate_layer)
	plate_layer.draw.connect(_draw_plate_layer)
	marker_label = Label.new()
	marker_label.add_theme_font_size_override("font_size",14)
	marker_label.add_theme_color_override("font_color",Color("ffdcac"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("111b2b")
	style.border_color = Color("c5a980")
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	marker_label.add_theme_stylebox_override("normal",style)
	marker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Share the HUD's CSS-space canvas, above notices but below modal pages.
	marker_label.z_index = 28
	GameManager.arena.get_node("HUD").root.add_child(marker_label)

func _process(delta: float) -> void:
	member_callout_time += maxf(0.0, delta)
	_update_label()
	visible = GameManager.run_mode == "campaign" and GameManager.game_running and (not completed or seal_flash_time < SEAL_FLASH_SECONDS)
	if get_tree().paused or not GameManager.game_running:
		return
	if GameManager.run_mode!="campaign":
		_tick_feedback(delta)
		return
	advance(delta)
	# R52: the marker was laid out before this frame's count; its number
	# follows the count of this very frame, like the plate on the seal.
	if is_instance_valid(marker_label) and marker_label.visible:
		marker_label.text = marker_text()
	queue_redraw()
	if is_instance_valid(text_layer):
		text_layer.queue_redraw()
	if is_instance_valid(plate_layer):
		plate_layer.queue_redraw()

func _tick_feedback(delta: float) -> void:
	wrong_timer = maxf(0,wrong_timer-delta)
	counter_timer = maxf(0,counter_timer-delta)
	feedback_timer = maxf(0,feedback_timer-delta)
	formation_link_timer = maxf(0.0, formation_link_timer - delta)
	if is_instance_valid(GameManager.squad_manager):
		var switch_count := int(GameManager.squad_manager.get("formation_switch_count"))
		if switch_count != _last_formation_switch_count:
			_last_formation_switch_count = switch_count
			var talent_cd_red := float(MetaProgress.get_talent_formation_cd_reduction()) if MetaProgress != null and MetaProgress.has_method("get_talent_formation_cd_reduction") else 0.0
			if talent_cd_red > 0.0:
				var reduced_cd := get_formation_switch_cooldown_duration()
				if float(GameManager.squad_manager.get("formation_cooldown")) > reduced_cd:
					GameManager.squad_manager.set("formation_cooldown", reduced_cd)
		var current_formation: String = GameManager.squad_manager.get_formation_id()
		if _last_formation_id != "" and current_formation != _last_formation_id:
			formation_link_timer = 1.0
			# R13: switching INTO an accepted formation while a pressure is up
			# shows the cause and effect over the captain.
			if not completed and is_instance_valid(pressure) and pressure.started and GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node, pressure.kind, current_formation):
				switch_card_text = switch_card_for(pressure.kind, current_formation)
				switch_card_time = 0.0
				# The switch card replaces the old verdict, so the screen never
				# shows a head count and a per-hit damage figure side by side.
				if not bool(pressure.last_result.get("correct", true)):
					pressure.result_age = maxf(pressure.result_age, 2.4)
				# R14: the backlash toast can outlive the 2.5 s penalty; a correct
				# switch always clears it so it never contradicts the switch card.
				clear_wrong_notice()
		_last_formation_id = current_formation
	seal_flash_time += maxf(0,delta)
	synergy_pulse_time += maxf(0,delta)
	switch_card_time += maxf(0,delta)

# R13: the switch card states what the formation does against this pressure,
# using the real rule values (encounter_pressure.gd hit 14/4, squad formation
# multipliers); it never claims an effect the rules do not apply.
const SWITCH_CARD_SECONDS := 1.4
var switch_card_text := ""
var switch_card_time := 99.0
static func switch_card_for(kind: String, formation: String) -> String:
	var pressure_name: String = {"front":"重盾正推","pincer":"兩翼包抄","artillery":"遠射落點"}.get(kind, "")
	var effect: String = {"wedge":"輸出 +15%・可封隙","ring":"隊長身邊隊員每擊受傷 14→4・可封隙","scatter":"移速 +8%・散開躲落點・可封隙"}.get(formation, "可封隙")
	if kind == "front" and formation == "ring":
		effect = "全隊受傷 -10%・可封隙"
	if kind == "pincer" and formation == "scatter":
		effect = "移速 +8%・可封隙"
	# R15: the secondary answer states its trade: slower seal, longer counter.
	var catalog: GDScript = load("res://scripts/services/starting_build_catalog.gd")
	var build: String = GameManager.active_starting_node if is_instance_valid(GameManager) else ""
	if catalog.is_secondary(kind, formation):
		var source: String = catalog.seal_time_source(build, kind, formation)
		var seconds: int = catalog.seal_seconds(build, kind, formation)
		var counter: int = int(catalog.counter_seconds(build, kind, formation))
		# R94.3B（B 線）：換陣後提示白話，原本「慢封 N 秒・反擊 N 秒」「快封 N 秒」；和戰鬥中「最快的陣形／較慢的陣形」同一說法。
		# 字數和原本一樣，卡片寬度不變（卡片會推開別的字，變寬會讓戰場上的字互相讓位的結果不同）。
		# R94.3 整合：後半截「增傷」改「反擊」，和戰報「較慢陣形・反擊 N 秒」、封隙「反擊 +20%」同一個詞。
		effect = effect.replace("可封隙", "較慢 %d 秒%s・反擊 %d 秒" % [seconds, source, counter])
	elif catalog.PRIMARY.get(kind, "") == formation:
		effect = effect.replace("可封隙", "最快 %d 秒" % catalog.seal_seconds("", kind, formation))
	return "%s → %s：%s" % [NAMES[maxi(0, ORDER.find(formation))], pressure_name, effect]

# R52: who stands on the seal this frame. The captain counts on the seal's
# centre (CAPTAIN_RADIUS); a member counts while the captain is there and it
# stands in its formation spot (FOLLOWER_TOLERANCE), which is then the ring of
# spots drawn around the seal. Counted whatever the formation, so the number
# matches the ground; only the accepted formation fills the seal.
func _count_on_seal(squad: Node, captain: Node2D) -> void:
	var members: Array = []
	captain_on = captain.global_position.distance_to(anchor) <= CAPTAIN_RADIUS
	if captain_on:
		for member in squad.get_members():
			if not is_instance_valid(member) or member == captain or not member.is_alive:
				continue
			if member.global_position.distance_to(squad.get_formation_world_position(member.formation_index)) <= FOLLOWER_TOLERANCE:
				members.append(member)
	settled = members.size()
	last_settled_members = members
	on_seal = (1 if captain_on else 0) + settled

func advance(delta: float) -> void:
	_tick_feedback(delta)
	_track_lesson_formation()
	_guide_remind_timer = maxf(0.0, _guide_remind_timer - maxf(0.0, delta))
	if clear_wrong_if_correct():
		clear_wrong_notice()
	if completed:
		if GameManager.boss_killed:
			GameManager.try_complete_campaign_victory()
		if not reward_saved:
			retry_timer = maxf(0.0, retry_timer - maxf(0.0, delta))
			if retry_timer <= 0.0:
				reward_saved = MetaProgress.award_formation_seal(GameManager.selected_stage_id) >= 0
				retry_timer = 2.0
		return
	var squad: Node = GameManager.squad_manager
	var captain: Node2D = GameManager.player
	if not is_instance_valid(squad) or not is_instance_valid(captain) or not captain.is_alive:
		hold = 0.0
		settled = 0
		on_seal = 0
		captain_on = false
		return
	settled = 0
	synergy_active = false
	_count_on_seal(squad, captain)
	_report_wave_results()
	if lesson_shield_active():
		_keep_lesson_clear(captain)
	if guide_mode():
		if guide_shield_active():
			_keep_guide_clear()
		_advance_guide(delta, captain)
		return
	if not is_open():
		hold = 0
		# R51: the first-ever seal wave warns LESSON_LEAD early, with the lesson.
		if not MetaProgress.seal_lesson_seen and not pressure.started and GameManager.elapsed_time >= OPEN_TIMES[mini(step,2)] - LESSON_LEAD:
			var lead_warning: float = OPEN_TIMES[mini(step,2)] + pressure.WARNING - GameManager.elapsed_time
			_start_lesson(lead_warning)
			lesson_safe = true
			pressure.begin(lead_warning, false)
			_refresh_hud_bar()
		return
	# A jump past the lead window (QA fixtures set the clock directly) keeps the
	# R51 fallback: the lesson shows with the usual wave and no lesson safety.
	if not pressure.started and not MetaProgress.seal_lesson_seen:
		_start_lesson(pressure.WARNING)
		pressure.begin()
		_refresh_hud_bar()
	pressure.begin()
	# The early lesson warning's guards arrive now, at the usual open time
	# (R52: kept LESSON_CLEAR_RADIUS away from the captain and the seal from
	# the frame they arrive).
	if pressure.threats_pending:
		pressure.spawn_pending_threats()
		if lesson_shield_active():
			_keep_lesson_clear(captain)
	var correct: bool = GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,squad.get_formation_id())
	var was_synergy := synergy_active_last
	synergy_active = correct and pressure.started and pressure.phase in ["warning","active"]
	if synergy_active and not was_synergy:
		synergy_pulse_time = 0.0
	synergy_active_last = synergy_active
	if pressure.started and pressure.phase in ["warning","active"]:
		pressure_seconds += maxf(0.0, delta)
		if correct:
			matched_seconds += maxf(0.0, delta)
	# R52: no backlash while the first-seal lesson is still being read.
	# R94.1：帶領期（第一次陣形不對，lesson_active）站進封隙只提醒、不扣血；之後照原規則。
	# 和 6 秒的保護一樣，只在課程照正常流程（提前預警）開始時（lesson_safe）；測試直接跳時間開的課程照原規則。
	# 白話：「陣形不對，扣血了」（原本「錯陣反噬：進度歸零」）。
	if not correct and captain.global_position.distance_to(anchor) <= CAPTAIN_RADIUS and wrong_timer <= 0 and lesson_safe and lesson_active():
		if _guide_remind_timer <= 0.0:
			_guide_remind_timer = 2.5
			guide_reminders += 1
	elif not correct and captain.global_position.distance_to(anchor) <= CAPTAIN_RADIUS and wrong_timer <= 0 and not lesson_shield_active():
		wrong_timer = 2.5
		wrong_penalties += 1
		captain.take_damage(8.0,anchor+Vector2(1,0))
		GameManager.show_toast(backlash_text(), "battle", true)
	if not correct or captain.global_position.distance_to(anchor) > 160:
		hold = 0.0
		return
	# Warning and active geometry must be handled before the seal advances.
	if pressure.phase != "recovery":
		return
	if captain.global_position.distance_to(anchor) > CAPTAIN_RADIUS or settled < 2:
		# Dodge, then regroup: a short return window preserves banked hold.
		if pressure.clock > pressure.warning_seconds + pressure.ACTIVE + 1.1:
			hold = 0
		return
	var gained: float=maxf(0.0, delta) * GameManager.STARTING_BUILD.seal_rate(GameManager.active_starting_node, pressure.kind, squad.get_formation_id()) * _seal_meta_speed_mult()
	hold += gained
	# R33: each member's own seconds on the seal, for the result's key contributions.
	for member in last_settled_members:
		if member.get("hero_id") != null:
			var row: Dictionary = GameManager.contribution_row(str(member.get("hero_id")))
			row["seal"] = float(row.get("seal", 0.0)) + maxf(0.0, delta)
	# The escort/collect node measures only its own alternative, not the R15
	# secondary answer every build now has.
	if (GameManager.active_starting_node=="spec_escort" and pressure.kind=="front" and squad.get_formation_id()=="ring") or (GameManager.active_starting_node=="spec_collect" and pressure.kind=="pincer" and squad.get_formation_id()=="scatter"): GameManager.starting_benefits.alternative_hold+=maxf(0.0, delta) # R17: real seconds, matching the 7 s shown on the top bar
	if hold < HOLD_SECONDS:
		return
	if step==2 and GameManager.elapsed_time<90.0:
		return
	_complete_seal(squad)

# R94：帶領步驟：隊長站進發光圈 GUIDE_HOLD 秒就完成第一道封隙。
func _advance_guide(delta: float, captain: Node2D) -> void:
	hold = 0.0
	if GameManager.elapsed_time < guide_open_time():
		return
	guide_time += maxf(0.0, delta)
	if guide_started_at < 0.0:
		guide_started_at = GameManager.elapsed_time
		_refresh_hud_bar()
	if captain.global_position.distance_to(anchor) > GUIDE_RADIUS:
		return
	guide_hold += maxf(0.0, delta)
	if guide_hold < GUIDE_HOLD:
		return
	guide_completed_at = GameManager.elapsed_time
	FIRST_RUN_FLAGS.mark_done(FIRST_RUN_FLAGS.SEAL_GUIDE)
	_complete_seal(GameManager.squad_manager)
	_refresh_hud_bar()

func _complete_seal(squad: Node) -> void:
	history.append({"formation": squad.get_formation_id(), "pressure":pressure.kind,"cycles":pressure.cycles,"time": GameManager.elapsed_time, "followers": settled})
	counter_timer = GameManager.STARTING_BUILD.counter_seconds(GameManager.active_starting_node, pressure.kind, squad.get_formation_id())
	last_seal_counter = int(round(counter_timer))
	feedback_timer = 1.4
	seal_flash_time = 0.0
	seal_flash_at = anchor
	last_seal_heal = int(GameManager.STARTING_BUILD.seal_heal(pressure.kind, squad.get_formation_id()))
	seal_flash_text = seal_text(step+1, last_seal_counter, last_seal_heal)
	var best_seconds := -1.0
	member_callout_hero = null
	for member in last_settled_members:
		if is_instance_valid(member) and member.get("hero_id") != null:
			var seconds := float(GameManager.contribution_row(str(member.get("hero_id"))).get("seal", 0.0))
			if seconds > best_seconds:
				best_seconds = seconds
				member_callout_hero = member
	if is_instance_valid(member_callout_hero):
		member_callout = "%s・守住封隙" % str(member_callout_hero.get("display_name"))
		member_callout_time = 0.0
	seal_flash_slow = GameManager.STARTING_BUILD.is_secondary(pressure.kind, squad.get_formation_id())
	GameManager.request_combat_impact(5.0,0.035)
	EntityFactory.spawn_death_burst(anchor,Color("bdf0ff") if seal_flash_slow else Color("ffdcac"),3.4,"gold_rain")
	if GameManager.active_starting_node=="spec_prepare":
		for member in squad.get_members(): GameManager.starting_benefits.healing_forgone+=minf(last_seal_heal,member.max_hp-member.current_hp)
	else:
		squad.heal_members(float(last_seal_heal))
	step += 1
	hold = 0.0
	# R94：封隙加獎勵：金幣，並讓限時出現的最終頭目變弱；完成時手機震一下（A2 的 haptics.gd）。
	last_seal_gold = GameManager.award_seal_bonus(step) if GameManager.has_method("award_seal_bonus") else 0
	pulse_seal_haptic()
	if step == ORDER.size():
		completed = true
		pressure.enabled = false
		GameManager.try_complete_campaign_victory()
		var reward := MetaProgress.award_formation_seal(GameManager.selected_stage_id)
		reward_saved = reward >= 0
		retry_timer = 2.0
		var record := "首次封隙殘響 +4。" if reward > 0 else "本關封隙已收藏。" if reward == 0 else "紀錄尚未存好，稍後重試。"
		GameManager.show_toast(("三陣封隙完成！不回血・反擊 +20%，10 秒；" if GameManager.active_starting_node=="spec_prepare" else "三陣封隙完成！全隊回血；") + record + bonus_words(), "battle", true)
	else:
		anchor += Vector2(0, -170) if step == 1 else Vector2(-210, 0)
		pressure.configure(anchor,step)
		# R11: the reward is already on the world banner (seal_text); the toast
		# points at the next seal instead of repeating it.
		GameManager.show_toast(seal_toast_text(step, last_seal_counter), "battle", true)
	if AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx("level_up")

var last_seal_counter := 5
var last_seal_gold := 0
func seal_toast_text(step: int, counter: int = -1) -> String:
	var seconds := counter if counter > 0 else (10 if GameManager.active_starting_node=="spec_prepare" else 5)
	# R52: the next seal opens at its own time (OPEN_TIMES), not right away.
	var wait := ceili(OPEN_TIMES[mini(step, 2)] - GameManager.elapsed_time)
	var next := ("第 %d 道已開啟" % (step + 1)) if wait <= 0 else ("第 %d 道 %d 秒後開啟" % [step + 1, wait])
	return "封隙 %d/3｜%s・加成 %d 秒%s" % [step, next, seconds, bonus_words()]

# R94：封隙的額外獎勵（金幣、最終頭目變弱）。
func bonus_words() -> String:
	if last_seal_gold <= 0:
		return ""
	return "・金幣 +%d・最終頭目 -%d%%" % [last_seal_gold, roundi(STAGE_FINALE.weaken_ratio(mini(step, 3)) * 100.0)]

var last_seal_heal := 8
# R19: the seal flash takes the fast (gold) or slow (cyan) colour of its answer.
var seal_flash_slow := false
func seal_text(count: int, counter: int = -1, heal: int = 8) -> String:
	if GameManager.active_starting_node=="spec_prepare":
		return "封隙 %d/3・不回血・反擊 +20%% %d 秒" % [count, counter if counter > 0 else 10]
	return "封隙 %d/3・回血 +%d・反擊 +20%% %d 秒" % [count, heal, counter if counter > 0 else 5]

# R10 (Claude): verdict lines sit between the top HUD band and the bottom
# equipment/notice band, so a seal near the screen edge never hides them.
const VERDICT_TOP_BAND := 112.0
const VERDICT_BOTTOM_BAND := 104.0
# R43: unit = viewport pixels per layout pixel. On a 3x phone the bands were
# a third of their size, so verdict lines slid under the 召喚／裝備 buttons.
static func clamp_screen_point(screen: Vector2, view: Vector2, width: float, unit: float = 1.0) -> Vector2:
	screen.x = clampf(screen.x, 8.0 * unit, maxf(8.0 * unit, view.x - width - 8.0 * unit))
	screen.y = clampf(screen.y, VERDICT_TOP_BAND * unit, maxf(VERDICT_TOP_BAND * unit, view.y - VERDICT_BOTTOM_BAND * unit))
	return screen
# R11: elite name plates step aside from verdict lines and the seal marker.
# R36: does a local rect cover rule text reserved by someone other than this relay?
func _covers_other_text(local_rect: Rect2) -> bool:
	if not is_inside_tree():
		return false
	var screen := (get_viewport().get_canvas_transform() * get_global_transform()) * local_rect
	var mine: Array[Rect2] = []
	for key in Enemy._reserved_by_owner.keys():
		var entry: Dictionary = Enemy._reserved_by_owner[key]
		var node = entry.owner.get_ref() if entry.owner != null else null
		if node == text_layer or node == self:
			mine.append_array(entry.rects)
	for area in Enemy.active_label_areas():
		if not mine.has(area) and screen.intersects(area):
			return true
	return false

func _reserve_for_plates(local_rect: Rect2) -> void:
	if is_inside_tree():
		Enemy.reserve_label_area((get_viewport().get_canvas_transform() * get_global_transform()) * local_rect, text_layer if is_instance_valid(text_layer) else self)

# R52: a word box (local units) moved off the members' bodies, staying clear
# of the HUD boxes and on screen; INF when no spot nearby clears (the words
# are skipped that frame rather than drawn over a member).
func _off_bodies(local_rect: Rect2) -> Vector2:
	if not is_inside_tree() or not is_instance_valid(text_layer):
		return Vector2.ZERO
	# R53: this relay's own words keep off its 人數牌 and its seal frame as
	# well (keep_clear skips the owner's marks for everyone else's sake).
	var also := Enemy.hud_areas()
	also.append_array(own_keep_clear())
	# R54: verdict words also step off elite and boss name plates (月盾).
	also.append_array(CLARITY.name_plate_rects(self))
	return CLARITY.local_off_bodies(text_layer, local_rect, also, Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size))

# R53: the marks this relay keeps clear (seal frame, 人數牌, edge pointer), px.
func own_keep_clear() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var entry: Dictionary = CLARITY._keep_clear.get(get_instance_id(), {})
	for row in entry.get("rows", []):
		out.append((row.rect as Rect2).grow(CLARITY.TEXT_BODY_GAP))
	if seal_plate_bounds.has_area() and out.is_empty():
		out.append(seal_plate_bounds.grow(CLARITY.TEXT_BODY_GAP))
	return out

func _keep_on_screen(local_at: Vector2, width: float) -> Vector2:
	if not is_inside_tree():
		return local_at
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var view := get_viewport().get_visible_rect().size
	var unit := view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x)
	return xf.affine_inverse() * clamp_screen_point(xf * local_at, view, width * xf.x.length(), unit)

# R44: both verdict lines (drawn centred on at.x + 140) slide sideways off any
# HUD button or panel, so 「楔形正確・封隙照算…」 never runs under the stage name.
# R45: the seal's own ring counts too. When the verdict is pushed down onto
# its seal by the top band, it slides off the ring instead of hiding 第N道.
func _verdict_off_hud(local_at: Vector2, box_width: float) -> Vector2:
	if not is_inside_tree():
		return local_at
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var box := xf * Rect2(local_at + Vector2(140.0 - box_width / 2.0, -22.0), Vector2(box_width, 88.0))
	var blockers := Enemy.hud_areas()
	blockers.append(seal_ring_area(xf * Rect2(anchor - Vector2.ONE * CAPTAIN_RADIUS, Vector2.ONE * CAPTAIN_RADIUS * 2.0)))
	# R53: nor on the 人數牌 (on top of everything now, so nothing may lie under it)
	if seal_plate_bounds.has_area() and not CLARITY.r50_layout:
		blockers.append(seal_plate_bounds)
	var view := get_viewport().get_visible_rect().size
	for core in get_tree().get_nodes_in_group("forge_cores"):
		for id in ["near", "far"]:
			if core.done and (not core.solved or id != core.socket_used):
				continue
			var half := Vector2.ONE * float(core.socket_half(id))
			var at: Vector2 = core.socket_global(id)
			blockers.append(get_viewport().get_canvas_transform() * Rect2(at - half, half * 2.0))
	# R51: and off a moon bloom's rings, with a gap, so 「楔形正確・無人中招」
	# no longer rests on the bloom's countdown ring and reads as its result.
	if not CLARITY.r50_layout:
		for bloom in get_tree().get_nodes_in_group("moon_blooms"):
			if bloom is Node2D and not bool(bloom.get("done")):
				blockers.append(get_viewport().get_canvas_transform() * Rect2((bloom as Node2D).global_position - Vector2.ONE * BLOOM_RING_CLEAR, Vector2.ONE * BLOOM_RING_CLEAR * 2.0))
	# R51: first try a slide that also keeps off the members' bodies and the
	# other plates (a gear-core plate, a bloom plate); when no such row is
	# left, the R45 placement below is used as before.
	# Rows a little above and below are tried too (a phone shows the squad
	# large, and one row is often all bodies).
	if not CLARITY.r50_layout:
		var with_bodies := blockers.duplicate()
		with_bodies.append_array(CLARITY.body_screen_rects(self))
		with_bodies.append_array(Enemy.active_label_areas_except(text_layer))
		for lift in VERDICT_BODY_ROWS:
			var row := Rect2(box.position + Vector2(0.0, float(lift) * box.size.y), box.size)
			var body_shift := slide_off_hud(row, with_bodies, view.x)
			var body_spot := Rect2(row.position + Vector2(body_shift, 0), row.size)
			if Rect2(Vector2.ZERO, view).encloses(body_spot) and not covers_hud(body_spot, with_bodies):
				return local_at + xf.affine_inverse().basis_xform(body_spot.position - box.position)
	var shift := slide_off_hud(box, blockers, get_viewport().get_visible_rect().size.x)
	var candidate := Rect2(box.position + Vector2(shift, 0), box.size)
	if Rect2(Vector2.ZERO, view).encloses(candidate) and not covers_hud(candidate, blockers):
		return local_at + Vector2(shift / maxf(0.001, xf.x.length()), 0.0)
	# A row trapped between two sockets may have no horizontal solution.
	# Try the edges of the obstacles to find the nearest fully visible slot.
	var xs := [box.position.x, 0.0, view.x - box.size.x]
	var ys := [box.position.y, 0.0, view.y - box.size.y]
	for rect in blockers:
		xs.append(rect.position.x - box.size.x - 7.0)
		xs.append(rect.end.x + 7.0)
		ys.append(rect.position.y - box.size.y - 7.0)
		ys.append(rect.end.y + 7.0)
	var distance := INF
	var best := Vector2.INF
	for x in xs:
		for y in ys:
			candidate.position = Vector2(x, y)
			var d := box.position.distance_squared_to(candidate.position)
			if d < distance and Rect2(Vector2.ZERO, view).encloses(candidate) and not covers_hud(candidate, blockers):
				best = local_at + xf.affine_inverse().basis_xform(candidate.position - box.position)
				distance = d
	return best

# R51: the verdict's body-free rows, in box heights from its own row.
const VERDICT_BODY_ROWS := [0.0, -1.0, 1.0, -2.0]
# R51: a bloom's countdown ring (CUT_RADIUS + 12, 7 px ink) plus a 12-unit gap.
const BLOOM_RING_CLEAR := 96.0 + 12.0 + 4.0 + 12.0
# slide_off_hud keeps 6 px from every blocker; the ring is shrunk first so a
# verdict resting just above or below its seal stays where it is.
static func seal_ring_area(ring: Rect2) -> Rect2:
	return ring.grow(-6.0)

static func slide_off_hud(box: Rect2, hud: Array[Rect2], view_x: float) -> float:
	var shift := 0.0
	for attempt in 3:
		var moved := Rect2(box.position + Vector2(shift, 0.0), box.size)
		var blocker := Rect2()
		for area in hud:
			if moved.intersects(area.grow(6.0)):
				blocker = area
				break
		if blocker.size == Vector2.ZERO:
			return shift
		var left := blocker.position.x - 6.0 - moved.end.x
		var right := blocker.end.x + 6.0 - moved.position.x
		var fits_left := moved.position.x + left >= 0.0
		var fits_right := moved.end.x + right <= view_x
		shift += left if fits_left and (absf(left) <= absf(right) or not fits_right) else right
	return shift

# R51: every resolved seal wave also goes to the battle report, so the last
# verdict can be looked up after its ground plate fades.
func _report_wave_results() -> void:
	if not is_instance_valid(pressure) or pressure.waves_resolved <= reported_waves:
		return
	reported_waves = pressure.waves_resolved
	if pressure.last_result.is_empty():
		return
	GameManager.record_battle_verdict("第 %d 道攻勢：%s" % [mini(step + 1, 3), result_text(pressure.last_result)])

func result_text(result: Dictionary) -> String:
	var name: String = NAMES[maxi(0,ORDER.find(str(result.formation)))]
	var members: int = int(result.members)
	var hit: int = int(result.hit)
	if int(result.protected) > 0:
		return "%s護住 %d 人・減傷 %d" % [name,int(result.protected),int(result.reduced)]
	if hit == 0:
		return "%s正確・無人中招" % name if bool(result.correct) else "無人中招・%s不能封隙" % name
	return "%s正確・%d/%d 人中招" % [name,hit,members] if bool(result.correct) else "錯陣・%d/%d 人中招" % [hit,members]

# Vector badge of a formation (assets/ui/r8_vector); size is the badge radius.
func _draw_badge(center: Vector2, id: String, radius: float) -> void:
	var texture: Texture2D = BADGES.get(id, BADGES.wedge)
	draw_texture_rect(texture, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)

func _draw_glyph(center: Vector2, id: String, color: Color, size: float) -> void:
	var ink := Color("08121f",0.9)
	match id:
		"wedge":
			var tri := PackedVector2Array([center+Vector2(size,0),center+Vector2(-size*0.7,-size*0.8),center+Vector2(-size*0.7,size*0.8),center+Vector2(size,0)])
			draw_polyline(tri,ink,7,true)
			draw_polyline(tri,color,3.5,true)
		"ring":
			draw_arc(center,size*0.8,0,TAU,28,ink,7,true)
			draw_arc(center,size*0.8,0,TAU,28,color,3.5,true)
			draw_circle(center,4,color)
		_:
			for offset in [Vector2(-size*0.75,-size*0.45),Vector2(size*0.75,-size*0.45),Vector2(0,size*0.6)]:
				draw_circle(center+offset,6.5,ink)
				draw_circle(center+offset,4.5,color)

func hint() -> String:
	return "封隙 3/3・完成" if completed else "封隙 %d/3｜第 %d 道・%s" % [step,step+1,next_action()]

# R53: what the seal's readouts share the screen with, in viewport px, for the
# R53 test and the Web capture: the 人數牌 and what lies on it, the keep-clear
# marks, every floating word (damage numbers and the words other nodes placed)
# and the overlaps between them. Measurement only.
func floating_words() -> Array:
	var rows: Array = []
	if not is_inside_tree():
		return rows
	for number in EntityFactory.active_damage_numbers:
		if is_instance_valid(number) and number.is_inside_tree() and number.get("value_label") is Label and (number.value_label as Label).is_visible_in_tree() and bool(number.get("is_active")):
			rows.append({"kind": "number", "rect": number.backing_screen_rect(), "text": str(number.value_label.text)})
	for word in CLARITY.noted_words():
		rows.append({"kind": str(word.kind), "rect": word.rect, "text": str(word.kind)})
	return rows

func visibility_probe() -> Dictionary:
	if not is_inside_tree():
		return {}
	var view := get_viewport_rect().size
	var unit := view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x)
	var keep := CLARITY.keep_clear_rows(self)
	# this relay's own marks count too (keep_clear_rows skips the caller)
	var own: Dictionary = CLARITY._keep_clear.get(get_instance_id(), {})
	keep.append_array(own.get("rows", []))
	var words := floating_words()
	var overlaps: Array = []
	for word in words:
		for mark in keep:
			var area: Rect2 = (word.rect as Rect2).intersection(mark.rect as Rect2)
			if area.has_area() and not (str(mark.kind) == "socket" and str(word.kind) == "forge_verdict"):
				overlaps.append({"word": word.get("text", word.get("source", "")), "mark": mark.kind, "px": snappedf(area.get_area(), 0.1)})
	# words against words (and the elite name plates), for the centre count
	var plates := CLARITY.name_plate_rects(self)
	var texts: Array = []
	for word in words:
		texts.append(word.rect)
	texts.append_array(plates)
	if seal_plate_bounds.has_area():
		texts.append(seal_plate_bounds)
	var word_overlaps := 0
	for i in range(texts.size()):
		for j in range(i + 1, texts.size()):
			if (texts[i] as Rect2).intersection(texts[j] as Rect2).has_area():
				word_overlaps += 1
	var plate_hud := 0.0
	var plate_bodies := 0.0
	if seal_plate_bounds.has_area():
		for area in Enemy.hud_areas():
			plate_hud += seal_plate_bounds.intersection(area).get_area()
		for body in CLARITY.body_screen_rects(self):
			plate_bodies += seal_plate_bounds.intersection(body).get_area()
	var keep_rows: Array = []
	for mark in keep:
		keep_rows.append({"kind": mark.kind, "rect": CLARITY._row(mark.rect)})
	var word_rows: Array = []
	for word in words:
		word_rows.append({"kind": word.kind, "rect": CLARITY._row(word.rect), "text": word.get("text", word.get("source", ""))})
	return {
		"unit": unit,
		"plate": CLARITY._row(seal_plate_bounds) if seal_plate_bounds.has_area() else [],
		"plate_text": seal_plate_text() if is_open() else "",
		"plate_z": CLARITY.absolute_z(plate_layer) if is_instance_valid(plate_layer) else 0,
		"plate_cover_px": snappedf(plate_cover, 0.1),
		"plate_hud_px": snappedf(plate_hud, 0.1),
		"plate_body_px": snappedf(plate_bodies, 0.1),
		"plate_link": plate_link.size() == 2,
		"keep_clear": keep_rows,
		"words": word_rows,
		"word_mark_overlaps": overlaps,
		"word_overlaps": word_overlaps,
		"lesson_line": lesson_seal_line() if lesson_active() else "",
	}

func probe() -> Dictionary:
	var screen := get_viewport().get_canvas_transform() * anchor
	var captain_screen: Vector2 = get_viewport().get_canvas_transform() * GameManager.player.global_position if is_instance_valid(GameManager.player) else Vector2.ZERO
	return {"step": step,"pressure":pressure.kind,"phase":pressure.phase,"cycles":pressure.cycles,"wrong":wrong_penalties,"required":required_formation(),"marker":marker_text(),"open":is_open(), "completed": completed, "hold": hold, "settled": settled, "on_seal": on_seal, "captain_on": captain_on, "seal_plate": seal_plate_text() if is_open() else "", "distance": GameManager.player.global_position.distance_to(anchor) if is_instance_valid(GameManager.player) else -1.0, "anchor_x": screen.x, "anchor_y": screen.y, "captain_x":captain_screen.x, "captain_y":captain_screen.y, "saved": reward_saved, "lesson": lesson_probe(), "ground_template": _template_probe()}

# R51: the first-seal lesson's window and the warning left when it appeared,
# and the formation ground template, for the review capture.
func lesson_probe() -> Dictionary:
	var warning_left: float = maxf(0.0, pressure.warning_seconds - pressure.clock) if is_instance_valid(pressure) and pressure.started and pressure.phase == "warning" else -1.0
	return {"active": lesson_active(), "started_at": lesson_started_at, "until": lesson_until, "warning_left_at_start": lesson_warning_left, "warning_left": warning_left, "phase": pressure.phase if is_instance_valid(pressure) else "", "verdict": GameManager.last_battle_verdict}

func _template_probe() -> Dictionary:
	var squad: Node = GameManager.squad_manager
	if not is_instance_valid(squad) or not is_instance_valid(squad.get("ground_template")):
		return {}
	return squad.ground_template.probe()

# Flip world-space readouts below the seal when the seal sits under the top HUD.
func _label_below(point: Vector2) -> bool:
	# Top of the two-line readout above the seal, against the top HUD band.
	var screen: Vector2 = get_viewport().get_canvas_transform() * (point - Vector2(0, CAPTAIN_RADIUS + 64))
	return screen.y < get_viewport_rect().size.y * 0.27

# R41: a seal on screen but under the formation, skill, energy or equipment
# controls counts as hidden too; the edge pointer shows it instead.
const COVER_CONTROLS := ["FormationButton", "SummonButton", "CaptainEnergyReadout", "EquipmentPanel", "PhoneEquipmentButton", "ActiveAbilityButton", "VirtualJoystick", "DashButton", "HudMenuButton", "HudVillageButton", "HudAdButton", "HudGachaButton", "LoopMinimap", "AutoBattleButton"]
# R94：上方資訊列與下方按鈕區之間才是看得到封隙的地方（截圖手 030、036：封隙在搖桿、衝刺鈕底下，
# 原本只算陣形／召喚等幾顆鈕，邊距又是 110 個畫面像素，手機 2 倍螢幕上只剩 55，提示箭頭沒出現）。
const TOP_BAND_CONTROLS := ["HUDPanel", "ScorePanel", "TimeLabel", "TacticalHint", "PauseButton"]
const BOTTOM_BAND_CONTROLS := ["VirtualJoystick", "SummonButton", "PhoneEquipmentButton", "HudMenuButton", "DashButton", "FormationButton", "ActiveAbilityButton", "EquipmentPanel", "CaptainEnergyReadout"]

func _cover_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not is_instance_valid(marker_label) or marker_label.get_parent() == null:
		return rects
	for control_name in COVER_CONTROLS:
		var control := _hud_node(marker_label.get_parent(), control_name)
		if control != null and control.is_visible_in_tree():
			rects.append(control.get_global_rect())
	# R94：戰報鈕、連斬框也會蓋住封隙。
	var hud_layer: Node = marker_label.get_parent().get_parent()
	var journal: Variant = hud_layer.get("battle_journal") if hud_layer != null else null
	if journal is Node and is_instance_valid(journal) and (journal as Node).get("button") is Control and ((journal as Node).get("button") as Control).is_visible_in_tree():
		rects.append(((journal as Node).get("button") as Control).get_global_rect())
	var readout := _hud_node(marker_label.get_parent(), "CombatReadout")
	if readout != null and readout.is_visible_in_tree() and readout.get("panel") is Control:
		rects.append((readout.get("panel") as Control).get_global_rect())
	return rects

# R42: a seal within EDGE_MARGIN screen pixels of the edge is mostly cut off;
# it counts as out of view so the pointer and its formation badge show it.
const EDGE_MARGIN := 110.0

static func seal_in_view(view: Rect2, point: Vector2, unit: float) -> bool:
	return view.grow(-EDGE_MARGIN * unit).has_point(point)

static func covered_by(point: Vector2, covers: Array[Rect2]) -> bool:
	for rect in covers:
		if rect.grow(20.0).has_point(point):
			return true
	return false

func seal_under_controls() -> bool:
	if not is_inside_tree():
		return false
	var size := get_viewport_rect().size
	var layout_size := MobileTuning.ui_layout_size(size)
	var point: Vector2 = (get_viewport().get_canvas_transform() * get_global_transform() * anchor) / (size.x / maxf(1.0, layout_size.x))
	return covered_by(point, _cover_rects()) or not seal_in_safe_band(point)

# R94：畫面上真正看得到戰場的範圍（版面單位）：上方資訊列下緣到下方按鈕區上緣。
func safe_battle_rect() -> Rect2:
	var layout_size := MobileTuning.ui_layout_size(get_viewport_rect().size) if is_inside_tree() else Vector2(1280, 720)
	var hud_root: Node = marker_label.get_parent() if is_instance_valid(marker_label) else null
	if hud_root == null:
		return Rect2(Vector2.ZERO, layout_size)
	var top := 0.0
	var bottom := layout_size.y
	for control_name in TOP_BAND_CONTROLS:
		var control := _hud_node(hud_root, control_name)
		if control != null and control.is_visible_in_tree():
			top = maxf(top, control.get_global_rect().end.y)
	# 連斬／頭目血量框（全螢幕節點裡的 panel）和小地圖出現時也算上方資訊列。
	for extra in _top_extra_rects(hud_root):
		top = maxf(top, extra.end.y)
	for control_name in BOTTOM_BAND_CONTROLS:
		var control := _hud_node(hud_root, control_name)
		if control != null and control.is_visible_in_tree() and control.get_global_rect().position.y > layout_size.y * 0.5:
			bottom = minf(bottom, control.get_global_rect().position.y)
	return Rect2(0.0, top, layout_size.x, maxf(0.0, bottom - top))

# HUD 節點照名字找一次就記住（每格會量好幾次，不要每次都整棵樹搜尋）。
var _hud_nodes := {}
func _hud_node(hud_root: Node, control_name: String) -> Control:
	var cached: Variant = _hud_nodes.get(control_name)
	if cached is Control and is_instance_valid(cached):
		return cached
	var found := hud_root.find_child(control_name, true, false) as Control
	if found != null:
		_hud_nodes[control_name] = found
	return found

func _top_extra_rects(hud_root: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var readout := _hud_node(hud_root, "CombatReadout")
	if readout != null and readout.is_visible_in_tree() and readout.get("panel") is Control:
		rects.append((readout.get("panel") as Control).get_global_rect())
	var minimap := _hud_node(hud_root, "LoopMinimap")
	if minimap != null and minimap.is_visible_in_tree():
		rects.append(minimap.get_global_rect())
	return rects

# 封隙中心離安全範圍邊緣不到半個封隙大小，就算被蓋住（大半個封隙看不到）。
func seal_in_safe_band(point: Vector2) -> bool:
	if not is_inside_tree():
		return true
	var size := get_viewport_rect().size
	var px := size.x / maxf(1.0, MobileTuning.ui_layout_size(size).x)
	var seal_px := CAPTAIN_RADIUS * (get_viewport().get_canvas_transform() * get_global_transform()).x.length() / maxf(0.001, px)
	var safe := safe_battle_rect()
	return safe.grow(-seal_px * 0.5).has_point(point)

# When the seal is outside the view, an edge pointer shows where it is and
# which formation it needs; it disappears once the seal is on screen.
# R42: decided now, not from the last drawn pointer, which can be stale when
# the seal is drawn without its pointer; a seal in view keeps its marker beside it.
func pointer_needed() -> bool:
	if not is_inside_tree():
		return false
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var size := get_viewport_rect().size
	var top_left: Vector2 = inverse * Vector2.ZERO
	var view := Rect2(top_left, inverse * size - top_left)
	return not seal_in_view(view, anchor, view.size.x / maxf(1.0, size.x)) or seal_under_controls()

# R42: when the spot under the seal is taken, try spots around it before the
# screen-wide grid, nearest first, so the 第N道 marker stays by its seal
# instead of jumping to the far left column.
# R43: the marker also keeps off every HUD button (戰報, pause, skills) and the
# panels on the right column: kill/gold, the minimap with the stage name under
# it, and the notice. Rects in the same layout space as the marker.
const HUD_PANELS := ["ScorePanel", "ToastPanel", "HUDPanel"]

func _hud_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var hud_root := marker_label.get_parent() if is_instance_valid(marker_label) else null
	if hud_root == null:
		return rects
	if _hud_buttons.is_empty():
		for node in hud_root.find_children("*", "Button", true, false):
			_hud_buttons.append(node as Control)
	for button in _hud_buttons:
		if is_instance_valid(button) and button.is_visible_in_tree():
			rects.append(button.get_global_rect())
	for panel_name in HUD_PANELS:
		var panel := hud_root.find_child(panel_name, true, false) as Control
		if panel != null and panel.is_visible_in_tree():
			rects.append(panel.get_global_rect())
	var minimap := hud_root.find_child("LoopMinimap", true, false) as Control
	if minimap != null and minimap.is_visible_in_tree():
		rects.append(minimap_column(minimap.get_global_rect()))
	return rects

# The stage name (第8關・珊潮遺都) is drawn under the minimap and can run left of it.
static func minimap_column(rect: Rect2) -> Rect2:
	var width := maxf(rect.size.x, 190.0)
	return Rect2(rect.end.x - width, rect.position.y, width, rect.size.x + 24.0)

static func covers_hud(rect: Rect2, hud: Array[Rect2]) -> bool:
	for area in hud:
		if rect.intersects(area.grow(6.0)):
			return true
	return false

# From the marker's nearest edge to the seal, only when they are more than
# LINK_GAP apart; otherwise empty.
const LINK_GAP := 70.0

static func link_points(marker: Rect2, seal: Vector2) -> PackedVector2Array:
	var near := Vector2(clampf(seal.x, marker.position.x, marker.end.x), clampf(seal.y, marker.position.y, marker.end.y))
	if near.distance_to(seal) <= LINK_GAP:
		return PackedVector2Array()
	return PackedVector2Array([near, seal + near.direction_to(seal) * -34.0])

func _draw_marker_link() -> void:
	_prune_crossing_marker_link()
	if marker_link.size() != 2 or not is_instance_valid(marker_label) or not marker_label.visible or guides_wait:
		return
	var to_local := (get_viewport().get_canvas_transform() * get_global_transform()).affine_inverse()
	var a: Vector2 = to_local * marker_link[0]
	var c: Vector2 = to_local * marker_link[1]
	draw_line(a, c, Color("08121f", 0.7), 5.0, true)
	draw_dashed_line(a, c, Color("ffdcac", 0.9), 2.0, 9.0, true)
	draw_circle(c, 4.0, Color("ffdcac"))

static func near_first(start: Vector2, width: float, grid: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = grid.duplicate()
	for dy in [-40.0, 40.0, -80.0, 80.0, -120.0, 120.0]:
		out.append(start + Vector2(0, dy))
	for dx in [-(width * 0.6), width * 0.6, -(width * 1.1), width * 1.1]:
		for dy in [0.0, -40.0, 40.0]:
			out.append(start + Vector2(dx, dy))
	out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(start) < b.distance_squared_to(start))
	return out

func _draw_offscreen_pointer() -> void:
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var size := get_viewport_rect().size
	var top_left: Vector2 = inverse * Vector2.ZERO
	var bottom_right: Vector2 = inverse * size
	var view := Rect2(top_left, bottom_right - top_left)
	# Keep the pointer clear of the HUD bands: top panels, bottom controls, sides.
	var unit: float = view.size.x / maxf(1.0, size.x)
	# R12: top margin 190 keeps the pointer below the kill/gold panel.
	var inner := Rect2(view.position + Vector2(300, 190) * unit, view.size - Vector2(600, 340) * unit)
	# R94：指示箭頭放在上方資訊列與下方按鈕區之間（版面單位換成世界座標），不再落到搖桿、召喚鈕旁。
	var band := safe_battle_rect()
	if band.size.x > 160.0 and band.size.y > 150.0:
		var px := size.x / maxf(1.0, MobileTuning.ui_layout_size(size).x)
		var to_world := (get_viewport().get_canvas_transform() * get_global_transform()).affine_inverse()
		# 左右留邊：手機窄畫面只留箭頭本身的寬度，寬畫面多留一些（兩側有戰報、連斬等按鈕與框）。
		var side := clampf(band.size.x * 0.18, POINTER_REACH + 12.0, 300.0)
		var band_a: Vector2 = to_world * ((band.position + Vector2(side, POINTER_REACH)) * px)
		var band_b: Vector2 = to_world * ((band.end - Vector2(side, POINTER_REACH + 26.0)) * px)
		inner = Rect2(band_a, band_b - band_a).abs()
	if inner.size.x <= 0 or inner.size.y <= 0 or (seal_in_view(view, anchor, unit) and not seal_under_controls()):
		pointer_layout = Vector2(-1, -1)
		return
	var center := view.get_center()
	var direction := center.direction_to(anchor)
	var point := Vector2(clampf(anchor.x, inner.position.x, inner.end.x), clampf(anchor.y, inner.position.y, inner.end.y))
	var compact := BattleLayout.compact_battle(size)
	var label := "第 %d 道" % mini(step + 1, 3)
	# R51: the 第N道 marker beside the pointer already names the seal; the
	# ordinal under the badge was a third plate in the same corner. Shown only
	# while the marker is hidden, at the first side clear of the HUD.
	var show_label := not compact and (CLARITY.r50_layout or not (is_instance_valid(marker_label) and marker_label.visible))
	# R94.1（體驗試玩手 024、063：「第3道・4公」「7」被「抽卡」蓋住）：箭頭旁的字（距離，或「第 N 道・N 公尺」）
	# 照實際字寬和字級挑上下左右一邊放，不壓任何按鈕與資訊框；原本只量「第 N 道」、距離固定畫在下面。
	var text := ("%d 公尺" % distance_meters()) if not show_label else "%s・%d 公尺" % [label, distance_meters()]
	var text_size := pointer_text_size()
	# R51: the badge and its arrow step off the HUD buttons and panels beside
	# them (it sat half under 陣形／技能 on a short desktop) and off a bloom ring.
	if not CLARITY.r50_layout:
		point = _pointer_off_blockers(point, view, text, text_size)
	var tip := point + direction * 30
	var layout_size := MobileTuning.ui_layout_size(size)
	pointer_layout = (get_viewport().get_canvas_transform() * get_global_transform() * point) / (size.x / maxf(1.0, layout_size.x))
	pointer_marks = {"point": point, "tip": tip, "direction": direction, "badge": required_formation(), "label": "", "label_at": point + Vector2(-50, 50), "align": HORIZONTAL_ALIGNMENT_CENTER, "distance": "%d 公尺" % distance_meters()}
	# R12: the off-screen pointer (badge, arrow, ordinal) keeps elite plates off
	# it; owned by this node, whose _draw clears its areas first.
	if is_inside_tree() and not compact:
		Enemy.reserve_label_area((get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(point + Vector2(-50, -40), Vector2(100, 96)), self)
		# R53: and every floating word keeps off it (花蕾斬開 covered it in R52).
		CLARITY.keep_clear(self, (get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(point - Vector2.ONE * POINTER_REACH, Vector2.ONE * POINTER_REACH * 2.0), "seal_pointer")
	if show_label:
		pointer_marks.label = label
	var spot := pointer_label_spot(point, text, text_size)
	pointer_marks.text = text
	pointer_marks.text_size = text_size
	pointer_marks.text_box = spot.box
	pointer_marks.label_at = spot.at
	pointer_marks.align = spot.align
	# 直拿時標記牌在旁邊（只畫距離）不佔位，標記牌照原本的規則找位置。
	# R94.2（橫 034：頭目名牌「荊棘狼王」和「40 公尺」疊在一起）：橫拿手機沒有地上的標記牌，只畫距離時也佔位，
	# 精英與頭目名牌會讓開。
	if is_inside_tree() and (show_label or compact):
		Enemy.reserve_label_area((get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(spot.box), self)

# R51: the pointer's ordinal goes below, right, left or above its badge, the
# first side whose text box is on screen and clear of every HUD box; else the
# side the HUD covers least. Local units.
# R94.1：box 照實際字寬與字級量（含距離）；at 是左對齊的基線起點。
const POINTER_LABEL_SIZE := 15
const POINTER_TEXT_GAP := 32.0
func pointer_label_spot(point: Vector2, label: String, text_size: int = POINTER_LABEL_SIZE) -> Dictionary:
	var w := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 10.0
	var h := ceilf(float(text_size) * 1.45)
	var boxes := [
		Rect2(point + Vector2(-w * 0.5, POINTER_TEXT_GAP), Vector2(w, h)),
		Rect2(point + Vector2(POINTER_TEXT_GAP, -h * 0.5), Vector2(w, h)),
		Rect2(point + Vector2(-POINTER_TEXT_GAP - w, -h * 0.5), Vector2(w, h)),
		Rect2(point + Vector2(-w * 0.5, -POINTER_TEXT_GAP - h), Vector2(w, h)),
	]
	var options := []
	for box in boxes:
		options.append({"box": box, "at": (box as Rect2).position + Vector2(5.0, float(text_size) * 1.1), "align": HORIZONTAL_ALIGNMENT_LEFT})
	if not is_inside_tree():
		return options[0]
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var screen_room := Rect2(Vector2.ZERO, get_viewport_rect().size)
	var hud := Enemy.hud_areas()
	# R51: and off the other words on the ground (a verdict, a plate)
	var words := Enemy.active_label_areas_except(self)
	var hud_weight := 10.0
	var best: Dictionary = options[0]
	var best_cover := INF
	for option in options:
		var screen: Rect2 = xf * Rect2(option.box)
		var cover := 0.0
		# R94.1：手機與平板上，按鈕和資訊框畫在字上面、會整個蓋掉字，比壓到地上的其他字嚴重得多（加重 10 倍）。
		for area in hud:
			cover += screen.intersection(area.grow(4.0)).get_area() * hud_weight
		for area in words:
			cover += screen.intersection(area.grow(4.0)).get_area()
		if not screen_room.encloses(screen):
			cover += screen.get_area()
		if cover < best_cover:
			best_cover = cover
			best = option
		if cover <= 0.0:
			break
	return best

# R51: pushes the pointer badge (radius 28 plus its arrow) out from under any
# HUD box or bloom ring, toward the middle of the view; local units.
const POINTER_REACH := 46.0
func _pointer_off_blockers(point: Vector2, view: Rect2, text: String = "", text_size: int = POINTER_LABEL_SIZE) -> Vector2:
	if not is_inside_tree():
		return point
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var to_local := xf.affine_inverse()
	var blockers := Enemy.hud_areas()
	for bloom in get_tree().get_nodes_in_group("moon_blooms"):
		if bloom is Node2D and not bool(bloom.get("done")):
			blockers.append(get_viewport().get_canvas_transform() * Rect2((bloom as Node2D).global_position - Vector2.ONE * BLOOM_RING_CLEAR, Vector2.ONE * BLOOM_RING_CLEAR * 2.0))
	# R52: nor on this seal's own verdict words (the badge covered 「楔形正確」).
	if verdict_bounds.has_area():
		blockers.append(verdict_bounds)
	var room := view.grow(-POINTER_REACH)
	for attempt in range(4):
		var badge: Rect2 = xf * Rect2(point - Vector2.ONE * POINTER_REACH, Vector2.ONE * POINTER_REACH * 2.0)
		var moved := false
		for area in blockers:
			var grown: Rect2 = area.grow(6.0)
			if not badge.intersects(grown):
				continue
			# the shorter way out, toward the middle of the screen
			var center: Vector2 = xf * view.get_center()
			var dx := (grown.end.x - badge.position.x) if center.x > grown.get_center().x else (grown.position.x - badge.end.x)
			var dy := (grown.end.y - badge.position.y) if center.y > grown.get_center().y else (grown.position.y - badge.end.y)
			var shift := Vector2(dx, 0.0) if absf(dx) <= absf(dy) else Vector2(0.0, dy)
			point = to_local * (xf * point + shift)
			point = Vector2(clampf(point.x, room.position.x, room.end.x), clampf(point.y, room.position.y, room.end.y))
			moved = true
			break
		if not moved:
			break
	# R94.1（體驗試玩手 063：右側「戰報／村莊／補給／抽卡」一整排上下相連，往上或往下推只會推到下一顆鈕底下）：
	# 推了 4 次徽章還壓在按鈕上、或旁邊的字四邊都會壓到按鈕，就從原位往外一圈一圈找最近、完全不壓任何按鈕與
	# 資訊框（這時連方向箭頭的長度一起算）、字也至少有一邊放得下的位置。只剩資訊框擦邊的照原本的位置，不另外搬。
	# 只在手機與平板（觸控版面，右側有一整排按鈕）；桌機照原本的推法。
	var buttons := _hud_button_px_rects()
	var touch_layout := MobileTuning.use_mobile_ui(MobileTuning.ui_layout_size(get_viewport_rect().size))
	if touch_layout and (_pointer_blocked(point, xf, buttons, POINTER_REACH) or (text != "" and _text_cover(point, text, text_size, buttons) > 0.0)):
		var start := point
		var found := false
		var reach := maxf(POINTER_REACH, 30.0 + 16.0 * pointer_text_scale())
		# 搬家時也不要搬到隊長、隊員身上（「第 N 道」標記牌會跟著停在箭頭旁邊，壓住角色）。
		var ring_blockers := blockers.duplicate()
		var px := get_viewport_rect().size.x / maxf(1.0, MobileTuning.ui_layout_size(get_viewport_rect().size).x)
		if is_instance_valid(GameManager.squad_manager):
			for member in GameManager.squad_manager.get_members():
				if is_instance_valid(member) and member is Node2D:
					var at_px: Vector2 = get_viewport().get_canvas_transform() * (member as Node2D).global_position
					ring_blockers.append(Rect2(at_px - Vector2(30.0, 60.0) * px, Vector2(60.0, 84.0) * px))
		# 第一輪什麼都不壓；找不到時第二輪只要求不壓按鈕（資訊框、角色擦邊可以）。
		for strict in [true, false]:
			for ring in range(1, 17):
				for i in range(16):
					var candidate := start + Vector2.RIGHT.rotated(TAU * float(i) / 16.0) * (16.0 * float(ring))
					candidate = Vector2(clampf(candidate.x, room.position.x, room.end.x), clampf(candidate.y, room.position.y, room.end.y))
					var badge_ok := not _pointer_blocked(candidate, xf, ring_blockers if strict else buttons, reach)
					if badge_ok and (text == "" or _text_cover(candidate, text, text_size, blockers if strict else buttons) <= 0.0):
						point = candidate
						found = true
						break
				if found:
					break
			if found:
				break
	return point

# 箭頭旁的字四個位置裡最少被 areas 蓋到的面積（畫面像素；出畫面算全蓋）。
func _text_cover(point: Vector2, text: String, text_size: int, areas: Array[Rect2]) -> float:
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var room := Rect2(Vector2.ZERO, get_viewport_rect().size)
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + 10.0
	var h := ceilf(float(text_size) * 1.45)
	var best := INF
	for box in [Rect2(point + Vector2(-w * 0.5, POINTER_TEXT_GAP), Vector2(w, h)), Rect2(point + Vector2(POINTER_TEXT_GAP, -h * 0.5), Vector2(w, h)), Rect2(point + Vector2(-POINTER_TEXT_GAP - w, -h * 0.5), Vector2(w, h)), Rect2(point + Vector2(-w * 0.5, -POINTER_TEXT_GAP - h), Vector2(w, h))]:
		var screen: Rect2 = xf * (box as Rect2)
		var cover := 0.0 if room.encloses(screen) else screen.get_area()
		for area in areas:
			cover += screen.intersection(area.grow(4.0)).get_area()
		best = minf(best, cover)
	return best

# 畫面上看得到的 HUD 按鈕（畫面像素）。
func _hud_button_px_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if _hud_buttons.is_empty():
		_hud_rects()
	for button in _hud_buttons:
		if is_instance_valid(button) and button.is_visible_in_tree():
			rects.append(button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size))
	return rects

# 徽章（reach：半徑，含方向箭頭時要算長一點）壓到任何擋住的範圍。
func _pointer_blocked(point: Vector2, xf: Transform2D, blockers: Array[Rect2], reach: float) -> bool:
	var badge: Rect2 = xf * Rect2(point - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
	for area in blockers:
		if badge.intersects(area.grow(6.0)):
			return true
	return false

func _mark_inside_screen(local_point: Vector2) -> bool:
	if not is_inside_tree():
		return true
	var screen: Vector2 = get_viewport().get_canvas_transform() * get_global_transform() * local_point
	var view := get_viewport().get_visible_rect().size
	var margin := 36.0
	return screen.x >= margin and screen.y >= margin and screen.x <= view.x - margin and screen.y <= view.y - margin

# R54: the pointer's arrow stays inside the screen, in this node's local units.
func _clamp_pointer_tip(local_tip: Vector2) -> Vector2:
	if not is_inside_tree():
		return local_tip
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var view := get_viewport().get_visible_rect().size
	var margin := 36.0
	var screen: Vector2 = xf * local_tip
	var clamped := Vector2(clampf(screen.x, margin, maxf(margin, view.x - margin)), clampf(screen.y, margin, maxf(margin, view.y - margin)))
	return xf.affine_inverse() * clamped

# Runs on the text layer: the edge pointer laid out by _draw, over the units.
func _draw_pointer_marks() -> void:
	if pointer_marks.is_empty() or guides_wait:
		return
	var point: Vector2 = pointer_marks.point
	var tip: Vector2 = pointer_marks.tip
	var direction: Vector2 = pointer_marks.direction
	var texture: Texture2D = BADGES.get(str(pointer_marks.badge), BADGES.wedge)
	# R94：帶領步驟不看陣形，徽章改用封隙圖示（楔形徽章像向上的箭頭，封隙在下方時會看錯方向）。
	if guide_active():
		texture = SEAL_EMBLEM
	text_layer.draw_texture_rect(texture, Rect2(point - Vector2.ONE * 28.0, Vector2.ONE * 56.0), false)
	var tip_draw := _clamp_pointer_tip(tip)
	# R94：手機上世界座標縮小約 0.67 倍，方向箭頭與距離字照比例放大，畫面上至少 12px。
	var grow := pointer_text_scale()
	text_layer.draw_colored_polygon(PackedVector2Array([tip_draw + direction * 14 * grow, tip_draw + direction.orthogonal() * 9 * grow, tip_draw - direction.orthogonal() * 9 * grow]), Color("7fd4ff"))
	# R94：箭頭旁寫距離（例如「12 公尺」），玩家知道要走多遠。
	# R94.1：字放在 _draw_offscreen_pointer 挑好的那一邊（text_box），照實際字寬畫，字級畫面上至少 12px。
	var text := str(pointer_marks.get("text", ""))
	if text == "":
		return
	var text_size := int(pointer_marks.get("text_size", POINTER_LABEL_SIZE))
	var at: Vector2 = pointer_marks.label_at
	text_layer.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 6, Color("08121f", 0.9))
	text_layer.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color("ffdcac") if str(pointer_marks.label) != "" else Color("bff0ff"))

# 箭頭旁的字級（本身的座標）：手機上世界座標縮小，照比例放大，畫面上至少 12px。
func pointer_text_size() -> int:
	return maxi(POINTER_LABEL_SIZE, ceili(13.0 * pointer_text_scale()))

# 世界座標 1 單位在畫面上（版面單位）有多大的倒數，至少 1：手機約 1.5。
func pointer_text_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var size := get_viewport_rect().size
	var px := size.x / maxf(1.0, MobileTuning.ui_layout_size(size).x)
	var unit := (get_viewport().get_canvas_transform() * get_global_transform()).x.length() / maxf(0.001, px)
	return clampf(1.0 / maxf(0.001, unit), 1.0, 2.2)

# Runs on text_layer's draw signal: drawn after the seal and pressure children.
func _draw_text_layer() -> void:
	Enemy.clear_label_areas(text_layer)
	CLARITY.begin_covers(text_layer)
	verdict_bounds = Rect2()
	if not is_instance_valid(GameManager.player):
		return
	if not completed:
		_draw_verdict()
		_draw_switch_card()
		_draw_pointer_marks()
	# Drawn last so the next seal's marker never covers the success line.
	_draw_seal_flash()
	_prune_crossing_marker_link()

# R52: the count on the seal itself, the same number as the top bar: three
# pips (the captain and two members, SEAL_NEED), the people on the seal and
# the standing seconds. The seconds only run between attacks.
func seal_plate_text() -> String:
	# R94：帶領步驟只要隊長站上去 2 秒（不看陣形、不需隊友）。
	if guide_active():
		return "站上去 %d 秒" % maxi(1, ceili(GUIDE_HOLD - guide_hold))
	var held: String = GameManager.squad_manager.get_formation_id() if is_instance_valid(GameManager.squad_manager) else ""
	var kind: String = pressure.kind if is_instance_valid(pressure) else "front"
	if not GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node, kind, held):
		return "%d 人・要換陣" % on_seal
	if seal_counting() and is_instance_valid(pressure) and pressure.started and pressure.phase in ["warning", "active"]:
		# R94.2：白話（原本「攻勢後計時」）。
		return "%d 人・打完這波再計時" % on_seal
	if hold > 0.0:
		return "%d 人・再站 %d 秒" % [on_seal, seal_seconds_left()]
	return "%d 人・站滿 %d 秒" % [on_seal, seal_seconds_left()]

# Same text size as the verdict lines, so it reads on a phone too.
const SEAL_PLATE_SIZE := 20
const SEAL_PIP_STEP := 16.0
var seal_plate_bounds := Rect2()

# Screen rects of the wave's answer badges, caption and pace tags (drawn by
# the pressure on its tag layer from these records).
func _answer_mark_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not is_instance_valid(pressure) or not pressure.is_inside_tree():
		return rects
	var xf := get_viewport().get_canvas_transform() * pressure.get_global_transform()
	for mark in pressure.answer_marks:
		if str(mark[0]) == "texture":
			rects.append(xf * (mark[2] as Rect2))
		elif str(mark[0]) == "caption":
			rects.append(xf * (mark[1] as Rect2))
	for row in pressure.pace_tags:
		rects.append(xf * (row[0] as Rect2))
	return rects

# R53: the 人數牌 lies on its own layer above every world mark (monsters,
# arrows, red rings, halos, damage words), so nothing on the field can cover
# its pips, count or seconds. Because it is on top it must not cover a member:
# it takes the first spot around the seal that is clear of the members'
# bodies, the HUD (the joystick ring too), the other words and plates and the
# wave's answer badges, nearest first, keeping last frame's spot while it stays
# clear. A spot away from the seal gets a leader line (on the ground) to the
# seal's rim. Its area is kept clear of every floating word (keep_clear).
const PLATE_Z := 2000
const PLATE_RINGS := [0.0, 40.0, 90.0, 150.0, 220.0]
const PLATE_DIRECTIONS := 16
const PLATE_LINK_GAP := 26.0
var plate_layer: Node2D
var plate_box := Rect2()
var plate_link := PackedVector2Array()
var plate_offset := Vector2.INF
# Viewport px of the plate's area that a member, the HUD or other words share
# (0 when a clear spot was found), for the probe and the R53 test.
var plate_cover := 0.0

func _plate_options(size: Vector2) -> Array[Vector2]:
	var edge := CAPTAIN_RADIUS
	var options: Array[Vector2] = [anchor + Vector2(edge + 12.0, -size.y * 0.5), anchor + Vector2(-edge - 12.0 - size.x, -size.y * 0.5), anchor + Vector2(-size.x * 0.5, edge + 20.0), anchor + Vector2(-size.x * 0.5, -edge - 22.0 - size.y)]
	for ring in PLATE_RINGS:
		if float(ring) <= 0.0:
			continue
		for k in range(PLATE_DIRECTIONS):
			var dir := Vector2.from_angle(TAU * float(k) / float(PLATE_DIRECTIONS))
			# the plate's centre sits so its nearest side is `ring` past the rim
			var reach := edge + 12.0 + float(ring) + absf(dir.x) * size.x * 0.5 + absf(dir.y) * size.y * 0.5
			options.append(anchor + dir * reach - size * 0.5)
	return options

func _plate_cost(tried: Rect2, xf: Transform2D, room: Rect2, blockers: Array[Rect2], seal_area: Rect2, adjacent: bool) -> float:
	var on_screen: Rect2 = xf * tried
	var cover := on_screen.get_area() - on_screen.intersection(room).get_area()
	for area in blockers:
		cover += on_screen.intersection(area).get_area()
	# a spot away from the seal keeps off the seal's own frame
	if not adjacent:
		cover += on_screen.intersection(seal_area).get_area()
	# nor across the 第N道 marker's line to this seal (laid out this frame)
	if marker_link.size() == 2 and segment_hits_rect(marker_link[0], marker_link[1].move_toward(marker_link[0], 40.0), on_screen.grow(2.0)):
		cover += on_screen.get_area()
	return cover

func _draw_seal_count() -> void:
	seal_plate_bounds = Rect2()
	plate_box = Rect2()
	plate_link = PackedVector2Array()
	plate_cover = 0.0
	if is_instance_valid(plate_layer):
		Enemy.clear_label_areas(plate_layer)
		plate_layer.queue_redraw()
	# A seal off screen or under the controls is shown by the edge pointer and
	# the marker or top bar, which carry the same count.
	if not is_open() or not is_inside_tree() or pointer_needed():
		plate_offset = Vector2.INF
		return
	var text := seal_plate_text()
	var text_width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SEAL_PLATE_SIZE).x
	var size := Vector2(float(plate_pips()) * SEAL_PIP_STEP + text_width + 22.0, 34.0)
	var xf := get_viewport().get_canvas_transform() * get_global_transform()
	var view := get_viewport_rect().size
	var unit := view.x / maxf(1.0, MobileTuning.ui_layout_size(view).x)
	var room := Rect2(Vector2.ZERO, view).grow(-8.0 * unit)
	var blockers: Array[Rect2] = []
	for body in CLARITY.body_screen_rects(self):
		blockers.append((body as Rect2).grow(4.0 * unit))
	for area in Enemy.hud_areas():
		blockers.append(area.grow(6.0 * unit))
	# Words already placed (the verdict, the 第N道 marker, plates), the enemy
	# name plates and the wave's answer badges and 楔快／圓慢 tags.
	for area in Enemy.active_label_areas_except(plate_layer):
		blockers.append(area.grow(4.0 * unit))
	for area in CLARITY.name_plate_rects(self):
		blockers.append(area.grow(4.0 * unit))
	for area in _answer_mark_rects():
		blockers.append(area.grow(4.0 * unit))
	var seal_area: Rect2 = xf * Rect2(anchor - Vector2.ONE * (CAPTAIN_RADIUS + 12.0), Vector2.ONE * (CAPTAIN_RADIUS + 12.0) * 2.0)
	var options := _plate_options(size)
	var box := Rect2(options[0], size)
	var least := INF
	# last frame's spot first while it stays clear, so the plate does not hop
	if plate_offset.is_finite():
		var kept := Rect2(anchor + plate_offset, size)
		if _plate_cost(kept, xf, room, blockers, seal_area, false) <= 0.0:
			box = kept
			least = 0.0
	if least > 0.0:
		for i in range(options.size()):
			var tried := Rect2(options[i], size)
			var cover := _plate_cost(tried, xf, room, blockers, seal_area, i < 4)
			if cover < least:
				least = cover
				box = tried
			if cover <= 0.0:
				break
	plate_offset = box.position - anchor
	plate_cover = least
	plate_box = box
	seal_plate_bounds = xf * box
	# a plate off to the side points back at the seal's rim
	var near := Vector2(clampf(anchor.x, box.position.x, box.end.x), clampf(anchor.y, box.position.y, box.end.y))
	if near.distance_to(anchor) > CAPTAIN_RADIUS + 12.0 + PLATE_LINK_GAP:
		plate_link = PackedVector2Array([near, anchor + anchor.direction_to(near) * (CAPTAIN_RADIUS + 9.0)])
		draw_line(plate_link[0], plate_link[1], Color("08121f", 0.8), 5.0, true)
		draw_line(plate_link[0], plate_link[1], Color("ffdcac", 0.95), 2.0, true)
		draw_circle(plate_link[1], 4.0, Color("ffdcac"))
		CLARITY.rec_line(self, plate_link, 5.0, "seal")
	# The plate holds its spot: elite plates and damage numbers step off it,
	# every floating word keeps clear of it.
	Enemy.reserve_label_area(seal_plate_bounds, plate_layer)
	CLARITY.keep_clear(self, seal_plate_bounds, "seal_plate")
	refit_numbers([seal_plate_bounds])

# R53: damage numbers placed earlier this frame step off a mark that was laid
# out after them (the 人數牌 taking a new spot, the 第N道 marker following the
# camera) before the frame is drawn, instead of on their next frame.
func refit_numbers(marks: Array) -> void:
	if CLARITY.r50_layout or not is_inside_tree():
		return
	for number in EntityFactory.active_damage_numbers:
		if not is_instance_valid(number) or not number.is_inside_tree() or not bool(number.get("is_active")):
			continue
		var label = number.get("value_label")
		if not (label is Label) or not (label as Label).visible:
			continue
		var words: Rect2 = number.backing_screen_rect()
		for mark in marks:
			if (mark as Rect2).has_area() and words.intersects((mark as Rect2).grow(CLARITY.TEXT_BODY_GAP)):
				number._update_hud_visibility()
				break

# R94：人數牌的圓點：帶領步驟只要隊長一個人。
func plate_pips() -> int:
	return 1 if guide_active() else SEAL_NEED

func _draw_plate_layer() -> void:
	CLARITY.begin_covers(plate_layer)
	if not plate_box.has_area() or completed:
		return
	var box := plate_box
	var text := seal_plate_text()
	var pips := plate_pips()
	var full := on_seal >= pips if not guide_active() else guide_on_seal()
	var ink := Color("bdf5a8") if full else Color("ffdcac")
	# opaque: no floor, monster or flash shows through the count
	plate_layer.draw_rect(box, Color(0.03, 0.05, 0.09, 1.0), true)
	plate_layer.draw_rect(box, ink, false, 2.0, true)
	for i in range(pips):
		var pip := box.position + Vector2(14.0 + float(i) * SEAL_PIP_STEP, box.size.y * 0.5)
		if i < (1 if full and guide_active() else on_seal):
			plate_layer.draw_circle(pip, 6.0, ink)
		else:
			plate_layer.draw_arc(pip, 5.5, 0.0, TAU, 16, ink, 2.0, true)
	plate_layer.draw_string(FONT, box.position + Vector2(float(pips) * SEAL_PIP_STEP + 14.0, 24.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, SEAL_PLATE_SIZE, ink)
	CLARITY.rec_rect(plate_layer, box, "seal_plate")

func _draw_switch_card() -> void:
	if switch_card_time >= SWITCH_CARD_SECONDS or switch_card_text == "" or not is_instance_valid(GameManager.player):
		return
	if BattleLayout.compact_battle(get_viewport_rect().size):
		return
	var fade := CLARITY.word_alpha(SWITCH_CARD_SECONDS - switch_card_time)
	var lift := 12.0 * minf(1.0, switch_card_time / 0.3)
	var head := to_local(GameManager.player.global_position)
	# The draw width follows the text, so the card is never cut short.
	var width: float = FONT.get_string_size(switch_card_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var span := width + 16.0
	var at := _keep_on_screen(head + Vector2(-span / 2, -104 - lift), span)
	var box := Rect2(at + Vector2(span / 2 - width / 2 - 12, -22), Vector2(width + 24, 30))
	# R51: the card rises past a member standing ahead of the captain instead
	# of lying across that member's body.
	if not CLARITY.r50_layout and is_inside_tree():
		var xf := get_viewport().get_canvas_transform() * get_global_transform()
		var bodies := CLARITY.body_screen_rects(self)
		for rise in range(3):
			if not CLARITY.hits_bodies(xf * box, bodies):
				break
			at = _keep_on_screen(at + Vector2(0, -46), span)
			box = Rect2(at + Vector2(span / 2 - width / 2 - 12, -22), Vector2(width + 24, 30))
	var card_off := _off_bodies(box)
	if not card_off.is_finite():
		return
	at += card_off
	box.position += card_off
	_reserve_for_plates(box)
	CLARITY.note_word(text_layer, (get_viewport().get_canvas_transform() * get_global_transform()) * box, "switch_card")
	CLARITY.rec_rect(text_layer, box, "text")
	text_layer.draw_rect(box, Color(0.02, 0.07, 0.05, fade), true)
	text_layer.draw_rect(box, Color(0.56, 0.94, 0.64, 0.9 * fade), false, 2, true)
	text_layer.draw_string_outline(FONT, at, switch_card_text, HORIZONTAL_ALIGNMENT_CENTER, span, 18, 6, Color(0.02, 0.04, 0.03, 0.9 * fade))
	text_layer.draw_string(FONT, at, switch_card_text, HORIZONTAL_ALIGNMENT_CENTER, span, 18, Color(0.82, 1.0, 0.84, fade))

func _draw_verdict() -> void:
	var edge := CAPTAIN_RADIUS
	if is_instance_valid(pressure) and pressure.result_age < 2.4 and not pressure.last_result.is_empty() and seal_flash_time >= SEAL_FLASH_SECONDS:
		var verdict := result_text(pressure.last_result)
		# R53: opaque words and plates, gone over the last WORD_EXIT_SECONDS
		# (R52 faded over 0.5 s on a 0.84／0.66 plate; 19 caught it half-read).
		var fade := CLARITY.word_alpha(2.4 - pressure.result_age)
		var lift := 14.0 * minf(1.0, pressure.result_age / 0.4)
		var at := anchor + (Vector2(-140, edge + 44 - lift) if _label_below(anchor) else Vector2(-140, -edge - 34 - lift))
		at = _keep_on_screen(at, 280.0)
		var text_width: float = FONT.get_string_size(verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		var consequence := consequence_text(pressure.last_result)
		var sub_width: float = FONT.get_string_size(consequence,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		var compact := BattleLayout.compact_battle(get_viewport_rect().size)
		at = _verdict_off_hud(at, (text_width if compact else maxf(text_width, sub_width)) + 20.0)
		if not at.is_finite():
			return
		var width := (text_width if compact else maxf(text_width, sub_width)) + 20.0
		# R55: the second line sits 52 px down, so the reserved box covers both plates.
		var box := Rect2(at + Vector2(140.0 - width * 0.5, -22), Vector2(width, 30.0 if compact else 88.0))
		# R52: the verdict (both lines) steps off the members standing on the seal.
		var verdict_off := _off_bodies(box)
		if not verdict_off.is_finite():
			return
		at += verdict_off
		box.position += verdict_off
		verdict_bounds = get_viewport().get_canvas_transform() * get_global_transform() * box
		_reserve_for_plates(box)
		CLARITY.note_word(text_layer, verdict_bounds, "seal_verdict")
		CLARITY.rec_rect(text_layer, box, "text")
		text_layer.draw_rect(Rect2(at+Vector2(140-text_width/2-10,-22),Vector2(text_width+20,30)),Color(0.03,0.05,0.09,fade),true)
		text_layer.draw_string_outline(FONT,at,verdict,HORIZONTAL_ALIGNMENT_CENTER,280,20,7,Color(0.03,0.05,0.09,0.9*fade))
		text_layer.draw_string(FONT,at,verdict,HORIZONTAL_ALIGNMENT_CENTER,280,20,Color(verdict_color(pressure.last_result),fade))
		# Second line: what this verdict means for the seal under the same rule.
		if compact:
			return
		# First plate ends at y=8; this plate starts at y=35, so the outlines do not meet.
		var sub_at := at + Vector2(0, 52)
		text_layer.draw_rect(Rect2(sub_at+Vector2(140-sub_width/2-8,-17),Vector2(sub_width+16,23)),Color(0.03,0.05,0.09,fade),true)
		text_layer.draw_string_outline(FONT,sub_at,consequence,HORIZONTAL_ALIGNMENT_CENTER,280,16,6,Color(0.03,0.05,0.09,0.9*fade))
		text_layer.draw_string(FONT,sub_at,consequence,HORIZONTAL_ALIGNMENT_CENTER,280,16,Color(Color("e8f7d8") if bool(pressure.last_result.correct) else Color("ffd0a0"),fade))

# R21: formation synergy reads on the squad itself. When it switches on, gold
# links run from the captain to each member and their foot rings flare for
# SYNERGY_PULSE_SECONDS; while it lasts the foot rings stay on at low light.
func _draw_synergy() -> void:
	if not synergy_active or not is_instance_valid(GameManager.squad_manager) or not is_instance_valid(GameManager.player):
		return
	var pulse := clampf(1.0 - synergy_pulse_time / SYNERGY_PULSE_SECONDS, 0.0, 1.0)
	var gold := Color("ffd98a")
	var captain_at := to_local(GameManager.player.global_position)
	for member in GameManager.squad_manager.get_members():
		if not is_instance_valid(member) or member == GameManager.player or not member.is_alive:
			continue
		var at := to_local(member.global_position)
		if pulse > 0.0:
			draw_line(captain_at, at, Color("101b30", 0.6 * pulse), 7.0, true)
			draw_line(captain_at, at, Color(gold, 0.9 * pulse), 3.0, true)
			if pulse >= 0.5:
				CLARITY.rec_line(self, PackedVector2Array([captain_at, at]), 7.0, "guide")
		draw_arc(at + Vector2(0, 10), 20.0 + 10.0 * pulse, 0.0, TAU, 28, Color(gold, 0.35 + 0.6 * pulse), 2.0 + 3.0 * pulse, true)
		CLARITY.rec_ring(self, at + Vector2(0, 10), 20.0 + 10.0 * pulse, 2.0 + 3.0 * pulse, "guide")

static func seal_flash_color(slow: bool) -> Color:
	return Color("7fe3ff") if slow else Color("ffd98a")

# The seal flash's growing diamond and emblem, on `canvas`.
func _draw_seal_flash_shape(canvas: CanvasItem, gold: Color, fade: float) -> void:
	var grow := 1.0 + 1.1 * smoothstep(0.0, 0.7, seal_flash_time)
	var edge := CAPTAIN_RADIUS * grow
	var ring := PackedVector2Array([seal_flash_at+Vector2(0,-edge),seal_flash_at+Vector2(edge,0),seal_flash_at+Vector2(0,edge),seal_flash_at+Vector2(-edge,0),seal_flash_at+Vector2(0,-edge)])
	canvas.draw_polyline(ring,Color("08121f",0.8*fade),9,true)
	canvas.draw_polyline(ring,Color(gold,fade),4,true)
	var emblem := CAPTAIN_RADIUS * (0.9 + 0.25 * smoothstep(0.0, 0.5, seal_flash_time))
	canvas.draw_texture_rect(SEAL_EMBLEM, Rect2(seal_flash_at - Vector2.ONE * emblem, Vector2.ONE * emblem * 2.0), false, Color(1, 1, 1, fade))
	if fade >= 0.5:
		CLARITY.rec_disc(canvas, seal_flash_at, emblem * 0.9, "seal")
	CLARITY.rec_line(canvas, ring, 9.0, "seal")

func _draw_seal_flash() -> void:
	if seal_flash_time >= SEAL_FLASH_SECONDS or seal_flash_text == "":
		return
	var gold := seal_flash_color(seal_flash_slow)
	var fade := minf(clampf((SEAL_FLASH_SECONDS - seal_flash_time) / 0.6, 0.0, 1.0), SEAL_FLASH_MAX_ALPHA)
	# R19: a wave that runs out from the seal over the first 0.6 s.
	if seal_flash_time < 0.6:
		var wave := smoothstep(0.0, 0.6, seal_flash_time)
		text_layer.draw_arc(seal_flash_at, CAPTAIN_RADIUS * (1.0 + 2.2 * wave), 0.0, TAU, 48, Color(gold, 0.85 * (1.0 - wave)), 6.0 * (1.0 - wave) + 2.0, true)
	# R51: the growing diamond and the emblem lie on the ground with the seal
	# (drawn by _draw under the units); with the R50 layout they stay here.
	if CLARITY.r50_layout:
		_draw_seal_flash_shape(text_layer, gold, fade)
	var rise := 10.0 * minf(1.0, seal_flash_time / 0.4)
	var at := seal_flash_at + (Vector2(-230, CAPTAIN_RADIUS + 70 - rise) if _label_below(seal_flash_at) else Vector2(-230, -CAPTAIN_RADIUS - 52 - rise))
	var width: float = FONT.get_string_size(seal_flash_text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	# R51: the banner rises or drops one row at a time past members' bodies.
	if not CLARITY.r50_layout and is_inside_tree():
		var banner_xf := get_viewport().get_canvas_transform() * get_global_transform()
		var squad_bodies := CLARITY.body_screen_rects(self)
		for lift in [0.0, -46.0, 46.0, -92.0, 92.0]:
			var tried_at: Vector2 = at + Vector2(0.0, float(lift))
			if not CLARITY.hits_bodies(banner_xf * Rect2(tried_at+Vector2(230-width/2-12,-25),Vector2(width+24,34)), squad_bodies):
				at = tried_at
				break
		var banner_off := _off_bodies(Rect2(at+Vector2(230-width/2-12,-25),Vector2(width+24,34)))
		if not banner_off.is_finite():
			return
		at += banner_off
	_reserve_for_plates(Rect2(at+Vector2(230-width/2-12,-25),Vector2(width+24,34)))
	CLARITY.rec_rect(text_layer, Rect2(at+Vector2(230-width/2-12,-25),Vector2(width+24,34)), "text")
	CLARITY.note_word(text_layer, (get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(at+Vector2(230-width/2-12,-25),Vector2(width+24,34)), "seal_banner")
	# R53: the banner's words and plate are opaque (the flash shape keeps its cap).
	fade = fade if CLARITY.r50_layout else CLARITY.word_alpha(SEAL_FLASH_SECONDS - seal_flash_time)
	text_layer.draw_rect(Rect2(at+Vector2(230-width/2-12,-25),Vector2(width+24,34)),Color(0.05,0.04,0.02,fade),true)
	text_layer.draw_rect(Rect2(at+Vector2(230-width/2-12,-25),Vector2(width+24,34)),Color(gold,0.9*fade),false,2,true)
	text_layer.draw_string_outline(FONT,at,seal_flash_text,HORIZONTAL_ALIGNMENT_CENTER,460,22,7,Color(0.03,0.03,0.02,0.9*fade))
	text_layer.draw_string(FONT,at,seal_flash_text,HORIZONTAL_ALIGNMENT_CENTER,460,22,Color(gold,fade))
	# R35: the member who held this seal longest, named on a green line that
	# hangs under the banner, so nothing else can cover it.
	if BattleLayout.compact_battle(get_viewport_rect().size):
		return
	if member_callout != "" and member_callout_time < SEAL_FLASH_SECONDS:
		var w_c := FONT.get_string_size(member_callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var box_c := Rect2(at + Vector2(230 - w_c / 2 - 10, 13), Vector2(w_c + 20, 28))
		# R36: if the line under the banner would cover answer badges or another
		# plate, it goes above the banner instead.
		if _covers_other_text(box_c):
			box_c.position.y = at.y - 25 - 32
		var callout_off := _off_bodies(box_c)
		if not callout_off.is_finite():
			return
		box_c.position += callout_off
		_reserve_for_plates(box_c)
		CLARITY.note_word(text_layer, (get_viewport().get_canvas_transform() * get_global_transform()) * box_c, "member_callout")
		CLARITY.rec_rect(text_layer, box_c, "text")
		text_layer.draw_rect(box_c, Color(0.03, 0.06, 0.05, fade), true)
		text_layer.draw_rect(box_c, Color(0.56, 0.94, 0.64, fade), false, 2.0, true)
		text_layer.draw_string(FONT, box_c.position + Vector2(10, 20), member_callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 1.0, 0.92, fade))

func _draw() -> void:
	Enemy.clear_label_areas(self)
	CLARITY.begin_covers(self)
	CLARITY.keep_clear_begin(self)
	pointer_marks = {}
	if completed:
		# the last seal is closed: its 人數牌 and the space it held are gone
		plate_box = Rect2()
		seal_plate_bounds = Rect2()
		if is_instance_valid(plate_layer):
			Enemy.clear_label_areas(plate_layer)
	guides_wait = LINES.walk_target_up(self)
	if not is_instance_valid(GameManager.player):
		return
	if not CLARITY.r50_layout and seal_flash_time < SEAL_FLASH_SECONDS and seal_flash_text != "":
		_draw_seal_flash_shape(self, seal_flash_color(seal_flash_slow), minf(clampf((SEAL_FLASH_SECONDS - seal_flash_time) / 0.6, 0.0, 1.0), SEAL_FLASH_MAX_ALPHA))
	if completed:
		return
	_draw_marker_link()
	_draw_synergy()
	var color: Color = COLORS[step]
	# Four etched corners: task marker, never a defensive circle.
	var edge := CAPTAIN_RADIUS
	var diamond := PackedVector2Array([anchor+Vector2(0,-edge),anchor+Vector2(edge,0),anchor+Vector2(0,edge),anchor+Vector2(-edge,0),anchor+Vector2(0,-edge)])
	var stage_tint := seal_stage_tint(step)
	var stage_edge := seal_stage_edge(step)
	# R51: the seal frame counts as the "seal" layer at the squad; when the
	# attack lanes and the guide are there too, the lowest layer yields.
	if is_inside_tree():
		CLARITY.note_center_layer("seal", (get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(anchor - Vector2.ONE * (edge + 12.0), Vector2.ONE * (edge + 12.0) * 2.0), self)
	var seal_strength := CLARITY.layer_strength("seal")
	var guide_strength := CLARITY.layer_strength("guide")
	draw_colored_polygon(PackedVector2Array([anchor+Vector2(0,-edge),anchor+Vector2(edge,0),anchor+Vector2(0,edge),anchor+Vector2(-edge,0)]),Color(stage_tint, (seal_ground_fill_alpha() if is_open() else 0.08) * seal_strength))
	draw_polyline(diamond,Color("08121f",0.55),6,true)
	draw_polyline(diamond,stage_edge if is_open() else Color("758495"),2.4,true)
	CLARITY.rec_line(self, diamond, 6.0, "seal")
	for ring_index in range(clampi(step,0,2)):
		var inset := float(ring_index + 1) * 13.0
		var inner := PackedVector2Array([anchor+Vector2(0,-edge+inset),anchor+Vector2(edge-inset,0),anchor+Vector2(0,edge-inset),anchor+Vector2(-edge+inset,0),anchor+Vector2(0,-edge+inset)])
		draw_polyline(inner,Color(stage_edge,0.55 * seal_strength),1.6,true)
	for i in range(4):
		var point := anchor+Vector2.from_angle(i*PI/2)*edge
		draw_circle(point,4,color)
	for mark in range(seal_stage_mark_count(step)):
		var mark_at := anchor + Vector2((float(mark) - float(seal_stage_mark_count(step) - 1) * 0.5) * 22.0, edge * 0.52)
		draw_texture_rect(SEAL_STAGE_MARK, Rect2(mark_at - Vector2(9, 9), Vector2(18, 18)), false, Color(stage_edge, 0.95))
		draw_polyline(PackedVector2Array([mark_at + Vector2(0, -7), mark_at + Vector2(7, 0), mark_at + Vector2(0, 7), mark_at + Vector2(-7, 0), mark_at + Vector2(0, -7)]), Color("08121f", 0.85), 1.5, true)
		CLARITY.rec_disc(self, mark_at, 8.0, "seal")
	if guide_hold > 0.0 and guide_active():
		draw_line(anchor+Vector2(-44,66),anchor+Vector2(44,66),Color("253446"),5,true)
		draw_line(anchor+Vector2(-44,66),anchor+Vector2(-44+88*minf(1.0, guide_hold/GUIDE_HOLD),66),Color.WHITE,5,true)
	if hold > 0:
		draw_line(anchor+Vector2(-44,66),anchor+Vector2(44,66),Color("253446"),5,true)
		draw_line(anchor+Vector2(-44,66),anchor+Vector2(-44+88*hold/HOLD_SECONDS,66),Color.WHITE,5,true)
		CLARITY.rec_line(self, PackedVector2Array([anchor+Vector2(-44,66),anchor+Vector2(44,66)]), 5.0, "seal")
	var squad: Node = GameManager.squad_manager
	var selected: String = squad.get_formation_id() if is_instance_valid(squad) else "wedge"
	var needed := required_formation()
	var matches: bool = guide_mode() or (is_instance_valid(pressure) and GameManager.STARTING_BUILD.accepts(GameManager.active_starting_node,pressure.kind,selected))
	# The anchor shows which real formation this seal accepts; the rim turns
	# green or red from the same accepts() check that gates seal progress.
	_draw_badge(anchor,needed,30.0)
	CLARITY.rec_disc(self, anchor, 30.0, "seal")
	# R12: the seal's own badge and rim stay readable; plates move off them.
	if is_inside_tree():
		Enemy.reserve_plate_area((get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(anchor - Vector2(SEAL_BADGE_CLEAR, SEAL_BADGE_CLEAR), Vector2(SEAL_BADGE_CLEAR, SEAL_BADGE_CLEAR) * 2.0), self)
	var guide_area := Rect2()
	if is_open():
		draw_arc(anchor,edge+9,0,TAU,48,Color("08121f",0.8),6,true)
		draw_arc(anchor,edge+9,0,TAU,48,Color("8ff0a4") if matches else Color("ff7a8a"),3,true)
		CLARITY.rec_ring(self, anchor, edge + 9.0, 6.0, "seal")
		if is_instance_valid(squad) and matches and not guide_mode() and GameManager.player.global_position.distance_to(anchor) <= 160:
			for member in squad.get_members():
				if not is_instance_valid(member) or member == GameManager.player or not member.is_alive:
					continue
				var slot: Vector2 = squad.get_formation_world_position(member.formation_index)
				var in_slot: bool = member.global_position.distance_to(slot) <= FOLLOWER_TOLERANCE
				guide_area = _grow_area(guide_area, Rect2(slot + Vector2(-16, -2), Vector2(32, 32)))
				# R51: a member already standing in its slot needs no ring once
				# the guide yields to the seal and the attack lanes.
				if in_slot and guide_strength < 1.0:
					continue
				draw_arc(slot+Vector2(0,14),13,0,TAU,20,Color("08121f",0.75 * guide_strength),5,true)
				draw_arc(slot+Vector2(0,14),13,0,TAU,20,Color(COLORS[ORDER.find(selected)],(1.0 if in_slot else 0.45) * guide_strength),2.5,true)
				CLARITY.rec_ring(self, slot + Vector2(0, 14), 13.0, 5.0, "guide")
				if in_slot:
					draw_circle(slot+Vector2(0,14),5,COLORS[ORDER.find(selected)])
					CLARITY.rec_disc(self, slot + Vector2(0, 14), 5.0, "guide")
	# Foot rings always; guide lines only while the seal can be held, so a closed
	# seal never fans lines across the fight.
	if is_instance_valid(squad):
		for member in squad.get_members():
			if not is_instance_valid(member) or not member.is_alive:
				continue
			var foot: Vector2 = member.global_position + Vector2(0, 14)
			# R52: the lit foot ring marks exactly who the count includes.
			if counts_on_seal(member):
				guide_area = _grow_area(guide_area, Rect2(foot - Vector2(13, 13), Vector2(26, 26)))
				draw_circle(foot, 13.0, Color(stage_edge, 0.20 * guide_strength))
				draw_arc(foot, 13.0, 0, TAU, 24, Color(stage_edge, 0.9 * guide_strength), 2.0, true)
				CLARITY.rec_ring(self, foot, 13.0, 2.0, "guide")
			elif is_open() and member.global_position.distance_to(anchor) <= GUIDE_LINE_RANGE:
				var guide: PackedVector2Array = guide_line_points(member.global_position)
				if guide.size() == 2:
					guide_area = _grow_area(guide_area, Rect2(guide[0], Vector2.ZERO).expand(guide[1]))
					draw_line(guide[0], guide[1], Color("08121f", 0.65), 4.0, true)
					draw_line(guide[0], guide[1], Color(stage_edge, 0.55), 1.5, true)
					CLARITY.rec_line(self, guide, 4.0, "guide")
					var guide_dir: Vector2 = guide[0].direction_to(guide[1])
					# R54: an arrowhead cut by the screen edge reads as a stray guide.
					if _mark_inside_screen(guide[1]):
						draw_line(guide[1], guide[1] - guide_dir.rotated(0.6) * 11.0, Color(stage_edge, 0.95), 2.0, true)
						draw_line(guide[1], guide[1] - guide_dir.rotated(-0.6) * 11.0, Color(stage_edge, 0.95), 2.0, true)
						draw_set_transform(guide[1], guide_dir.angle(), Vector2(0.25, 0.25))
						draw_texture_rect(GUIDE_ARROW, Rect2(-12, -12, 24, 24), false, Color(stage_edge, 0.95))
						draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if guide_area.has_area() and is_inside_tree():
		CLARITY.note_center_layer("guide", (get_viewport().get_canvas_transform() * get_global_transform()) * guide_area, self)
	if wrong_timer > 0:
		draw_line(anchor-Vector2(23,23),anchor+Vector2(23,23),Color("ff637c"),5,true)
		draw_line(anchor+Vector2(23,-23),anchor+Vector2(-23,23),Color("ff637c"),5,true)
		CLARITY.rec_line(self, PackedVector2Array([anchor-Vector2(23,23),anchor+Vector2(23,23)]), 5.0, "seal")
		CLARITY.rec_line(self, PackedVector2Array([anchor+Vector2(23,-23),anchor+Vector2(-23,23)]), 5.0, "seal")
	var captain: Node2D = GameManager.player
	var direction := captain.global_position.direction_to(anchor)
	if captain.global_position.distance_to(anchor) > CAPTAIN_RADIUS and not guides_wait:
		# R52: drawn in the seal's own edge colour on a dark line. In the R51
		# review the formation-orange chevron beside the captain read as the
		# captain's travel arrow, so the wedge's tip looked like it pointed the
		# wrong way.
		var tip := captain.global_position + direction * 62
		for pass_index in range(2):
			var tone: Color = Color("08121f", 0.75) if pass_index == 0 else stage_edge
			var width := 6.0 if pass_index == 0 else 3.0
			draw_line(tip - direction * 18, tip, tone, width, true)
			draw_line(tip, tip - direction.rotated(0.65) * 12, tone, width, true)
			draw_line(tip, tip - direction.rotated(-0.65) * 12, tone, width, true)
		CLARITY.rec_line(self, PackedVector2Array([tip - direction * 18, tip]), 3.0, "seal")
	# R53: the seal's frame and rim stay clear of floating words.
	if is_open() and is_inside_tree():
		var seal_mark: Rect2 = (get_viewport().get_canvas_transform() * get_global_transform()) * Rect2(anchor - Vector2.ONE * (edge + 12.0), Vector2.ONE * (edge + 12.0) * 2.0)
		CLARITY.keep_clear(self, seal_mark, "seal")
		refit_numbers([seal_mark])
	if guide_active():
		_draw_guide(captain, stage_edge)
	_draw_seal_count()
	_draw_offscreen_pointer()

# R94：帶領步驟的地面箭頭（隊長到封隙一路的箭頭）與發光圈（脈動的金色光圈）。
func _draw_guide(captain: Node2D, edge_color: Color) -> void:
	var pulse := 0.5 + 0.5 * absf(sin(guide_time * 3.2))
	var glow := Color("ffd98a")
	draw_circle(anchor, GUIDE_RADIUS, Color(glow, 0.10 + 0.12 * pulse))
	draw_arc(anchor, GUIDE_RADIUS, 0, TAU, 56, Color("08121f", 0.7), 7.0, true)
	draw_arc(anchor, GUIDE_RADIUS, 0, TAU, 56, Color(glow, 0.65 + 0.35 * pulse), 4.0, true)
	draw_arc(anchor, GUIDE_RADIUS + 10.0 + 8.0 * pulse, 0, TAU, 56, Color(glow, 0.35 * (1.0 - pulse)), 3.0, true)
	CLARITY.rec_ring(self, anchor, GUIDE_RADIUS, 7.0, "seal")
	var from := captain.global_position
	var distance := from.distance_to(anchor) - GUIDE_RADIUS
	if distance <= 30.0:
		return
	var direction := from.direction_to(anchor)
	var shift := fmod(guide_time * 60.0, 44.0)
	var travelled := 46.0 + shift
	while travelled < distance and travelled < 46.0 + 44.0 * 9.0:
		var at := from + direction * travelled
		for pass_index in range(2):
			var tone: Color = Color("08121f", 0.8) if pass_index == 0 else Color(glow, 0.95)
			var width := 8.0 if pass_index == 0 else 4.0
			draw_line(at, at - direction.rotated(0.62) * 16.0, tone, width, true)
			draw_line(at, at - direction.rotated(-0.62) * 16.0, tone, width, true)
		travelled += 44.0

static func _grow_area(area: Rect2, add: Rect2) -> Rect2:
	return add if area.size == Vector2.ZERO and area.position == Vector2.ZERO else area.merge(add)
