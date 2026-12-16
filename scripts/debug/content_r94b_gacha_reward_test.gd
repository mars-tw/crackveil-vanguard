extends SceneTree

## R94B P2-4：抽卡獎勵感。體驗試玩：十連結果的小廢物、小廢物寵物全是同一張綠色小怪頭（手 072）；
## 隨從的頭像是拿名字雜湊隨便配的英雄，不是它自己；抽到寵物沒有揭曉演出。這支檢查：
## 1. 十連結果卡片：不同種類的小廢物（靴、羅盤、晶石…）圖不一樣，而且不是寵物的小怪頭；
##    隨從卡用它自己 hero_id 那位英雄的圖。
## 2. 抽到小廢物寵物：卡片出現前先有「寵物揭曉」：光柱、放射光、粒子、名牌（名字＋星數），
##    寵物圖先是黑色剪影再轉成原色；整段過程寵物圖不縮放、不旋轉（不拿整張圖縮放冒充動作）。
## 3. 抽到有逐幀動畫的限定神寵：揭曉時寵物圖照待機幀換圖（真幀）。
## 4. 揭曉中點一下就跳過、直接看到卡片；400ms 內再點不會關掉。沒有新寵物（只有重複的 N 小廢物寵物）的十連不播揭曉、照舊 1.6 秒保底揭曉。
## 5. 局內「星紋召喚」的寵物（傳 pet_id）也能用同一段揭曉，播它自己圖集的待機幀（給 A 線接手 026 用）。

const GACHA_REVEAL := preload("res://scripts/ui/gacha_reveal_overlay.gd")
const TRUE_ANIM := preload("res://scripts/animation/true_animation_library.gd")

var checks := 0
var failures: Array[String] = []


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


func _item(id: String, category: String, rarity: String, name: String, label: String, sub := "") -> Dictionary:
	return {"id": id, "category": category, "sub_category": sub, "rarity": rarity, "name": name, "category_label": label, "is_new": true, "level": 1}


func _run() -> void:
	root.size = Vector2i(390, 844)
	await _frames(2)
	await _check_ten_pull_icons()
	await _check_junk_pet_stage()
	await _check_animated_pet_stage("ad_pet_star_dragon", "【限定神寵】星穹金龍・創世", TRUE_ANIM.get_sprite_frames("hero_rift_sniper"))
	await _check_animated_pet_stage("summon_pet_fire_fox", "焰尾靈狐", preload("res://scripts/services/pet_catalog.gd").get_frames("fire_fox"), "fire_fox")
	await _check_no_pet_failsafe()
	_finish()


func _card_icon(overlay: Node, index: int) -> Texture2D:
	var card: Control = overlay._card_nodes[index]
	for node in card.find_children("*", "TextureRect", true, false):
		return (node as TextureRect).texture
	return null


func _same_texture(a: Texture2D, b: Texture2D) -> bool:
	if a == b:
		return true
	if a is AtlasTexture and b is AtlasTexture:
		return (a as AtlasTexture).atlas == (b as AtlasTexture).atlas and (a as AtlasTexture).region == (b as AtlasTexture).region
	if a != null and b != null and a.resource_path != "" and a.resource_path == b.resource_path:
		return true
	return false


func _check_ten_pull_icons() -> void:
	var results := [
		_item("trash_n_03", "trash", "N", "裂開的戰靴", "小廢物"),
		_item("trash_n_06", "trash", "N", "歪斜的指南針", "小廢物"),
		_item("trash_n_07", "trash", "N", "沒電的晶石", "小廢物"),
		_item("trash_r_05", "trash", "R", "備用金屬護胸", "小廢物"),
		_item("junk_pet_n_001", "trash", "N", "發呆的小貓 #1", "小廢物寵物", "pet_junk"),
		_item("gacha_follower_singer_sr", "follower", "SR", "回聲歌者・覺醒", "覺醒隨從"),
		_item("gacha_follower_guard_sr", "follower", "SR", "星環護衛・覺醒", "覺醒隨從"),
		_item("gacha_follower_scout_n", "follower", "N", "疾弧偵察兵・覺醒", "覺醒隨從"),
	]
	var overlay: CanvasLayer = GACHA_REVEAL.present(self, results, "十連測試")
	await _frames(2)
	overlay._finish_reveal()
	await _frames(2)
	var icons: Array[Texture2D] = []
	for i in range(results.size()):
		icons.append(_card_icon(overlay, i))
	var pet_icon := icons[4]
	for i in range(4):
		_check(icons[i] != null and not _same_texture(icons[i], pet_icon), "%s does not reuse the pet's monster head" % results[i].name)
	for i in range(4):
		for j in range(i + 1, 4):
			_check(not _same_texture(icons[i], icons[j]), "%s and %s show different item art" % [results[i].name, results[j].name])
	for pair in [[5, "hero_echo_singer"], [6, "hero_orbit_guard"], [7, "hero_arc_scout"]]:
		var frames: SpriteFrames = TRUE_ANIM.get_sprite_frames(str(pair[1]))
		var own := frames.get_frame_texture(&"idle", 0) if frames != null else null
		_check(_same_texture(icons[int(pair[0])], own), "%s shows its own hero %s" % [results[int(pair[0])].name, pair[1]])
	overlay.queue_free()
	await _frames(2)


func _pet_parts(overlay: Node) -> Dictionary:
	return {
		"stage": overlay.find_child("PetRevealStage", true, false),
		"portrait": overlay.find_child("PetRevealPortrait", true, false),
		"rays": overlay.find_child("PetRevealRays", true, false),
		"beam": overlay.find_child("PetRevealBeam", true, false),
		"sparks": overlay.find_child("PetRevealSparks", true, false),
		"name": overlay.find_child("PetRevealName", true, false),
	}


func _check_junk_pet_stage() -> void:
	var pet := _item("junk_pet_n_021", "trash", "N", "發呆的小狗 #2", "小廢物寵物", "pet_junk")
	var results := [_item("trash_n_01", "trash", "N", "過期的護目鏡", "小廢物"), pet]
	var overlay: CanvasLayer = GACHA_REVEAL.present(self, results, "測試")
	await _frames(1)
	var parts := _pet_parts(overlay)
	for key in parts:
		_check(parts[key] != null, "a pet pull has a reveal part: %s" % key)
	if parts.portrait == null or parts.stage == null:
		overlay.queue_free()
		await _frames(2)
		return
	var portrait := parts.portrait as Control
	var name_label := parts.name as Label
	_check(name_label != null and name_label.text.contains("發呆的小狗") and name_label.text.contains("★"), "the reveal names the pet and its stars (%s)" % (name_label.text if name_label != null else ""))
	var saw_stage := false
	var saw_silhouette := false
	var saw_color := false
	var saw_sparks := false
	var scale_kept := true
	var cards_hidden_during_stage := true
	var reveal_seconds:=0.0
	# 原本以 60 FPS 計算的 150 幀，在 120 Hz 只有 1.25 秒。
	while reveal_seconds<2.5:
		await process_frame
		reveal_seconds+=root.get_process_delta_time()
		if not is_instance_valid(portrait):
			break
		if (parts.stage as Control).visible:
			saw_stage = true
			var tint := portrait.modulate
			if tint.a > 0.5 and tint.r < 0.05:
				saw_silhouette = true
			if tint.r > 0.95 and tint.a > 0.95:
				saw_color = true
			if (parts.sparks as CPUParticles2D).emitting:
				saw_sparks = true
			for card in overlay._card_nodes:
				if (card as Control).modulate.a > 0.5:
					cards_hidden_during_stage = false
		if not portrait.scale.is_equal_approx(Vector2.ONE) or absf(portrait.rotation) > 0.0001:
			scale_kept = false
		if bool(overlay._revealed_all):
			break
	_check(saw_stage, "the pet reveal plays before the cards")
	_check(saw_silhouette, "the pet first shows as a dark silhouette")
	_check(saw_color, "the silhouette turns into the pet's own colours")
	_check(saw_sparks, "sparks burst during the reveal")
	_check(scale_kept, "the pet picture is never scaled or rotated to fake motion")
	_check(cards_hidden_during_stage, "the result cards wait until the pet reveal ends")
	_check(bool(overlay._revealed_all) and not (parts.stage as Control).visible, "the reveal ends and shows the cards")
	overlay.queue_free()
	await _frames(2)
	# 跳過
	var skip: CanvasLayer = GACHA_REVEAL.present(self, results, "測試")
	var skip_seconds:=0.0
	while skip_seconds<40.0/60.0:
		await process_frame
		skip_seconds+=root.get_process_delta_time()
		var stage := skip.find_child("PetRevealStage", true, false) as Control
		if stage != null and stage.visible:
			break
	skip._on_action_pressed()
	await _frames(1)
	var stage_after := skip.find_child("PetRevealStage", true, false) as Control
	_check(bool(skip._revealed_all) and (stage_after == null or not stage_after.visible), "one tap skips the pet reveal to the cards")
	skip._on_action_pressed()
	_check(not skip.is_queued_for_deletion(), "a second tap within 400 ms does not close the results")
	skip.queue_free()
	await _frames(2)


func _check_animated_pet_stage(item_id: String, item_name: String, frames: SpriteFrames, pet_id := "") -> void:
	var item := _item(item_id, "follower", "SSR", item_name, "限定頂級")
	if pet_id != "":
		item["pet_id"] = pet_id
		item["category"] = "pet"
	var results := [item]
	var overlay: CanvasLayer = GACHA_REVEAL.present(self, results, "限定")
	await _frames(1)
	var portrait := overlay.find_child("PetRevealPortrait", true, false) as TextureRect
	_check(portrait != null, "%s has a reveal portrait" % item_name)
	if portrait == null:
		overlay.queue_free()
		await _frames(2)
		return
	var seen: Array[Texture2D] = []
	var sample_seconds:=0.0
	while sample_seconds<110.0/60.0:
		await process_frame
		sample_seconds+=root.get_process_delta_time()
		if not is_instance_valid(portrait) or bool(overlay._revealed_all):
			break
		var stage := overlay.find_child("PetRevealStage", true, false) as Control
		if stage != null and stage.visible:
			var already := false
			for tex in seen:
				if _same_texture(tex, portrait.texture):
					already = true
			if not already:
				seen.append(portrait.texture)
	var all_idle := frames != null
	for tex in seen:
		var found := false
		for i in range(frames.get_frame_count(&"idle")):
			if _same_texture(tex, frames.get_frame_texture(&"idle", i)):
				found = true
		all_idle = all_idle and found
	_check(seen.size() >= 2, "%s plays at least two idle frames during the reveal (%d)" % [item_name, seen.size()])
	_check(all_idle, "%s: every shown frame is one of its own idle frames" % item_name)
	overlay.queue_free()
	await _frames(2)


func _check_no_pet_failsafe() -> void:
	# 重複抽到的 N 小廢物寵物只在卡片上顯示升星，不播揭曉。
	var repeat := _item("junk_pet_n_002", "trash", "N", "愛睡覺的小狗 #1", "小廢物寵物", "pet_junk")
	repeat["is_new"] = false
	repeat["level"] = 2
	var results := [_item("trash_n_03", "trash", "N", "裂開的戰靴", "小廢物"), repeat]
	var overlay: CanvasLayer = GACHA_REVEAL.present(self, results, "測試")
	await _frames(1)
	_check(overlay.find_child("PetRevealStage", true, false) == null, "a pull without new pets has no pet reveal")
	overlay._process(2.0)
	_check(bool(overlay._revealed_all), "a pull without pets still reveals within 1.6 s")
	overlay.queue_free()
	await _frames(2)


func _finish() -> void:
	if failures.is_empty():
		print("R94B_GACHA_REWARD_TEST checks=%d failures=[]" % checks)
	else:
		printerr("R94B_GACHA_REWARD_TEST checks=%d failures=%d %s" % [checks, failures.size(), JSON.stringify(failures.slice(0, 60))])
	quit(0 if failures.is_empty() else 1)
