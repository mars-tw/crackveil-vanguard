extends Node
const Stages := preload("res://scripts/services/stage_catalog.gd")
const Gacha := preload("res://scripts/services/gacha_catalog.gd")
const Lobby := preload("res://scripts/ui/online_lobby.gd")
const Modes := preload("res://scripts/services/mobile_tuning.gd")
const PHONE := {"mobile_os":false,"ua_mobile":true,"ua_phone":true,"ua_tablet":false,"touch_available":true,"primary_coarse":true,"mouse_available":false}
var errors := 0
var checks := 0
var rewards := 0
var closed := 0

func verify(value: bool, detail: String) -> void:
	checks+=1
	if not value:
		errors+=1
		printerr("R98 FAIL "+detail)

func _ready() -> void:
	call_deferred("_test")

func _test() -> void:
	MetaProgress.save_path="user://rift-qa-r98-%d.cfg" % Time.get_ticks_usec()
	MetaProgress.reset_progress()
	var rng := RandomNumberGenerator.new()
	rng.seed=52
	for tickets in range(11):
		MetaProgress.summon_tickets=tickets
		var quote := MetaProgress.gacha_quote(10)
		verify(quote.tickets==tickets and quote.shards==(10-tickets)*54,"mixed quote")
		MetaProgress.shards=quote.shards
		var draw := MetaProgress.pull_gacha(10,rng)
		verify(draw.ok and draw.tickets_used==tickets and draw.shards_used==quote.shards,"mixed deduction")
		verify(MetaProgress.shards==draw.refund_shards and MetaProgress.summon_tickets==0,"balance")
	MetaProgress.summon_tickets=0
	MetaProgress.shards=15000
	MetaProgress.gacha_pity_sr=4
	MetaProgress.gacha_pity_ssr=14
	MetaProgress.shard_pity_sr=9
	verify(MetaProgress.save_progress(),"save")
	MetaProgress.shard_pity_sr=0
	MetaProgress.load_progress()
	verify(MetaProgress.shard_pity_sr==9,"separate pity persisted")
	var paid := MetaProgress.pull_gacha(1,rng)
	verify(paid.ok and paid.results[0].rarity in ["SR","SSR"],"shard tenth")
	verify(MetaProgress.shard_pity_sr==0 and MetaProgress.gacha_pity_sr==4 and MetaProgress.gacha_pity_ssr==14,"no counter collision")
	MetaProgress.summon_tickets=1
	verify(MetaProgress.pull_gacha(1,rng).results[0].rarity=="SSR","ticket pity remains")
	MetaProgress.summon_tickets=0
	for batch in 12:
		var result := MetaProgress.pull_gacha(10,rng)
		verify(result.ok and result.results.any(func(c):return c.rarity in ["SR","SSR"]),"ten-draw guarantee")
	verify(not MetaProgress.can_pull_gacha(0) and not MetaProgress.can_pull_gacha(1,"bogus"),"invalid pool")
	verify(not MetaProgress.pull_ad_limited_gacha(2,rng,true).ok,"one ad per reward")
	verify(not MetaProgress.consume_ad_channel("invalid"),"no phantom quota")
	var prev:=MetaProgress.ad_rewards_claimed
	var before:=MetaProgress.shards
	verify(MetaProgress.claim_ad_reward("ad_supply_shards").ok,"one box")
	verify(MetaProgress.shards>=before+200 and MetaProgress.ad_rewards_claimed==prev+1,"box accounting")
	verify(not MetaProgress.claim_ad_reward("ad_shards_100x").ok,"alias not repeated")
	var original_path:=MetaProgress.save_path
	MetaProgress.save_path="user://missing-r98-parent/invalid.cfg"
	var quota:=MetaProgress.remaining_ad_quota("revive")
	verify(not MetaProgress.consume_ad_channel("revive") and MetaProgress.remaining_ad_quota("revive")==quota,"quota rollback")
	before=MetaProgress.shards
	var old_pity:=MetaProgress.shard_pity_sr
	var old_bounty=MetaProgress.bounty_progress.duplicate(true)
	verify(not MetaProgress.pull_gacha(1,rng).ok and MetaProgress.shards==before and MetaProgress.shard_pity_sr==old_pity and old_bounty==MetaProgress.bounty_progress,"draw rollback")
	MetaProgress.save_path=original_path
	verify(not AdMobService.allows_ads(0) and not AdMobService.allows_ads(2), "incomplete consent")
	verify(AdMobService.allows_ads(1) and AdMobService.allows_ads(3), "consent cleared")
	var ads:=AdMobService
	ads._request_serial=43
	ads._pending_offer_id="qa"
	ads._pending_on_earned=func(_name):rewards+=1
	ads._pending_on_closed=func():closed+=1
	ads._earned_this_show=false
	ads._showing=true
	ads._on_user_earned_reward(null,42)
	verify(rewards==0,"ignore stale")
	ads._on_user_earned_reward(null,43)
	ads._on_user_earned_reward(null,43)
	ads._on_ad_dismissed(43)
	ads._on_ad_dismissed(43)
	ads._on_user_earned_reward(null,43)
	verify(rewards==1 and closed==1,"deduplicate")
	ads._pending_offer_id="qa"
	ads._waiting_to_show_on_load=true
	ads._pending_on_closed=func():closed+=1
	ads._cancel_wait()
	ads._cancel_wait()
	verify(rewards==1 and closed==2 and ads._pending_offer_id=="","cancel")
	var tickets_before:=MetaProgress.summon_tickets
	for id in Stages.RELAY_TRIALS:
		var row:Array=Stages.RELAY_TRIALS[id]
		var branch:=maxi(0,int(row[1]))
		verify(not MetaProgress.complete_relay_trial(id,branch,row[2]-1,5.0),"kill threshold")
		verify(not MetaProgress.complete_relay_trial(id,branch,row[2],row[3]+1),"deadline")
		if row[1]!=-1:
			verify(not MetaProgress.complete_relay_trial(id,1-branch,row[2],5.0),"path")
		verify(MetaProgress.complete_relay_trial(id,branch,row[2],row[3]),"first completion")
		verify(not MetaProgress.complete_relay_trial(id,branch,row[2],row[3]),"no duplicate")
	MetaProgress.load_progress()
	verify(MetaProgress.summon_tickets==tickets_before+10 and MetaProgress.relay_trials.size()==10,"persistence")
	await _layouts()
	print("R99 checks=",checks," failures=",errors)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(original_path))
	get_tree().quit(1 if errors else 0)

func _layouts() -> void:
	Modes.set_device_hints_override_for_tests(PHONE)
	for dim in [Vector2i(320,568),Vector2i(390,844),Vector2i(568,320),Vector2i(844,390),Vector2i(768,1024)]:
		var view:=SubViewport.new()
		view.disable_3d=true
		view.size=dim
		add_child(view)
		var lobby:=Lobby.new()
		lobby.service.identity_path="user://no-real-profile-r98.dat"
		view.add_child(lobby)
		lobby.service.profile={"id":"pilot","guild":null,"roster":[],"progress":null,"scores":[],"boss":{"tier":1,"hp":5000,"max":5000}}
		for screen in ["entry","home","create","guild","profile","join","room"]:
			if screen=="room":
				lobby.service.peer=WebSocketPeer.new()
				lobby.service.match_state={"players":[{"id":"pilot","online":true},{"id":"other","online":true}],"mode":"duo","wave":1,"left":150000,"result":"","active":true,"actors":[["pilot",120,150,100,120,0,1,1,0,0,0,0,3,0],["other",200,150,100,120,1,-1,1,0,0,0,0,3,0],["e1",500,200,30,30,10,1,0,0,0,0,0,0]],"shots":[],"fx":[],"zones":[]}
			lobby._open(screen)
			for _frame in 5:
				await get_tree().process_frame
			verify(lobby.scr.get_h_scroll_bar().max_value<=lobby.scr.size.x+1,"no horizontal overflow "+str(dim)+screen)
			if screen=="room":
				var field=lobby.field
				verify(field!=null and field.visuals.size()==3,"actors rendered")
				for glyph in "我震波衝刺生命傷害復甦中秒等待重新連線左手移動時靠近自動攻擊0123456789.":
					verify(field.HUD_FONT.has_char(glyph.unicode_at(0)),"battle HUD glyph "+glyph)
				verify(field.reach>=22 and field.size.x>=280,"tap reach")
				verify(field.dash_area.distance_to(field.pulse_area)>2*field.reach,"thumbs separated")
				field._press(2,Vector2(60,80))
				field._drag(2,Vector2(116,80))
				field._press(3,field.dash_area)
				verify(field.direction.x>0.8 and field.dash_tap,"move and dash")
				field._press(4,field.pulse_area)
				field._release_stick()
				verify(field.direction==Vector2.ZERO and field.dash_tap and field.pulse_tap,"right-hand skills survive stick release")
				field.stop_moving()
				verify(field.direction==Vector2.ZERO and not field.dash_tap and not field.pulse_tap,"pause cancels pending skills")
				var ally:Array=lobby.service.match_state.actors[1]
				ally[3]=0
				ally[13]=4200
				field.take_frame(lobby.service.match_state)
				verify(field.assist_hint=="救援中","inside rescue ring")
				ally[1]=450
				field.take_frame(lobby.service.match_state)
				verify(field.assist_hint=="靠近隊友救援","offscreen ally needs assistance")
				ally[3]=120
				ally[13]=0
				field.take_frame(lobby.service.match_state)
				verify(field.assist_hint=="","hint clears on recovery")
				var former:Array[Rect2]=[]
				for spot in [field.dash_area,field.pulse_area,Vector2(field.reach+12,field.size.y-field.reach-7)]:
					var protect:Vector2=Vector2.ONE*(field.reach+5.0)
					former.append(Rect2(field.global_position+spot-protect,2.0*protect))
				lobby.service.match_state.merge({"result":"win","awards":[],"t":23050},true)
				lobby._refresh()
				for _i in 5:
					await get_tree().process_frame
				verify(lobby.result_guard.is_active(),"held finger protected")
				verify(lobby.footer.get_child_count()==2,"two actions")
				for button in lobby.footer.get_children():
					for hot in former:
						verify(not button.get_global_rect().intersects(hot),"result clear of former skills "+str(dim))
				verify(lobby.footer.get_child(0).text=="返回大廳" and lobby.footer.get_child(1).text=="再開新房","exit left, rematch right")
			for button in lobby.base.find_children("*","Button",true,false):
				if not button.is_visible_in_tree():
					continue
				var rect:Rect2=button.get_global_rect()
				verify(rect.size.y>=44 and rect.size.x>=44,"touch "+str(dim)+screen+button.text)
				if button.get_parent()==lobby.footer or button==lobby.back:
					verify(rect.position.y>=0 and rect.end.y<=dim.y+1 and rect.position.x>=0 and rect.end.x<=dim.x+1,"pinned "+str(dim)+screen+str(rect))
		view.queue_free()
		await get_tree().process_frame
