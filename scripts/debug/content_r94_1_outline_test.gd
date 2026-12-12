extends SceneTree

## R94.1 P1：畫面太紅，紅色警告被稀釋（體驗試玩橫 010、014；平 024；手 072）。
## 1. 一般小兵的外框改細、改淡（半透明的暖色），精英、頭目（含最終頭目）維持 A2 的明顯紅橘外框。
##    兩級各用一個全部敵人共用的材質（不重建、仍能合批）；物件池重生時照這次的身分換材質。
## 2. 外框參數：明顯那一級仍是至少 2 texel、強紅橘；小兵那一級比較細（texel 少於明顯那一級）、比較淡
##    （不透明度 ≤ 0.6），「紅色份量」（不透明度 × 最細寬度）不到明顯那一級的 40%。
## 3. 敵我仍分得清：兩級的身體一樣有暖色提亮（hostile_grade ≥ 0.4），亮度、飽和度雙閘門由
##    tools/check_sprite_luminance.py --runtime 兩級都量（CI 的亮度步驟）。
## 4. 手機與桌機不受網頁測效能開關（cv_outline）影響。
## 舊寫法（679ee30）：所有敵人同一個材質、同一個 2.5 texel、0.95 不透明的紅橘外框。

const SHADER_PATH := "res://scripts/shaders/enemy_readability.gdshader"
const ELITES := preload("res://scripts/services/special_elite_catalog.gd")
const STAGES := preload("res://scripts/services/stage_catalog.gd")
const FINALE := preload("res://scripts/services/stage_finale.gd")

var gm: Node
var ef: Node
var checks := 0
var failures: Array[String] = []


func check(condition: bool, label: String) -> void:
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


func _uniform(shader: Shader, name: String) -> String:
	var regex := RegEx.new()
	regex.compile("uniform\\s+\\w+\\s+" + name + "\\s*=\\s*([^;]+);")
	var found := regex.search(shader.code) if shader != null else null
	return found.get_string(1).strip_edges() if found != null else ""


func _numbers(text: String) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var regex := RegEx.new()
	regex.compile("-?\\d+(\\.\\d+)?")
	for m in regex.search_all(text.substr(text.find("(") + 1) if text.contains("(") else text):
		out.append(float(m.get_string()))
	return out


func _marked(material: Variant) -> float:
	if not material is ShaderMaterial:
		return -1.0
	var value: Variant = (material as ShaderMaterial).get_shader_parameter("marked")
	return float(value) if value != null else 0.0


func _run() -> void:
	gm = root.get_node("GameManager")
	ef = root.get_node("EntityFactory")
	var meta: Node = root.get_node("MetaProgress")
	meta.debug_use_save_path("user://r94_1_outline_%d.cfg" % Time.get_ticks_usec(), true)
	gm.selected_stage_id = "moon"
	gm.forced_run_seed = 94151
	gm.tactical_launch = false
	gm.run_mode = "campaign"
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var arena: Node = load("res://scenes/arena/Arena.tscn").instantiate()
	view.add_child(arena)
	await _frames(6)
	var spawner: Node = arena.get_node("EnemySpawner")
	spawner.set_process(false)
	var leader: Node2D = gm.player
	var shader: Shader = load(SHADER_PATH)

	# 2. 兩級的外框參數（著色器預設值：小兵；marked_*：精英、頭目）
	var regular_color := _numbers(_uniform(shader, "edge_color"))
	var marked_color := _numbers(_uniform(shader, "marked_edge_color"))
	var regular_texels := float(_uniform(shader, "edge_texels"))
	var marked_texels := float(_uniform(shader, "marked_edge_texels"))
	check(marked_color.size() == 4 and marked_color[0] >= 0.9 and marked_color[1] <= 0.5 and marked_color[2] <= 0.4 and marked_color[3] >= 0.85 and marked_texels >= 2.0, "elites and bosses keep the strong red-orange outline (%s, %.1f texels)" % [str(marked_color), marked_texels])
	check(regular_color.size() == 4 and regular_color[3] <= 0.6, "regular enemies get a lighter, half-clear edge (alpha %s)" % (str(regular_color[3]) if regular_color.size() == 4 else "?"))
	check(regular_texels >= 1.0 and regular_texels < marked_texels, "regular enemies get a thinner edge (%.1f texels vs %.1f)" % [regular_texels, marked_texels])
	var regular_weight: float = (regular_color[3] if regular_color.size() == 4 else 1.0) * regular_texels
	var marked_weight: float = (marked_color[3] if marked_color.size() == 4 else 1.0) * marked_texels
	check(marked_weight > 0.0 and regular_weight / marked_weight < 0.4, "the regular edge carries under 40%% of the strong edge's red (%.2f vs %.2f)" % [regular_weight, marked_weight])
	check(float(_uniform(shader, "hostile_grade")) >= 0.4, "both tiers keep the warm hostile grade (%s)" % _uniform(shader, "hostile_grade"))

	# 1. 誰用哪一級
	var regulars: Array[Node] = []
	var index := 0
	for id in ["normal", "fast", "tank", "ranged"]:
		var enemy: Node = ef.spawn_enemy(id, spawner._enemy_base_config(id), leader.global_position + Vector2(260 + 70 * index, 180))
		index += 1
		enemy.set_physics_process(false)
		regulars.append(enemy)
	var elite: Node = ef.spawn_enemy("special_shield", ELITES.make_config("shield", 150), leader.global_position + Vector2(-260, 180))
	elite.set_physics_process(false)
	var boss: Node = ef.spawn_enemy("stage_boss_moon", STAGES.get_boss_config("moon"), leader.global_position + Vector2(-260, -220))
	boss.set_physics_process(false)
	var final_boss: Node = ef.spawn_enemy("stage_final_boss_moon", FINALE.final_boss_config("moon", 0), leader.global_position + Vector2(260, -220))
	final_boss.set_physics_process(false)
	await _frames(2)
	var regular_material: Variant = (regulars[0].get("animated_sprite") as AnimatedSprite2D).material
	var marked_material: Variant = (elite.get("animated_sprite") as AnimatedSprite2D).material
	check(regular_material is ShaderMaterial and (regular_material as ShaderMaterial).shader.resource_path == SHADER_PATH and _marked(regular_material) == 0.0, "regular enemies wear the readability shader at the regular tier")
	check(marked_material is ShaderMaterial and (marked_material as ShaderMaterial).shader.resource_path == SHADER_PATH and _marked(marked_material) == 1.0, "an elite wears the readability shader at the marked tier (marked=%.0f)" % _marked(marked_material))
	check(regular_material != marked_material, "the two tiers are two materials")
	for enemy in regulars:
		check((enemy.get("animated_sprite") as AnimatedSprite2D).material == regular_material, "%s shares the one regular material" % str(enemy.get("type_id")))
	for pair in [["stage boss", boss], ["final boss", final_boss]]:
		var art: AnimatedSprite2D = (pair[1] as Node).get("animated_sprite")
		check(art != null and art.material == marked_material, "the %s shares the one marked material" % pair[0])

	# 物件池：精英回收後重生成小兵，換回小兵那一級；小兵回收後重生成精英，換成明顯那一級。
	ef.release_enemy(elite)
	for enemy in regulars:
		ef.release_enemy(enemy)
	await _frames(2)
	var again_regular: Node = ef.spawn_enemy("normal", spawner._enemy_base_config("normal"), leader.global_position + Vector2(300, 260))
	var again_elite: Node = ef.spawn_enemy("special_shield", ELITES.make_config("shield", 150), leader.global_position + Vector2(-300, 260))
	again_regular.set_physics_process(false)
	again_elite.set_physics_process(false)
	await _frames(1)
	check((again_regular.get("animated_sprite") as AnimatedSprite2D).material == regular_material, "a pooled respawn as a regular enemy wears the regular tier")
	check((again_elite.get("animated_sprite") as AnimatedSprite2D).material == marked_material, "a pooled respawn as an elite wears the marked tier")

	# 4. 不是網頁版：測效能用的外框開關不起作用
	var qa: GDScript = load("res://scripts/services/qa_bridge.gd")
	var has_switch := FileAccess.get_file_as_string("res://scripts/services/qa_bridge.gd").contains("static func outline_mode")
	check(has_switch and str(qa.call("outline_mode")) == "", "the web-only outline switch exists and is off outside the web build")
	for enemy in get_nodes_in_group("enemies"):
		ef.release_enemy(enemy)
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("R94_1_OUTLINE_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_1_OUTLINE_TEST checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(0 if failures.is_empty() else 1)
