extends Node2D

# Presentation only: these markers follow actual actors and attack state.
# They never alter target selection, collisions, HP, timing or visibility.
const GOLD:=Color("ffdc82")
const ALLY:=Color("77cdda")
const HOSTILE:=Color("ff6c6b")
const INK:=Color("08121f")
const CLARITY:=preload("res://scripts/vfx/combat_clarity.gd")
var captain_markers:=0
var ally_markers:=0
var attack_origins:=0
# R53: the battle centre carries less. Members no longer wear a head icon (only
# the captain's crown, and the elite and boss name plates, stay); the formation
# ground template is drawn lighter; while a boss or guard is winding up or a
# seal wave is warned or active, a big monster over the squad turns
# see-through and a bright frame marks the captain, so every member and the
# captain's place against the red frame read through the crowd.
const TEMPLATE_ALPHA:=0.7
const TEMPLATE_BUSY_ALPHA:=0.45
const BIG_SEE_THROUGH:=0.4
const BIG_RADIUS:=24.0
const CAPTAIN_FRAME:=Color("f4fbff")
var boss_attacking:=false
var see_through:={}
var ally_head_icons:=0
# R94 A2：隊員的我方腳下圈（青色）。原本只有 player_visual 畫的半弧（1.2 寬、66% 透明），手機上不到 1px。
const ALLY_RING:=Color(0.42,0.92,1.0,0.95)
const ALLY_RING_RADIUS:=24.0
const ALLY_RING_SQUASH:=0.4
const ALLY_RING_WIDTH:=3.0
const ALLY_RING_DROP:=16.0
var ally_floor_rings:=0

func _ready() -> void:
	z_index=95
	tree_exiting.connect(_restore_see_through)

func _process(_delta: float) -> void:
	visible=GameManager.game_running and not GameManager.is_game_over and not GameManager.stage_victory_pending
	_update_centre_focus()
	queue_redraw()

static func is_big(enemy: Node) -> bool:
	return bool(enemy.get("is_boss")) or bool(enemy.get("is_elite")) or int(enemy.get("tactical_min_cycles"))>0 or float(enemy.get("radius"))>=BIG_RADIUS

static func attacking(enemy: Node) -> bool:
	return enemy.get("current_animation_name")==&"attack" or enemy.get("behavior_state")=="windup"

# Presentation only: sprite self_modulate (enemy.gd uses modulate for hits and
# rest colour) and the template node's modulate; no target, HP or timing.
func _update_centre_focus() -> void:
	boss_attacking=false
	if not visible or not is_inside_tree():
		_restore_see_through()
		return
	var director: Node=GameManager.tactical_director
	var relay: Node=director.get("relay") if is_instance_valid(director) else null
	if is_instance_valid(relay) and not bool(relay.get("completed")) and is_instance_valid(relay.get("pressure")):
		var pressure: Node=relay.get("pressure")
		boss_attacking=bool(pressure.get("started")) and str(pressure.get("phase")) in ["warning","active"]
	var big: Array=[]
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get("is_active")!=true or enemy.get("is_dying")==true or not is_big(enemy):continue
		big.append(enemy)
		if (bool(enemy.get("is_boss")) or bool(enemy.get("is_elite")) or int(enemy.get("tactical_min_cycles"))>0) and attacking(enemy):
			boss_attacking=true
	var squad:=CLARITY.squad_screen_area(self).grow(12.0)
	var canvas:=get_viewport().get_canvas_transform()
	var keep:={}
	if boss_attacking and squad.has_area() and not CLARITY.r50_layout:
		for enemy in big:
			var r:=maxf(18.0,float(enemy.get("radius")))*1.6
			var body: Rect2=canvas*Rect2((enemy as Node2D).global_position-Vector2(r,r*1.4),Vector2(r*2.0,r*2.4))
			if body.intersects(squad):
				keep[enemy.get_instance_id()]=weakref(enemy)
				_set_see_through(enemy,BIG_SEE_THROUGH)
	for id in see_through.keys():
		if not keep.has(id):
			var gone=see_through[id].get_ref()
			if gone!=null:_set_see_through(gone,1.0)
	see_through=keep
	var squad_node: Node=GameManager.squad_manager
	var template=squad_node.get("ground_template") if is_instance_valid(squad_node) else null
	if template is CanvasItem and is_instance_valid(template):
		(template as CanvasItem).modulate.a=1.0 if CLARITY.r50_layout else (TEMPLATE_BUSY_ALPHA if boss_attacking else TEMPLATE_ALPHA)

static func _set_see_through(enemy: Node,alpha: float) -> void:
	for key in ["animated_sprite","sprite"]:
		var art=enemy.get(key)
		if art is CanvasItem and is_instance_valid(art):
			(art as CanvasItem).self_modulate.a=alpha

func _restore_see_through() -> void:
	for id in see_through.keys():
		var enemy=see_through[id].get_ref()
		if enemy!=null:_set_see_through(enemy,1.0)
	see_through={}

func probe() -> Dictionary:
	return {"boss_attacking":boss_attacking,"see_through":see_through.size(),"ally_head_icons":ally_head_icons,"allies":ally_markers,"ally_floor_rings":ally_floor_rings}

func _screen_xf() -> Transform2D:
	return get_viewport().get_canvas_transform()*get_global_transform() if is_inside_tree() else Transform2D.IDENTITY

func _on_other_body(member: Node,screen: Rect2) -> bool:
	var squad:=CLARITY.live_members()
	var bodies:=CLARITY.body_screen_rects(self)
	for i in range(mini(squad.size(),bodies.size())):
		if squad[i]!=member and screen.intersects(bodies[i]):
			return true
	return false

func _line(a: Vector2,b: Vector2,color: Color,width: float=2.0) -> void:
	draw_line(a,b,INK,width+3,true)
	draw_line(a,b,color,width,true)

func _draw() -> void:
	CLARITY.begin_covers(self)
	captain_markers=0
	ally_markers=0
	attack_origins=0
	ally_head_icons=0
	ally_floor_rings=0
	if not is_instance_valid(GameManager.squad_manager):return
	for member in GameManager.squad_manager.get_members():
		if not member.is_alive:continue
		var at: Vector2=to_local(member.global_position)
		var above:=at+Vector2(0,-48)
		var head_clear:=not Enemy.label_area_reserved(_screen_xf()*above,12.0)
		# R51: nor on another member standing just above (a crowd on a phone).
		if head_clear and not CLARITY.r50_layout:
			head_clear=not _on_other_body(member,_screen_xf()*Rect2(above-Vector2(10,10),Vector2(20,20)))
		if member==GameManager.player:
			captain_markers+=1
			# Gold floor halo: the captain stays identifiable in a 64px thumbnail
			# without covering face, weapon or the real attack body.
			draw_set_transform(at+Vector2(0,16),0,Vector2(1,0.4))
			draw_arc(Vector2.ZERO,32,0,TAU,40,INK,8,true)
			draw_arc(Vector2.ZERO,32,0,TAU,40,GOLD,4,true)
			draw_set_transform(Vector2.ZERO)
			if CLARITY.recording:
				var halo:=PackedVector2Array()
				for k in range(17):halo.append(at+Vector2(0,16)+Vector2.RIGHT.rotated(TAU*k/16.0)*Vector2(32,12.8))
				CLARITY.rec_line(self,halo,8.0,"identity")
			# A crown and four corner brackets remain distinct from all rings.
			# The crown yields to rule text; the gold floor halo stays.
			if head_clear:
				draw_circle(above,10,INK)
				var crown:=PackedVector2Array([above+Vector2(-8,-3),above+Vector2(-5,5),above+Vector2(5,5),above+Vector2(8,-3),above+Vector2(2,0),above+Vector2(0,-7),above+Vector2(-2,0)])
				draw_colored_polygon(crown,GOLD)
				CLARITY.rec_disc(self,above,10.0,"identity")
			# Opposed gold rails mark the body's sides, even when the crown yields.
			for side in [-1,1]:
				var rail := PackedVector2Array([at+Vector2(side*19,-25),at+Vector2(side*27,-22),at+Vector2(side*29,-10),at+Vector2(side*26,5),at+Vector2(side*19,9)])
				draw_polyline(rail, INK, 8.0, true)
				draw_polyline(rail, GOLD, 4.5, true)
				CLARITY.rec_line(self, rail, 8.0, "identity")
			# R53: while a boss or guard attacks, four bright corners frame the
			# captain's body above the (now see-through) monsters.
			if boss_attacking and not CLARITY.r50_layout:
				var box:=CLARITY.body_local(member).grow(7.0)
				box.position+=at
				for corner in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:
					var sx:=1.0 if corner.x<box.get_center().x else -1.0
					var sy:=1.0 if corner.y<box.get_center().y else -1.0
					var arm:=PackedVector2Array([corner+Vector2(0,12*sy),corner,corner+Vector2(12*sx,0)])
					draw_polyline(arm,INK,7.0,true)
					draw_polyline(arm,CAPTAIN_FRAME,3.5,true)
					CLARITY.rec_line(self,arm,7.0,"identity")
		else:
			ally_markers+=1
			# R94 A2：每位隊員腳下一圈青色（我方），和隊長的金圈同一種語言；
			# 敵人是紅橘外框（enemy_readability.gdshader），混戰時一眼分得出敵我。
			ally_floor_rings+=1
			draw_set_transform(at+Vector2(0,ALLY_RING_DROP),0,Vector2(1,ALLY_RING_SQUASH))
			draw_arc(Vector2.ZERO,ALLY_RING_RADIUS,0,TAU,32,INK,ALLY_RING_WIDTH*2.0,true)
			draw_arc(Vector2.ZERO,ALLY_RING_RADIUS,0,TAU,32,ALLY_RING,ALLY_RING_WIDTH,true)
			draw_set_transform(Vector2.ZERO)
			if CLARITY.recording:
				var ring:=PackedVector2Array()
				for k in range(17):ring.append(at+Vector2(0,ALLY_RING_DROP)+Vector2.RIGHT.rotated(TAU*k/16.0)*Vector2(ALLY_RING_RADIUS,ALLY_RING_RADIUS*ALLY_RING_SQUASH))
				CLARITY.rec_line(self,ring,ALLY_RING_WIDTH*2.0,"identity")
			if not head_clear:continue
			# R53: members wear no head icon (一般隊員不掛名牌); the R4 role icons
			# above every member were the densest marks in the centre.
			if not CLARITY.r50_layout:continue
			ally_head_icons+=1
			draw_circle(above,7,INK)
			CLARITY.rec_disc(self,above,7.0,"identity")
			var id: String=member.hero_id
			if id in ["echo_singer","line_mender","tide_oracle"]:
				_line(above+Vector2(-4,0),above+Vector2(4,0),ALLY)
				_line(above+Vector2(0,-4),above+Vector2(0,4),ALLY)
			elif id=="orbit_guard":
				var shield:=PackedVector2Array([above+Vector2(-5,-4),above+Vector2(5,-4),above+Vector2(4,2),above+Vector2(0,6),above+Vector2(-4,2),above+Vector2(-5,-4)])
				draw_polyline(shield,ALLY,2,true)
			else:
				_line(above+Vector2(-4,4),above+Vector2(0,-4),ALLY)
				_line(above+Vector2(0,-4),above+Vector2(4,4),ALLY)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get("is_active")!=true or enemy.get("is_dying")==true:continue
		if enemy.get("current_animation_name")!=&"attack" and enemy.get("behavior_state")!="windup":continue
		if not bool(enemy.get("is_boss")) and not bool(enemy.get("is_elite")) and int(enemy.get("tactical_min_cycles"))<=0:continue
		attack_origins+=1
		var at: Vector2=to_local(enemy.global_position)
		var direction: Vector2=enemy.pending_attack_direction
		var radius: float=maxf(18,float(enemy.radius))
		var tip:=at+direction*(radius+18)
		_line(tip-direction.rotated(0.6)*9,tip,HOSTILE,2.6)
		_line(tip-direction.rotated(-0.6)*9,tip,HOSTILE,2.6)
		# Broken triangular outline identifies the actual attack's origin,
		# while its original animation and floor footprint stay unobscured.
		for side in [-1,1]:_line(at+direction.orthogonal()*radius*side,at+direction.orthogonal()*(radius+7)*side-direction*7,HOSTILE)
