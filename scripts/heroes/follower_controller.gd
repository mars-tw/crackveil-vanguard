extends Node

@export var arrival_distance: float = 8.0
@export var catchup_distance: float = 120.0

var hero: Node2D = null
var squad_manager: Node = null
var formation_index: int = 1


func _ready() -> void:
	add_to_group("hero_controllers")


func setup(hero_node: Node2D, manager: Node, slot_index: int) -> void:
	hero = hero_node
	squad_manager = manager
	formation_index = slot_index


# R55: push overlapping followers apart while they catch their slot. A settled
# ring already has a chord of 96, wider than this radius, so the push is zero
# there and the slot radii stay 96 / 158.
const SEPARATION_RADIUS := 42.0
const SEPARATION_PUSH := 18.0

func _physics_process(_delta: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if squad_manager == null or not is_instance_valid(squad_manager):
		return
	if not squad_manager.has_method("get_formation_world_position"):
		return

	var target_position: Vector2 = _clamp_ring_goal(_separated_goal(squad_manager.get_formation_world_position(formation_index)))
	var to_target: Vector2 = target_position - hero.global_position
	var distance: float = to_target.length()

	if distance <= arrival_distance:
		hero.set_desired_velocity(Vector2.ZERO)
		return

	var max_speed: float = float(hero.get("move_speed")) * (1.0 + clamp(distance / catchup_distance, 0.0, 0.35))
	if squad_manager.has_method("get_follower_speed_multiplier"):
		# Formation speed is already applied in Hero._movement_multiplier; only the scout bonus is extra here.
		max_speed *= float(squad_manager.get_follower_speed_multiplier()) / maxf(0.01, float(squad_manager.get_formation_speed_multiplier()))
	# R68: Smooth proportional arrival damping eliminates bang-bang jitter around formation slots.
	var slow_factor := clampf((distance - arrival_distance) / 36.0, 0.0, 1.0)
	hero.set_desired_velocity(to_target.normalized() * (max_speed * slow_factor))

func _separated_goal(goal: Vector2) -> Vector2:
	if not squad_manager.has_method("get_members"):
		return goal
	var push := Vector2.ZERO
	for other in squad_manager.get_members():
		if other == hero or not is_instance_valid(other) or other.get("is_alive") == false:
			continue
		var away: Vector2 = hero.global_position - other.global_position
		var dist := away.length()
		if dist < 0.01:
			away = Vector2.RIGHT
			dist = 0.01
		if dist >= SEPARATION_RADIUS:
			continue
		push += away.normalized() * (SEPARATION_RADIUS - dist) / SEPARATION_RADIUS * SEPARATION_PUSH
	return goal + push

# Keep a separated goal inside the slot's own ring so cover (distance <= 96)
# and the outer ring (158) do not move.
func _clamp_ring_goal(goal: Vector2) -> Vector2:
	if str(squad_manager.get("formation_id")) != "ring":
		return goal
	if not squad_manager.has_method("get_formation_local_offset"):
		return goal
	var squad_leader: Node2D = squad_manager.get("leader")
	if squad_leader == null or not is_instance_valid(squad_leader):
		return goal
	var slot_len: float = squad_manager.get_formation_local_offset(formation_index).length()
	if slot_len < 1.0:
		return goal
	var from_leader: Vector2 = goal - squad_leader.global_position
	if from_leader.length() <= slot_len:
		return goal
	return squad_leader.global_position + from_leader.normalized() * slot_len
