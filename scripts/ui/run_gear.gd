extends VBoxContainer

const CATALOG := preload("res://scripts/services/equipment_catalog.gd")
const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const TUNING := preload("res://scripts/services/mobile_tuning.gd")
var loot: Node
var selected := "core"
var controls: Array[Button] = []
var compare: Button
var order: Button
var current: Label
var power: Button
var proposal: Label
var choices: HBoxContainer
var accept: Button
var scrap: Button
var guide: Label
var status: Label
var shown_uid := -1
var columns: GridContainer
var selector: GridContainer


func _ready() -> void:
	name = "RunGear"
	add_theme_constant_override("separation", 7)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta(TUNING.META_KEEP_OWN_SIZES, true)
	selector = GridContainer.new()
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(selector)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.add_child(row)
	compare = _button(row, _toggle_mode)
	order = _button(row, _toggle_order)
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.add_child(tabs)
	for slot in CATALOG.SLOTS:
		var button := _button(tabs, _select.bind(slot))
		button.name = "Inspect_" + slot
		controls.append(button)
	columns = GridContainer.new()
	columns.add_theme_constant_override("h_separation", 12)
	add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	status = _label(Color("f6d594"))
	status.reparent(left)
	current = _label(Color("dfedff"))
	current.reparent(left)
	power = _button(left, _focus)
	proposal = _label(Color("8ef6d6"))
	proposal.reparent(right)
	choices = HBoxContainer.new()
	right.add_child(choices)
	accept = _button(choices, _resolve.bind(true))
	scrap = _button(choices, _resolve.bind(false))
	guide = _label(Color("b0c7df"))
	guide.reparent(right)
	resized.connect(_arrange)
	_arrange()
	refresh(true)


func _arrange() -> void:
	columns.columns = 2 if size.x >= 475 else 1
	selector.columns = 2 if size.x >= 525 else 1


func _label(tint: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", tint)
	label.set_meta(TUNING.META_KEEP_OWN_SIZES, true)
	add_child(label)
	return label


func _button(container: Control, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 46)
	b.set_meta(TUNING.META_KEEP_OWN_SIZES, true)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_border_width_all(1)
		style.bg_color = Color("1c384d") if key != "pressed" else Color("245d64")
		style.border_color = Color("577796") if key == "normal" else Color("7fe9ca")
		b.add_theme_stylebox_override(key, style)
	b.add_theme_color_override("font_disabled_color", Color("ffdc8c"))
	b.pressed.connect(action)
	container.add_child(b)
	return b


func _select(slot: String) -> void:
	selected = slot
	refresh()


func _focus() -> void:
	loot.select_focus(selected)
	refresh()


func _toggle_mode() -> void:
	loot.set_compare_mode(not loot.compare_mode)
	refresh(true)


func _toggle_order() -> void:
	loot.hunt_elites = not loot.hunt_elites
	refresh()


func _resolve(equip: bool) -> void:
	if shown_uid < 0:
		return
	var uid := shown_uid
	shown_uid = -1
	loot.choose_offer(selected, uid, equip)
	refresh()


func refresh(opening := false) -> void:
	loot = GameManager.loot_director
	visible = is_instance_valid(loot) and loot.has_method("choose_offer")
	if not visible:
		return
	if opening:
		selected = loot.focus if not loot.focus.is_empty() else "core"
		for key in CATALOG.SLOTS:
			if loot.offers.has(key):
				selected = key
				break
	var path: Node = loot.arena.get_node_or_null("CaptainPath") if is_instance_valid(loot.arena) else null
	var role := str(path.path_id) if is_instance_valid(path) else "captain"
	var active: Dictionary = loot.slots.get(loot.focus, {})
	status.text = "主印　" + CATALOG.power_text(active)
	order.visible = role == "necromancer"
	if order.visible:
		order.text = "守靈 %d・%s" % [path.shades.size(), "獵殺菁英" if loot.hunt_elites else "就近攻擊"]
	compare.text = "手動比較" if loot.compare_mode else "自動換裝"
	for i in controls.size():
		var key := CATALOG.SLOTS[i]
		var b := controls[i]
		b.disabled = key == selected
		b.text = ["核心", "護甲", "戰靴"][i] + (" +" if loot.offers.has(key) else "")
		var item: Dictionary = loot.slots.get(key, {})
		b.icon = ICONS.get_slot_icon(key, int(item.rarity)) if not item.is_empty() else null
		b.add_theme_constant_override("icon_max_width", 20)
	var equipped: Dictionary = loot.slots.get(selected, {})
	current.text = "尚未裝備。打倒菁英必掉稀有以上裝備。" if equipped.is_empty() else _stats(equipped, "穿戴")
	power.visible = not equipped.is_empty()
	power.disabled = selected == loot.focus
	power.text = "主印生效中" if power.disabled else "啟用 " + CATALOG.power_text(equipped)
	var offer: Dictionary = loot.offers.get(selected, {})
	shown_uid = int(offer.get("uid", -1))
	proposal.visible = not offer.is_empty()
	choices.visible = proposal.visible
	if proposal.visible:
		proposal.text = _stats(offer, "候選") + "\n" + CATALOG.power_text(offer)
		accept.text = "換上候選裝備"
		scrap.text = "拆解 +%d 金幣" % int(offer.salvage_gold)
	var notes := PackedStringArray()
	if not active.is_empty():
		notes.append("隊長攻擊時觸發主印。點部位可更換主印。")
	if not loot.marks.is_empty():
		notes.append("印記　" + CATALOG.mark_summary(loot.marks))
	if int(active.get("rarity", -1)) == 3:
		notes.append({"captain":"傳說主印冷卻縮短 35%", "storm":"傳說主印可連鎖六名敵人", "necromancer":"傳說主印加快守靈攻擊"}[role])
	notes.append("每個部位保留一件候選。切回自動會選強裝，弱裝拆成金幣。" if loot.compare_mode else "點「自動換裝」改為手動比較。印記可疊三層，本場有效。")
	if order.visible:
		notes.append("點守靈按鈕，可切換就近攻擊或集火菁英。")
	notes.append("灰裝回收 %d 件，已換 %d 金幣。每 %d 件換 1 金幣，本局最多 %d 金幣。"%[loot.scrap_collected,loot.scrap_gold,CATALOG.SCRAP_PER_GOLD,CATALOG.SCRAP_GOLD_CAP])
	notes.append("普通怪連續白裝 %d／%d，集滿後下一件普通怪裝備必為藍裝。"%[loot.common_streak,loot.REGULAR_WHITE_LIMIT])
	guide.text = "\n".join(notes)


func _stats(item: Dictionary, heading: String) -> String:
	return "%s　%s %s　Lv.%d\n%s" % [heading, item.rarity_name, item.name, item.item_level, CATALOG.describe_bonuses(item.bonuses).replace("\n", "　")]
