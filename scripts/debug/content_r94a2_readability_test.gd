extends SceneTree

## R94 A2 P1：敵我分得清。體驗試玩：敵人多是暗紅、暗灰，在藍灰地板上一多就糊成一團（手 110、平 013、015）；
## 隊員的我方標示只有 1.2 寬的淡青半弧，手機上不到 1px。這支檢查：
## 1. 每一種敵人（含 R38 的六種）的逐幀動畫節點都掛「敵方辨識」材質，而且全部敵人是同一個 ShaderMaterial
##    （保留合批）；物件池回收再生出來的敵人還是同一個。
## 2. 外框參數：至少 2 texel、紅色為主的敵方顏色。著色器用「至少 edge_texels、至少 edge_screen_px 個螢幕像素、
##    最多 edge_max_texels」決定寬度；照這個算法換算到畫面上（iPhone 3 倍、iPad 2 倍螢幕）：
##    每一種一般敵人手機直拿、橫拿 ≥0.8 CSS px、一般小兵 ≥1.1 CSS px；iPad 每一種 ≥1.2 CSS px、一般小兵 ≥1.5 CSS px。
##    （1 texel 外框在手機上不到 0.5 CSS px。）
## 3. 外框只取同一格（128 texel）裡的像素，不會畫出隔壁幀的假外框（cell_texels＝圖集格寬）。
## 4. 每位活著的隊員腳下都有青色圈，隊長仍是金圈（一位）。
## R94.1 調整（第二次體驗試玩：大群小兵全是紅橘外框變成一片紅牆，紅色警告被稀釋，橫 010、014；平 024；手 072）：
## 外框分兩級：一般小兵細、半透明暖色（著色器預設值），精英與頭目（marked_*）維持 A2 的明顯紅橘外框。
## 第 2 項的「至少 2 texel、強紅橘」與畫面寬度門檻改看明顯那一級；小兵那一級另設較細的門檻（手機直拿 ≥0.45、
## 一般小兵 ≥0.6，iPad ≥0.7、一般小兵 ≥0.9 CSS px），敵我仍分得清由亮度工具 --runtime（兩級都要過雙閘門）
## 和 content_r94_1_outline_test 把關。

const SHADER_PATH := "res://scripts/shaders/enemy_readability.gdshader"
const R38 := preload("res://scripts/services/r38_enemy_catalog.gd")

var gm: Node
var ef: Node
var checks := 0
var failures: Array[String] = []


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(180.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _shader_default(shader: Shader, name: String) -> String:
	if shader == null:
		return ""
	var regex := RegEx.new()
	regex.compile("uniform\\s+\\w+\\s+" + name + "\\s*=\\s*([^;]+);")
	var found := regex.search(shader.code)
	return found.get_string(1).strip_edges() if found != null else ""


func _numbers(text: String) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var inner := text.substr(text.find("(") + 1) if text.contains("(") else text
	var regex := RegEx.new()
	regex.compile("-?\\d+(\\.\\d+)?")
	for m in regex.search_all(inner):
		out.append(float(m.get_string()))
	return out


func _run() -> void:
	gm = root.get_node("GameManager")
	ef = root.get_node("EntityFactory")
	var meta: Node = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r94a2_readability_%d.cfg" % Time.get_ticks_usec(), true)
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 94201
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(1280, 2770)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(6)
	var spawner: Node = arena.get_node("EnemySpawner")
	spawner.set_process(false)
	var leader: Node2D = gm.player

	# 1. 每一種一般敵人與 R38 敵人
	var ids: Array = ["normal", "fast", "tank", "ranged", "spawner", "dasher"]
	ids.append_array(R38.get_enemy_ids())
	var enemies: Array[Node] = []
	var index := 0
	for id in ids:
		var config: Dictionary = spawner._enemy_base_config(str(id))
		var enemy: Node = ef.spawn_enemy(str(id), config, leader.global_position + Vector2(220 + 60 * index, 160))
		index += 1
		enemy.set_physics_process(false)
		enemies.append(enemy)
	await _frames(2)
	var first_art: AnimatedSprite2D = enemies[0].get("animated_sprite")
	var shared: Variant = first_art.material if first_art != null else null
	_check(shared is ShaderMaterial and (shared as ShaderMaterial).shader != null and (shared as ShaderMaterial).shader.resource_path == SHADER_PATH, "enemies draw with the enemy readability ShaderMaterial (%s)" % str(shared))
	if not shared is ShaderMaterial:
		shared = null
	var shader: Shader = (shared as ShaderMaterial).shader if shared != null else null
	# R94.1：明顯外框（精英、頭目）是 marked_* 那一級；舊著色器沒有分級時就是原本的預設值。
	var tiered := shader != null and _shader_default(shader, "marked_edge_texels") != ""
	var prefix := "marked_" if tiered else ""
	var edge_texels := float(_shader_default(shader, prefix + "edge_texels")) if shader != null else 0.0
	var edge_screen_px := float(_shader_default(shader, prefix + "edge_screen_px")) if shader != null else 0.0
	var edge_max_texels := float(_shader_default(shader, prefix + "edge_max_texels")) if shader != null else 0.0
	var grunt_texels := float(_shader_default(shader, "edge_texels")) if shader != null else 0.0
	var grunt_screen_px := float(_shader_default(shader, "edge_screen_px")) if shader != null else 0.0
	var grunt_max_texels := float(_shader_default(shader, "edge_max_texels")) if shader != null else 0.0
	var cell_texels := float(_shader_default(shader, "cell_texels")) if shader != null else 0.0
	_check(is_equal_approx(cell_texels, 128.0), "outline taps stay inside one 128-texel atlas cell (cell_texels=%.0f)" % cell_texels)
	_check(edge_max_texels >= edge_texels and edge_max_texels <= 4.0, "the widest outline stays within 4 texels (%.2f)" % edge_max_texels)
	var edge_color := _numbers(_shader_default(shader, prefix + "edge_color"))
	_check(edge_texels >= 2.0, "the outline is at least 2 texels wide (1 texel is under 1px on phones): %.2f" % edge_texels)
	_check(edge_color.size() == 4 and edge_color[0] >= 0.9 and edge_color[1] <= 0.5 and edge_color[2] <= 0.4 and edge_color[3] >= 0.85, "the outline is a strong hostile red-orange: %s" % str(edge_color))
	var scales := {}
	for k in range(enemies.size()):
		var enemy: Node = enemies[k]
		var art: AnimatedSprite2D = enemy.get("animated_sprite")
		var label := "%s (%s)" % [str(ids[k]), str(enemy.get("sprite_path")).get_file()]
		_check(art != null and art.visible and art.sprite_frames != null and art.sprite_frames.get_frame_count(&"walk") >= 4, "%s draws its frame-by-frame animation" % label)
		_check(art != null and shared != null and art.material == shared, "%s wears the shared enemy readability material" % label)
		if art != null:
			scales[str(ids[k])] = art.scale.x

	# 2. 外框換算到畫面上的寬度：一個 texel 的 CSS px ＝ 敵人圖縮放 × 鏡頭倍率 × 每個畫面單位的 CSS px；
	#    著色器的寬度（texel）＝ clamp(edge_screen_px ÷ 一個 texel 的螢幕像素, edge_texels, edge_max_texels)。
	var devices := [
		{"name": "phone portrait 390x844", "units": Vector2(1280, 2770), "css_per_unit": 390.0 / 1280.0, "dpr": 3.0, "hints": {"ua_mobile": true, "ua_phone": true, "touch_available": true, "mouse_available": false}, "min_small": 0.8, "min_grunt": 1.1, "regular_small": 0.45, "regular_grunt": 0.6},
		{"name": "phone landscape 844x390", "units": Vector2(1558, 720), "css_per_unit": 390.0 / 720.0, "dpr": 3.0, "hints": {"ua_mobile": true, "ua_phone": true, "touch_available": true, "mouse_available": false}, "min_small": 0.8, "min_grunt": 1.1, "regular_small": 0.45, "regular_grunt": 0.6},
		{"name": "iPad portrait 1024x1366", "units": Vector2(1280, 1708), "css_per_unit": 1024.0 / 1280.0, "dpr": 2.0, "hints": {"ua_mobile": true, "ua_tablet": true, "touch_available": true, "mouse_available": false}, "min_small": 1.2, "min_grunt": 1.5, "regular_small": 0.7, "regular_grunt": 0.9},
	]
	for device in devices:
		view.size = Vector2i(device.units)
		MobileTuning.set_device_hints_override_for_tests(device.hints)
		await _frames(1)
		var zoom: float = leader.call("_leader_camera_zoom").x
		MobileTuning.set_device_hints_override_for_tests()
		var thinnest := INF
		var thinnest_id := ""
		for id in scales.keys():
			var css: float = _outline_css(float(scales[id]) * zoom * float(device.css_per_unit), float(device.dpr), edge_texels, edge_screen_px, edge_max_texels)
			if css < thinnest:
				thinnest = css
				thinnest_id = str(id)
		var grunt_css: float = _outline_css(float(scales.get("normal", 0.0)) * zoom * float(device.css_per_unit), float(device.dpr), edge_texels, edge_screen_px, edge_max_texels)
		print("R94A2_OUTLINE device=%s zoom=%.2f thinnest=%s %.2f css_px grunt=%.2f css_px" % [device.name, zoom, thinnest_id, thinnest, grunt_css])
		_check(thinnest >= float(device.min_small), "%s: the thinnest enemy outline (%s) is %.2f CSS px, needs %.2f" % [device.name, thinnest_id, thinnest, float(device.min_small)])
		_check(grunt_css >= float(device.min_grunt), "%s: the regular grunt outline is %.2f CSS px, needs %.2f" % [device.name, grunt_css, float(device.min_grunt)])
		if tiered:
			# R94.1：一般小兵那一級（細、半透明）。
			var regular_thinnest := INF
			for id in scales.keys():
				regular_thinnest = minf(regular_thinnest, _outline_css(float(scales[id]) * zoom * float(device.css_per_unit), float(device.dpr), grunt_texels, grunt_screen_px, grunt_max_texels))
			var regular_grunt: float = _outline_css(float(scales.get("normal", 0.0)) * zoom * float(device.css_per_unit), float(device.dpr), grunt_texels, grunt_screen_px, grunt_max_texels)
			print("R94_1_REGULAR_OUTLINE device=%s thinnest=%.2f css_px grunt=%.2f css_px" % [device.name, regular_thinnest, regular_grunt])
			_check(regular_thinnest >= float(device.regular_small), "%s: the thinnest regular-enemy outline is %.2f CSS px, needs %.2f" % [device.name, regular_thinnest, float(device.regular_small)])
			_check(regular_grunt >= float(device.regular_grunt), "%s: the regular grunt outline is %.2f CSS px, needs %.2f" % [device.name, regular_grunt, float(device.regular_grunt)])
	view.size = Vector2i(1280, 2770)

	# 3. 物件池：回收再生出來的敵人仍是同一個材質（不重建、不重編譯）
	var first: Node = enemies[0]
	ef.release_enemy(first)
	await _frames(2)
	var again: Node = ef.spawn_enemy("normal", spawner._enemy_base_config("normal"), leader.global_position + Vector2(-200, 120))
	again.set_physics_process(false)
	await _frames(1)
	var again_art: AnimatedSprite2D = again.get("animated_sprite")
	_check(again_art != null and shared != null and again_art.material == shared, "a pooled respawn keeps the one shared material")

	# 4. 隊員青圈、隊長金圈
	var identity: Node = arena.get_node("BattleIdentity")
	var living_members := 0
	for member in gm.squad_manager.get_members():
		if is_instance_valid(member) and bool(member.get("is_alive")) and member != leader:
			living_members += 1
	identity.queue_redraw()
	await _frames(3)
	var rings: Variant = identity.get("ally_floor_rings")
	print("R94A2_ALLY_RINGS members=%d rings=%s captain=%s" % [living_members, str(rings), str(identity.get("captain_markers"))])
	_check(living_members >= 1, "the opening squad has members to mark (%d)" % living_members)
	_check(rings != null and int(rings) == living_members, "every living member has a cyan floor ring (%s of %d)" % [str(rings), living_members])
	_check(int(identity.get("captain_markers")) == 1, "the captain keeps exactly one gold marker")
	var ring_colour: Variant = identity.get("ALLY_RING")
	_check(ring_colour is Color and (ring_colour as Color).b > 0.9 and (ring_colour as Color).g > 0.8 and (ring_colour as Color).r < 0.6 and (ring_colour as Color).a > 0.9, "the member ring is a strong cyan (%s)" % str(ring_colour))

	for enemy in get_nodes_in_group("enemies"):
		ef.release_enemy(enemy)
	_finish()


func _outline_css(texel_css: float, dpr: float, min_texels: float, min_px: float, max_texels: float) -> float:
	if texel_css <= 0.0:
		return 0.0
	var reach := clampf(min_px / (texel_css * dpr), min_texels, maxf(min_texels, max_texels))
	return reach * texel_css


func _finish() -> void:
	if failures.is_empty():
		print("R94A2_READABILITY_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94A2_READABILITY_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
