extends Resource
## A project-owned fitting preset. Duplicate the .tres, then change proportions,
## assign an IMG sheet, motion keys and item regions independently.
const LIB:=preload("res://scripts/player/rig_library.gd")
@export_group("Character")
@export var character_id:String="training_dummy"
@export_enum("broad","lean") var base_body:String="broad"
@export var proportions:Dictionary={}
@export var body_sheet:Texture2D
@export var body_rects:Array[Rect2]=[]
@export_group("Job")
@export_enum("captain","necromancer","storm") var base_job:String="captain"
@export var job_id:String=""
@export var motion:Dictionary={}
@export_group("Outfit")
@export var item_sheet:Texture2D
@export var pieces:Array[Dictionary]=[]
@export var outfit:Dictionary={}
@export var face_left:bool=false
@export_enum("idle","walk","attack","hurt","death") var initial_action:String="idle"

func install(rig:Node2D) -> bool:
	if character_id.is_empty() or not LIB.JOBS.has(base_job) or not LIB.BODIES.has(base_body) or initial_action not in rig.MOTIONS:return false
	var lib:=LIB.new()
	if not lib.add_body(character_id,base_body,proportions,body_sheet,body_rects):return false
	var active_job:=base_job
	if not job_id.is_empty():
		var profile:Dictionary=LIB.JOBS[base_job].duplicate(true)
		for key in motion:
			if not profile.has(key):return false
			profile[key]=motion[key]
		if not lib.add_job(job_id,profile):return false
		active_job=job_id
	elif not motion.is_empty():return false
	for piece in pieces:
		if not piece.has_all(["id","slot","rect","pivot","size"]):return false
		if not piece.id is String or not piece.slot is String or not piece.rect is Rect2 or not piece.pivot is Vector2 or not piece.size is Vector2:return false
		if not piece.get("offset",Vector2.ZERO) is Vector2 or typeof(piece.get("rotation",0.0)) not in [TYPE_INT,TYPE_FLOAT]:return false
		if not lib.add_piece(piece.id,piece.slot,item_sheet,piece.rect,piece.pivot,piece.size,piece.get("offset",Vector2.ZERO),piece.get("rotation",0.0)):return false
	for slot in outfit:
		if not slot is String or not outfit[slot] is String or not lib.accepts(slot,outfit[slot]):return false
	# Nothing above changes the actor. Reject bad profiles without disturbing
	# its prior appearance or animation.
	var previous:RefCounted=rig.library
	rig.library=lib
	if not rig.configure(character_id,active_job,outfit):
		rig.library=previous
		return false
	rig.face_left(face_left)
	rig.play_motion(initial_action)
	return true
