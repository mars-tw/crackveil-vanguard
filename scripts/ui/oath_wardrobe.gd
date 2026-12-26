extends CanvasLayer

const MOBILE := preload("res://scripts/services/mobile_tuning.gd")
const BOOK := preload("res://scripts/services/oath_book.gd")
const FRAMES := preload("res://scripts/animation/true_animation_library.gd")
const DOLL := preload("res://scripts/player/paper_doll.gd")
const PET := preload("res://scripts/arena/oath_partner.gd")
const EQUIP := preload("res://scripts/services/hero_equipment_visual_catalog.gd")
const ICONS := preload("res://scripts/services/equipment_icon_catalog.gd")
const POOL := preload("res://scripts/services/gacha_catalog.gd")
const GOLD := Color("ffdc90")
const SEA := Color("75f1dd")
const CLASSES := ["先鋒隊長","死靈法師","雷鳴術士"]
const BASE := ["hero_captain","hero_void_weaver","hero_tide_oracle"]
const SLOT := {"core":"核心","guard":"護甲","boots":"戰靴"}
const STATS := {"damage":"傷害","max_hp":"生命","crit":"爆擊","move_speed":"移速","pickup":"拾取","seal_speed":"封隙","shard_bonus":"殘響"}
const RUN_LOCK := "請先完成進行中的冒險。"
var root: ColorRect
var left: ColorRect
var card: TextureRect
var model: AnimatedSprite2D
var partner: PET
var caption: Label
var hint: Label
var pages: VBoxContainer
var scroll: ScrollContainer
var tabs: HBoxContainer
var shell: BoxContainer
var column: VBoxContainer
var walk_button: Button
var slots: VBoxContainer
var gear_rows := {}
var tab:=0
var intro:=0.0
var suit: Dictionary

static func present(tree: SceneTree) -> void:
	if tree.root.has_node("OathWardrobe"):
		return
	var overlay: CanvasLayer=load("res://scripts/ui/oath_wardrobe.gd").new()
	overlay.name="OathWardrobe"
	tree.root.add_child(overlay)

func _label(parent: Control,title: String,color: Color,px:=15) -> Label:
	var item:=Label.new()
	item.text=title
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",color)
	item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	return item

func _button(parent: Control,title: String,cb: Callable,selected:=false) -> Button:
	var btn:=Button.new()
	btn.text=title
	btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size.y=45
	btn.add_theme_font_size_override("font_size",15)
	btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_constant_override("icon_max_width",42)
	btn.expand_icon=true
	btn.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal","disabled","pressed","hover","focus"]:
		var bg:=StyleBoxFlat.new()
		bg.set_corner_radius_all(7)
		bg.set_border_width_all(1)
		bg.border_color=GOLD if selected else Color("355474")
		bg.bg_color=Color("513e29") if selected else Color("162941")
		if state=="pressed" or state=="hover":
			bg.bg_color=bg.bg_color.lightened(0.14)
		btn.add_theme_stylebox_override(state,bg)
		btn.add_theme_color_override("font_"+state+"_color",Color("abbdd1") if state=="disabled" else GOLD if selected else Color.WHITE)
	btn.add_theme_color_override("font_color",GOLD if selected else Color.WHITE)
	btn.pressed.connect(cb)
	parent.add_child(btn)
	return btn

func _ready() -> void:
	layer=57
	process_mode=Node.PROCESS_MODE_ALWAYS
	root=ColorRect.new()
	root.color=Color("070f1e")
	add_child(root)
	shell=BoxContainer.new()
	shell.add_theme_constant_override("separation",10)
	root.add_child(shell)
	column=VBoxContainer.new()
	shell.add_child(column)
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.size_flags_vertical=Control.SIZE_EXPAND_FILL
	caption=_label(column,"",GOLD,16)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	left=ColorRect.new()
	left.color=Color("10213a")
	left.clip_contents=true
	left.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(left)
	card=TextureRect.new()
	left.add_child(card)
	card.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.modulate=Color(0.64,0.76,0.95,0.36)
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	left.resized.connect(_pose)
	slots = VBoxContainer.new()
	slots.name = "EquippedSlots"
	slots.z_index = 44
	slots.add_theme_constant_override("separation",5)
	left.add_child(slots)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	walk_button = _button(actions,"走路",_walk)
	_button(actions,"攻擊",_demo)
	_button(actions,"軍械庫",_open_armory,true)
	var right:=VBoxContainer.new()
	shell.add_child(right)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.size_flags_vertical=Control.SIZE_EXPAND_FILL
	tabs=HBoxContainer.new()
	right.add_child(tabs)
	hint=_label(right,"",SEA,14)
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	pages=VBoxContainer.new()
	pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation",7)
	scroll.add_child(pages)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_page(0)
	_layout.call_deferred()

func _input(event: InputEvent) -> void:
	if get_tree().root.has_node("PetPartyBoard"):return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()

func _layout() -> void:
	var size:=MOBILE.apply_web_canvas_scale(self,get_viewport().get_visible_rect().size,root)
	var safe:=MOBILE.safe_rect(size).grow_individual(-9,-7,-9,-7)
	var zoom:=minf(MOBILE.page_zoom(size),maxf(1.0,safe.size.x/680.0))
	root.scale=Vector2.ONE*zoom
	root.size=size/zoom
	shell.vertical=safe.size.x<600 and safe.size.y>safe.size.x
	column.size_flags_stretch_ratio=0.70 if shell.vertical else 0.45
	shell.position=safe.position/zoom
	shell.size=safe.size/zoom

# A four-character name needs 52 points, plus room for the illustration.
func _fit_icon(btn: Button, character: bool) -> void:
	var stacked:=btn.size.x < (106.0 if character else 99.0)
	btn.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER if stacked else HORIZONTAL_ALIGNMENT_LEFT
	btn.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP if stacked else VERTICAL_ALIGNMENT_CENTER
	btn.add_theme_constant_override("icon_max_width",32 if stacked else 42)
	btn.custom_minimum_size.y=(86 if character else 65) if stacked else (60 if character else 45)

func _illustrate(btn: Button, texture: Texture2D, character: bool) -> void:
	btn.icon=texture
	btn.resized.connect(_fit_icon.bind(btn,character))
	_fit_icon(btn,character)

func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _page(index: int) -> void:
	tab=index
	scroll.scroll_vertical=0
	_clear(tabs)
	for i in 3:
		_button(tabs,["星契召喚","衣櫃","裝備"][i],_page.bind(i),tab==i)
	_button(tabs,"返回",queue_free)
	var note:String=["英雄、戰寵各送一抽，每 10 抽再各送一次，不會重複。","點選切換外觀。每種職業可單獨保存。","裝備全職業共用。同部位自動替換，再點一次卸下。"][tab]
	if MetaProgress.gear_loadout_locked():
		note="完成冒險後才能更換英雄和戰寵。" if tab==0 else RUN_LOCK
	_refresh(note)

func _refresh(note: String) -> void:
	suit=MetaProgress.current_suit()
	hint.text=note
	_clear(pages)
	_preview()
	var locked:=MetaProgress.gear_loadout_locked()
	match tab:
		0:
			_button(pages,"戰寵編隊　%d / %d　·　混搭不同稀有度"%[MetaProgress.pet_lineup().size(),MetaProgress.pet_capacity()],_open_pet_party,true).name="PetParty"
			for pets in [false,true]:
				var ticket:=BOOK.credits(MetaProgress.wardrobe,pets,MetaProgress.gacha_total_pulls)
				var n:=BOOK.available(MetaProgress.wardrobe,pets).size()
				var title:="戰寵" if pets else "英雄"
				var prompt:="抽"+title+"　·　免費 %d 次　未取得的 %d 位機率相同" % [ticket,n]
				if n==0:
					prompt=title+"已集滿"
				elif ticket==0:
					prompt="再召喚 %d 次可抽%s" % [10-MetaProgress.gacha_total_pulls%10,title]
				_button(pages,prompt,_draw_one.bind(pets),ticket>0).disabled=ticket==0
				var row:=HBoxContainer.new()
				pages.add_child(row)
				var key:="pet" if pets else "hero"
				for i in (range(3,6) if pets else range(3)):
					var owned:bool=MetaProgress.wardrobe.owned.has(i)
					var active:bool=suit[key]==i
					var btn:=_button(row,BOOK.NAMES[i]+"\n"+("卸下" if active else "出戰" if owned else "未取得"),_wear.bind(key,-1 if active else i),active)
					_illustrate(btn,BOOK.card(i),true)
					btn.disabled=not owned or locked
					btn.add_theme_font_size_override("font_size",13)
			_label(pages,"星契只支援單人冒險，保留原職業技能。",GOLD)
			for i in 6:
				_label(pages,BOOK.NAMES[i]+"　"+BOOK.TRAITS[i],BOOK.COLORS[i%3],14)
		1:
			var weapon := _button(pages,"武器　·　"+["職業預設","長劍","法杖","破城重武","夜刃"][suit.weapon],_wear.bind("weapon",(suit.weapon+1)%5),true)
			weapon.disabled=locked
			if suit.weapon>0:
				weapon.icon=ICONS.part(11+suit.weapon)
				weapon.custom_minimum_size.y=52
			_button(pages,"染色　·　"+BOOK.DYE_NAMES[suit.dye],_wear.bind("dye",(suit.dye+1)%5)).disabled=locked
			for key in ["crown","wings"]:
				var row:=HBoxContainer.new()
				pages.add_child(row)
				_button(row,"頭冠" if key=="crown" else "背翼",_wear.bind(key,-1),suit[key]<0).disabled=locked or suit[key]<0
				for i in 3:
					var owned:bool=MetaProgress.wardrobe.owned.has(i) or MetaProgress.wardrobe.owned.has(i+3)
					var b:=_button(row,BOOK.THEMES[i] if owned else "未取得",_wear.bind(key,i),suit[key]==i)
					_illustrate(b,BOOK.piece(i,key=="wings"),false)
					b.disabled=not owned or locked
			_label(pages,"取得同系列的英雄或戰寵即可解鎖。點頭冠或背翼可卸下。",GOLD,14)
		2:
			_gear_page(locked)

func _gear_page(locked: bool) -> void:
	# Build each slot once, in stable catalogue order regardless of acquisition order.
	var options:={"core":[],"guard":[],"boots":[]}
	var equipped:={}
	var current := GameManager.run_gear_levels if GameManager.game_running else MetaProgress.gear_levels_for_run(MetaProgress.saved_run_snapshot)
	for item in POOL.all_338_codex_items():
		if item.get("category")!="gear" or MetaProgress.relic_levels.get(item.id,0)<=0:
			continue
		options[item.slot].append(item)
		if MetaProgress.gacha_gear_equipped.has(item.id):
			equipped[item.slot]=item.name
	for slot in SLOT:
		gear_rows[slot] = _label(pages,SLOT[slot]+"　·　"+str(equipped.get(slot,"未裝備")),GOLD,16)
		for item in options[slot]:
			var active:=MetaProgress.gacha_gear_equipped.has(item.id)
			var title:="%s　%s　%s　★%d\n%s" % ["卸下" if active else "裝備",item.rarity,item.name,MetaProgress.relic_levels[item.id],_gear_stats(item)]
			if locked and active and current.get(item.id) != null and current[item.id] != MetaProgress.relic_levels[item.id]:
				title += "\n本局 ★%d，升星效果下局生效" % current[item.id]
			_button(pages,title,_gear.bind(item.id),active).disabled=locked
	_label(pages,"從召喚取得祈願裝備。戰鬥中取得的裝備只在當場生效。",SEA,14)

func _inspect_slot(slot: String) -> void:
	_page(2)
	await get_tree().process_frame
	if is_inside_tree() and tab == 2 and is_instance_valid(gear_rows.get(slot)):
		scroll.ensure_control_visible(gear_rows[slot])
		scroll.scroll_vertical = int(gear_rows[slot].position.y)

func _open_armory() -> void:
	load("res://scripts/ui/armory_board.gd").present(get_tree())
	queue_free()

func _show_slots(profile: Dictionary) -> void:
	_clear(slots)
	var worn:Dictionary=MetaProgress.armory.equipped()
	for slot in SLOT:
		if worn.has(slot):
			var piece:=_button(slots,"",_open_armory,true)
			piece.name="Worn_"+slot
			piece.custom_minimum_size=Vector2(44,44)
			piece.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
			piece.add_theme_constant_override("icon_max_width",36)
			piece.icon=preload("res://scripts/services/armory_art.gd").icon(worn[slot].definition_id)
			piece.tooltip_text=SLOT[slot]+"　"+worn[slot].name
			piece.accessibility_name=piece.tooltip_text
			piece.set_meta("equipped_id",worn[slot].definition_id)
			continue
		var id := str(profile[slot+"_id"])
		var tier := -1
		if id != "":
			tier = ["N","R","SR","SSR","SSS"].find(profile[slot+"_rarity"])
		var b := _button(slots,"",_inspect_slot.bind(slot),tier>=0)
		b.custom_minimum_size = Vector2(44,44)
		b.name = "Worn_" + slot
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width",36)
		b.icon = ICONS.worn(slot,id)
		if tier<0:
			b.add_theme_color_override("icon_normal_color",Color(0.60,0.66,0.76,0.38))
		b.tooltip_text = SLOT[slot]+"　"+(str(POOL.relic(id).name) if tier>=0 else "未裝備")
		b.accessibility_name = b.tooltip_text
		b.set_meta("equipped_id",id)

func _gear_stats(item: Dictionary) -> String:
	# Show this piece's actual contribution before global player stat caps.
	var bonus:=POOL.aggregate_bonuses([item.id],MetaProgress.relic_levels)
	var affix: Variant=MetaProgress.relic_affixes.get(item.id)
	if affix is Dictionary and bonus.has(affix.get("stat")):
		bonus[affix.stat]+=float(affix.get("value",0.0))
	var parts:=PackedStringArray()
	for key in STATS:
		var amount:=float(bonus[key])
		if is_zero_approx(amount):
			continue
		var number:=String.num(amount if key=="pickup" else amount*100,2).trim_suffix(".0")
		if key!="pickup":
			number+="%"
		parts.append(STATS[key]+(" +" if amount>0 else " ")+number)
	var details:="、".join(parts)
	if item.has("extra_skill_name"):
		var skill:=str(item.get("desc","")).get_slice("｜",1)
		details+="\n"+(str(item.extra_skill_name) if skill.is_empty() else skill)
	return details

func _gear(id: String) -> void:
	if MetaProgress.gear_loadout_locked():
		hint.text=RUN_LOCK
		return
	var item:=POOL.relic(id)
	if item.get("category")!="gear" or not MetaProgress.toggle_equip_relic(id):
		hint.text="無法更新裝備"
		return
	var action:="已裝備" if MetaProgress.gacha_gear_equipped.has(id) else "已卸下"
	_refresh(action+"　"+item.name)

func _draw_one(pets: bool) -> void:
	var i:=MetaProgress.draw_oath(pets)
	if i<0:
		hint.text="無法抽取，請確認召喚進度。"
		return
	var action:="完成冒險後才能出戰。" if MetaProgress.has_saved_run() else "點出戰即可使用。"
	_refresh("取得 "+BOOK.NAMES[i]+"　"+BOOK.TRAITS[i]+"。"+action)
	card.texture=BOOK.card(i)
	card.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.modulate=Color.WHITE
	model.hide()
	if is_instance_valid(partner):
		partner.hide()
	intro=1.55

func _open_pet_party() -> void:
	var board:CanvasLayer=load("res://scripts/ui/pet_party_board.gd").present(get_tree())
	board.tree_exiting.connect(_refresh.bind("已返回星契。"),CONNECT_ONE_SHOT)

func _wear(key: String,value: int) -> void:
	if MetaProgress.has_saved_run():
		hint.text=RUN_LOCK
		return
	if not MetaProgress.wear_piece(key,value):
		hint.text=MetaProgress.pet_party_note if key=="pet" else "尚未解鎖或無法保存。"
		return
	var note:String="已保存　·　"+CLASSES[BOOK.ROLES.find(MetaProgress.captain_path)]
	if key in ["hero","pet"]:
		if value>=0:
			note=BOOK.NAMES[value]+"　"+BOOK.TRAITS[value]
		elif suit[key]>=0:
			note="已卸下　"+BOOK.NAMES[suit[key]]
	_refresh(note)
	_demo()

func _preview() -> void:
	intro=0
	walk_button.text = "走路"
	for node in [model,partner]:
		if is_instance_valid(node):
			left.remove_child(node)
			node.queue_free()
	partner=null
	var role:=str(MetaProgress.captain_path)
	var id:=BOOK.ROLES.find(role)
	card.texture=BOOK.card(suit.hero if suit.hero>=0 else id)
	card.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	card.modulate=Color(0.64,0.76,0.95,0.36)
	caption.text=CLASSES[id]+("　·　"+BOOK.NAMES[suit.hero] if suit.hero>=0 else "")
	model=AnimatedSprite2D.new()
	left.add_child(model)
	model.z_index=1
	model.sprite_frames=FRAMES.get_sprite_frames(BOOK.FORMS[suit.hero] if suit.hero>=0 else BASE[id])
	model.play(&"idle")
	model.animation_finished.connect(_recover.bind(model))
	var doll:=DOLL.new()
	doll.tint=Color(str(MetaProgress.get_equipped_skin().get("tint","ffffff")))
	var profile := EQUIP.resolve_from_meta(MetaProgress)
	doll.bind(model,role,suit,profile)
	_show_slots(profile)
	if suit.pet>=3:
		partner=PET.new()
		left.add_child(partner)
		partner.z_index=36
		partner.setup(null,suit)
	_pose()

func _pose() -> void:
	if not is_instance_valid(model):
		return
	slots.visible = left.size.x >= 194 and left.size.y >= 154
	slots.size = Vector2(44,142)
	slots.position = Vector2(left.size.x-49,(left.size.y-142)*0.5)
	var art_width := left.size.x - (46 if slots.visible else 0)
	var padded: bool = suit.wings>=0 or suit.crown>=0 or suit.pet>=3
	var zoom:=minf(art_width/(148.0 if padded else 118.0),left.size.y/(155.0 if padded else 125.0))
	if suit.hero<0:
		model.transform=DOLL.preview_transform(Vector2(art_width,left.size.y))
		zoom=model.scale.y
	else:
		model.position=Vector2(art_width*0.48,left.size.y*0.49)
		model.scale=Vector2.ONE*zoom
	if is_instance_valid(partner):
		partner.position=model.position+Vector2(40,43 if suit.hero<0 else 53)*zoom
		partner.scale=Vector2.ONE*zoom*0.86

func _recover(unit: AnimatedSprite2D) -> void:
	if unit==model:
		unit.play(&"idle")

func _process(delta: float) -> void:
	if intro>0:
		intro-=delta
		if intro<=0:
			_preview()

func _demo() -> void:
	if intro>0:
		_preview()
	walk_button.text = "走路"
	model.stop()
	model.play(&"attack")

func _walk() -> void:
	if intro>0:
		_preview()
	var walking := model.animation != &"walk"
	model.play(&"walk" if walking else &"idle")
	walk_button.text = "站立" if walking else "走路"
