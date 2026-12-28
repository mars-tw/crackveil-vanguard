extends RefCounted
## 持有人每幀在 class_skills.tick(dt) 後呼叫 tick(dt)，不自行計算傷害或走位。
const VIEW := preload("class_view.gd")
const SOLDIER := {
	"id":"skeleton", "body":"res://art/r3/models/skeleton.glb",
	"anims":"res://art/r3/models/skeleton.json", "model_scale":1.0,
	"speed":5.5, "lamp_col":[.52,1.0,.78]
}
var hero:Node2D
var units:Dictionary = {}

func _init(actor:Node2D,skills:RefCounted) -> void:
	hero = actor
	skills.connect("soldier",_update_pose)

func _drop(uid:int) -> void:
	var row:Dictionary = units.get(uid,{})
	if is_instance_valid(row.get("node")):
		row.node.queue_free()
	units.erase(uid)

func _update_pose(uid:int,clip:String,at:Vector2,face:Vector2) -> void:
	if clip == "":
		_drop(uid)
		return
	if not units.has(uid):
		var look := VIEW.new()
		look.job = SOLDIER
		look.yaw = atan2(face.x,-face.y)
		look.quality = .8
		look.cast_px = 128
		hero.room.stage.add_child(look)
		look.setup(hero.room,hero)
		units[uid] = {"node":look,"clip":""}
	var row:Dictionary = units[uid]
	row.at = at
	row.face = face
	if row.clip != clip:
		row.clip = clip
		row.node.play(clip,1.0,0.0 if clip == "spawn" else .08)

func tick(dt:float) -> void:
	# 召喚後起身的前 21 格沒有位置更新，仍要讓骨架往下播。
	for uid in units.keys():
		var row:Dictionary = units[uid]
		if not is_instance_valid(row.node) or row.node.room != hero.room:
			_drop(uid)
			continue
		row.node.pixel_scale = hero.look.pixel_scale
		row.node.place(row.at,row.face,dt,row.clip == "attack_1")

func clear() -> void:
	for uid in units.keys():
		_drop(uid)
