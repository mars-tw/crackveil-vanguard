extends RefCounted

# Bonus gear is not an SSR card. One uniform, mutually exclusive roll per
# paid-in-game, token, or rewarded pull, independent of the card pity stream.
const PRIZES := preload("res://scripts/services/keepsake.gd")
const LABELS := PRIZES.LABELS
const CATALOG := preload("res://scripts/services/armory_catalog.gd")
const ART := preload("res://scripts/services/armory_art.gd")

static func rate() -> String:
	return "每抽另有 %.2f%% 得耀金、%.2f%% 得赤曜，兩者不會同時出現。連抽、保底和廣告不提高每抽機率。" % [
		100.0*PRIZES.DRAW_GOLD/PRIZES.DRAW_TOTAL,100.0*PRIZES.DRAW_RED/PRIZES.DRAW_TOTAL]

static func color(grade:String) -> Color:
	return Color(PRIZES.COLORS[grade])

static func stream(card_state:int) -> RandomNumberGenerator:
	# Domain-separate the bonus draw without advancing the ordinary card RNG.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("keepsake/summon/v1/%d"%card_state)
	return rng

static func stage(inv:RefCounted, cards:Array, source:String, count_after:int, card_state:int) -> Dictionary:
	if inv.blocked or inv.busy:return {"ok":false}
	var rng:=stream(card_state)
	var draft:Dictionary={}
	for index in cards.size():
		var grade:String=PRIZES.draw_grade(rng.randi_range(0,PRIZES.DRAW_TOTAL-1))
		if grade.is_empty():continue
		if not LABELS.has(grade):return {"ok":false}
		if draft.is_empty():draft=inv.state.duplicate(true)
		var event:="summon/%s/%d/%d"%[source,count_after-cards.size()+1+index,card_state]
		var gear:Dictionary=PRIZES.stage_prize(inv,draft,grade,event)
		if gear.is_empty() or gear.tier!=grade or not gear.favorite or draft.items.has(gear.uid):
			return {"ok":false}
		var destination:="背包"
		if inv.receive(draft,gear,true):
			if gear.uid in draft.mail:destination="待領箱"
		else:
			# Both inventories are full. Preserve this exact roll, including
			# affixes and UID. An unopened bag cannot grant another roll.
			if draft.bag.size()<inv.capacity() or draft.mail.size()<100:return {"ok":false}
			var stage_id:String=CATALOG.item(gear.definition_id).get("source","")
			if inv.stage_no(stage_id)==0:stage_id="moon"
			draft.bags.append({"uid":gear.uid,"tier":grade,"level":gear.level,"source":stage_id,
				"source_index":-1,"pity":false,"event":event,"item":gear})
			destination="獎勵裝備袋"
		cards[index]["bonus_prize"]={"grade":grade,"name":gear.name,"uid":gear.uid,
			"definition_id":gear.definition_id,"destination":destination}
	if not draft.is_empty():draft.revision+=1
	return {"ok":true,"draft":draft}

static func from_card(card:Dictionary) -> Dictionary:
	var prize:Variant=card.get("bonus_prize")
	if not prize is Dictionary or not LABELS.has(prize.get("grade")):return {}
	if not prize.has_all(["name","definition_id","destination","uid"]):return {}
	var def:=CATALOG.item(str(prize.definition_id))
	if def.get("kind")!=prize.grade:return {}
	return prize

static func best(cards:Array) -> Dictionary:
	var chosen:={}
	for card in cards:
		var prize:=from_card(card)
		if prize.is_empty():continue
		chosen=prize
		if prize.grade=="red":break
	return chosen

static func title(prize:Dictionary) -> String:
	return "%s · %s"%[LABELS[prize.grade],prize.name]

static func present(parent:Control,prize:Dictionary) -> void:
	var strip:=HBoxContainer.new()
	strip.name="SummonBonus"
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation",6)
	parent.add_child(strip)
	var icon:=TextureRect.new()
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(44,48)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.texture=ART.icon(prize.definition_id)
	strip.add_child(icon)
	var label:=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.text=title(prize)+"\n額外獲得　"+str(prize.destination)
	label.add_theme_color_override("font_color",color(prize.grade))
	label.add_theme_font_size_override("font_size",14)
	strip.add_child(label)
	strip.accessibility_name=label.text.replace("\n","，")
