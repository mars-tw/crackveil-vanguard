extends SceneTree

## R94.3 整合：合併 R96 美術（cv-r96-art）後，抽卡小廢物與小廢物寵物用自己的圖。
## 第三次試玩手 072：十連結果的小廢物、小廢物寵物全是同一張綠色小怪頭（bag_pet_junk.webp）。
## 1. 圖示清單 docs/evidence/r94b/junk_icon_manifest.json：狀態 DONE、89 個代號不重複；每個代號在
##    assets/art/r94b/junk/<代號>.webp 都有圖，載得進來，128×128、四角透明。
## 2. 卡池裡每一種小廢物（84 件）與小廢物寵物（120 隻）算出來的代號都在清單裡，清單裡每張圖也都有人用。
## 3. 真的十連（固定亂數種子、抽 12 次十連）：每一件小廢物和小廢物寵物的圖都是自己代號那張，不是綠色小怪頭；
##    十連結果卡片上顯示的也是那張圖。
## 舊寫法（合併前）：assets/art/r94b/junk/ 沒有圖，小廢物用裝備圖、寵物全用綠色小怪頭；清單狀態不是 DONE。

const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const TRASH := preload("res://scripts/services/gacha_trash_catalog.gd")
const PETS := preload("res://scripts/services/pet_junk_and_ad_catalog.gd")
const GACHA_REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")
const MANIFEST := "res://docs/evidence/r94b/junk_icon_manifest.json"
const GREEN_HEAD := "res://assets/art/r88/bag_pet_junk.webp"

var meta: Node
var checks := 0
var failures: Array[String] = []
var evidence := {}
var _meta_path := ""


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _initialize() -> void:
	call_deferred("_run")
	create_timer(300.0, true).timeout.connect(func() -> void:
		failures.append("watchdog timeout")
		_finish())


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	meta = root.get_node("MetaProgress")
	root.get_node("AudioManager").set_muted(true)
	root.size = Vector2i(390, 844)
	_meta_path = "user://r94_3i_junk_meta_%d.cfg" % Time.get_ticks_usec()
	meta.debug_use_save_path(_meta_path, true)
	var keys := _manifest_keys()
	_coverage(keys)
	await _ten_pulls()
	meta.debug_use_save_path("", false)
	for suffix in ["", ".r3-backup", ".r3-journal", ".bak", ".tmp"]:
		if FileAccess.file_exists(_meta_path + suffix):
			DirAccess.remove_absolute(_meta_path + suffix)
	print("R94_3I_JUNK_ICONS_EVIDENCE %s" % JSON.stringify(evidence))
	_finish()


# 1. 圖示清單
func _manifest_keys() -> Dictionary:
	var keys := {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	_check(data is Dictionary, "the icon manifest is readable")
	if not data is Dictionary:
		return keys
	var manifest: Dictionary = data
	_check(str(manifest.get("status", "")) == "DONE", "the icon manifest says DONE (%s)" % str(manifest.get("status", "")))
	_check(int(manifest.get("count", 0)) == 89, "the manifest counts 89 icons (%d)" % int(manifest.get("count", 0)))
	var missing: Array[String] = []
	var bad: Array[String] = []
	for item in manifest.get("items", []):
		var key := str((item as Dictionary).get("key", ""))
		_check(key != "" and not keys.has(key), "manifest key %s is set once" % key)
		keys[key] = true
		var path := ICONS.JUNK_ICON_DIR + key + ".webp"
		_check(str((item as Dictionary).get("file", "")) == path.trim_prefix("res://"), "manifest %s points at %s" % [key, path])
		if not ResourceLoader.exists(path):
			missing.append(key)
			continue
		var texture := load(path) as Texture2D
		if texture == null:
			bad.append(key + ":not_texture")
			continue
		var image := texture.get_image()
		if texture.get_width() != 128 or texture.get_height() != 128:
			bad.append("%s:%dx%d" % [key, texture.get_width(), texture.get_height()])
		elif image == null or image.get_pixel(0, 0).a > 0.05 or image.get_pixel(127, 127).a > 0.05:
			bad.append(key + ":corner_not_transparent")
	evidence["manifest_keys"] = keys.size()
	_check(keys.size() == 89, "89 distinct keys in the manifest (%d)" % keys.size())
	_check(missing.is_empty(), "every manifest key has its image (%d missing: %s)" % [missing.size(), str(missing.slice(0, 8))])
	_check(bad.is_empty(), "every image is a 128x128 cut-out (%s)" % str(bad.slice(0, 8)))
	return keys


# 2. 卡池裡每一種都對得上
func _coverage(keys: Dictionary) -> void:
	var used := {}
	var unknown: Array[String] = []
	var ids: Array[String] = []
	for item in TRASH.all_items():
		ids.append(str(item.get("id", "")))
	for pet in PETS.all_junk_pets():
		ids.append(str(pet.get("id", "")))
	for item_id in ids:
		var key := ICONS.junk_icon_key(item_id)
		if key == "":
			unknown.append(item_id)
			continue
		used[key] = true
		if not keys.has(key):
			unknown.append("%s→%s" % [item_id, key])
	evidence["pool_items"] = ids.size()
	evidence["pool_keys"] = used.size()
	_check(ids.size() >= 200, "the pool has the junk items and junk pets (%d)" % ids.size())
	_check(unknown.is_empty(), "every junk item's key is in the manifest (%s)" % str(unknown.slice(0, 8)))
	var unused: Array[String] = []
	for key in keys:
		if not used.has(key):
			unused.append(str(key))
	_check(unused.is_empty(), "every manifest image is used by some item (%s)" % str(unused.slice(0, 8)))


# 3. 真的十連
func _ten_pulls() -> void:
	meta.summon_tickets = 200
	var rng := RandomNumberGenerator.new()
	rng.seed = 94396
	var junk := 0
	var pets := 0
	var wrong: Array[String] = []
	var shown_pull: Array = []
	for pull in range(12):
		var res: Dictionary = meta.pull_gacha(10, rng)
		_check(bool(res.get("ok", false)), "ten-pull %d works" % (pull + 1))
		var results: Array = res.get("results", [])
		var has_both := {"trash": false, "pet": false}
		for item in results:
			var item_id := str((item as Dictionary).get("id", ""))
			var key := ICONS.junk_icon_key(item_id)
			if key == "":
				continue
			var is_pet := key.begins_with("p")
			if is_pet:
				pets += 1
				has_both.pet = true
			else:
				junk += 1
				has_both.trash = true
			var icon := ICONS.get_item_icon_for(item)
			var path := icon.resource_path if icon != null else ""
			if path != ICONS.JUNK_ICON_DIR + key + ".webp" or path == GREEN_HEAD:
				wrong.append("%s(%s)→%s" % [str(item.get("name", "")), key, path.get_file()])
		if shown_pull.is_empty() and bool(has_both.trash) and bool(has_both.pet):
			shown_pull = results
	evidence["pull_junk"] = junk
	evidence["pull_pets"] = pets
	_check(junk >= 5 and pets >= 5, "the ten-pulls give junk items and junk pets (%d / %d)" % [junk, pets])
	_check(wrong.is_empty(), "every junk item and junk pet in the ten-pulls uses its own image (%d wrong: %s)" % [wrong.size(), str(wrong.slice(0, 6))])
	_check(not shown_pull.is_empty(), "one ten-pull has both a junk item and a junk pet")
	if shown_pull.is_empty():
		return
	var overlay: CanvasLayer = GACHA_REVEAL.present(self, shown_pull, "十連")
	await _frames(2)
	overlay._finish_reveal()
	await _frames(3)
	var card_wrong: Array[String] = []
	var checked := 0
	for i in range(shown_pull.size()):
		var item: Dictionary = shown_pull[i]
		var key := ICONS.junk_icon_key(str(item.get("id", "")))
		if key == "":
			continue
		var card: Control = overlay._card_nodes[i]
		var texture: Texture2D = null
		for node in card.find_children("*", "TextureRect", true, false):
			texture = (node as TextureRect).texture
			break
		checked += 1
		var path := texture.resource_path if texture != null else ""
		if path != ICONS.JUNK_ICON_DIR + key + ".webp":
			card_wrong.append("%s→%s" % [str(item.get("name", "")), path.get_file()])
	evidence["card_checked"] = checked
	_check(checked >= 2, "the ten-pull result shows junk cards (%d)" % checked)
	_check(card_wrong.is_empty(), "the ten-pull result cards show each item's own image, not the green head (%s)" % str(card_wrong.slice(0, 6)))
	overlay.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R94_3I_JUNK_ICONS_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94_3I_JUNK_ICONS_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 200))])
	quit(0 if failures.is_empty() else 1)
