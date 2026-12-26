extends Node2D

# 大怪擠到隊伍身上、正要出招的時候變半透明，隊員才看得清楚。只改外觀，不影響命中和血量。
const CLARITY:=preload("res://scripts/vfx/combat_clarity.gd")
const BIG_SEE_THROUGH:=0.4
const BIG_RADIUS:=24.0
var boss_attacking:=false
var see_through:={}

func _ready() -> void:
	z_index=95
	tree_exiting.connect(_restore_see_through)

func _process(_delta: float) -> void:
	visible=GameManager.game_running and not GameManager.is_game_over and not GameManager.stage_victory_pending
	_update_centre_focus()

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
	return {"boss_attacking":boss_attacking,"see_through":see_through.size()}
