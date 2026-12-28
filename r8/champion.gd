extends Node2D
## 角色位置就是腳底，只有骨架轉向。由玩家控制器決定這一招打到誰。
const Captain = preload("res://scripts/actors/avatar.gd")
const DRESS := [
	"lamp_face", "lamp_hair", "lamp_vest", "lamp_pants", "lamp_coat",
	"lamp_arm", "lamp_boots", "lamp_strap", "lamp_belt", "lamp_light", "w_base01"
]
const CAPTAIN_CLIPS := {
	"idle":"stand", "walk":"run", "attack":"atk1", "skill":"skill",
	"hurt":"hurt", "death":"fall", "dodge":"dodge"
}
const CASTER_CLIPS := {
	"idle":"idle", "walk":"run", "attack":"attack_1",
	"hurt":"hurt", "death":"death", "dodge":"dodge"
}

const CONTACT := {
	"vanguard":{"attack":0.14 * 1.6, "skill":0.36 * 1.4},
	"necromancer":{"attack":6.0 / 30, "skill":12.0 / 30},
	"storm":{"attack":6.0 / 30, "skill":8.0 / 30}
}
const IMPACT := 0.4
const LENS_HEIGHT := 3.62
const PITCH := -0.29
const FOCUS := 0.92

var _view: SubViewport
var _body: Node3D
var _captain: Captain
var _player: AnimationPlayer
var _job := ""
var _clip := ""
var _source_length := 0.0
var _duration := 0.0
var _elapsed := 0.0
var _loop := false

func setup(job: String) -> void:
	if not CONTACT.has(job):
		push_error("找不到職業 " + job)
		return
	if not _view:
		_stage()
	elif _body:
		_body.free()
	_captain = null
	_job = job
	_clip = ""
	if job == "vanguard":
		_captain = Captain.new()
		_body = _captain
		_view.add_child(_body)
		_captain.shared = {
			"moon_on":0.0,
			"amb":PackedVector3Array([
				Vector3(.19,.21,.26), Vector3(.14,.18,.23),
				Vector3(.24,.28,.36), Vector3(.09,.07,.06),
				Vector3(.25,.22,.21), Vector3(.16,.19,.24)
			])
		}
		_captain.build()
		for item in DRESS:
			_captain.equip(item)
		_player = _captain.player
	else:

		var scene := load("res://art/r3/models/%s.glb" % job) as PackedScene
		_body = scene.instantiate() as Node3D
		_view.add_child(_body)
		_player = _body.find_children("*", "AnimationPlayer", true, false)[0]
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for part: MeshInstance3D in _body.find_children("*","MeshInstance3D",true,false):
			part.extra_cull_margin = 2.0
	pose("idle", true, 0.0)

func _stage() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(480,384)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.positional_shadow_atlas_size = 0
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_view.msaa_3d = Viewport.MSAA_2X
	add_child(_view)
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = LENS_HEIGHT
	lens.rotation.x = PITCH
	lens.position = Vector3.UP * FOCUS + lens.basis.z * 7.0
	lens.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.72,.80,.98)
	env.ambient_light_energy = .56
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	lens.environment = env
	_view.add_child(lens)
	_light(Vector3(-34,25,0), Color(1,.89,.74), 1.42)
	_light(Vector3(-24,-140,0), Color(.46,.72,1), 2.16)
	var card := Sprite2D.new()
	card.texture = _view.get_texture()
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	card.position.y = -FOCUS * cos(PITCH) * _view.size.y / LENS_HEIGHT
	add_child(card)

func _light(angles: Vector3, color: Color, power: float) -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = angles
	key.light_color = color
	key.light_energy = power
	_view.add_child(key)

func pose(clip: String, face_right: bool, seconds: float) -> void:
	if not _player or not CAPTAIN_CLIPS.has(clip):
		return
	_body.rotation.y = deg_to_rad(57.0 if face_right else -57.0)
	var anim: String = CAPTAIN_CLIPS[clip]
	if not _captain:
		if clip == "skill":
			anim = "skill_4" if _job == "necromancer" else "skill_1"
		else:
			anim = CASTER_CLIPS[clip]
	var src := _player.get_animation(anim)
	_source_length = src.length
	_duration = seconds if seconds > 0.0 else src.length
	if _clip == clip and _loop:
		return
	_clip = clip
	_elapsed = 0.0
	_loop = clip in ["idle", "walk"]
	src.loop_mode = Animation.LOOP_LINEAR if _loop else Animation.LOOP_NONE
	_player.play(anim, 0.04)
	_player.seek(0.0, true)

func _source_time(fraction: float) -> float:
	if _clip != "attack" and _clip != "skill":
		return _source_length * fraction
	var at: float = CONTACT[_job][_clip]
	if fraction < IMPACT:
		return at * fraction / IMPACT
	return lerpf(at, _source_length, (fraction - IMPACT) / (1.0 - IMPACT))

func _process(delta: float) -> void:
	advance(delta)

## 若由主場控時，呼叫 set_process(false) 後改用 advance(dt)。
func advance(delta: float) -> void:
	if not _player or _duration <= 0.0 or not _body.is_visible_in_tree():
		return
	var before := _elapsed
	_elapsed += delta
	if not _loop:
		_elapsed = minf(_elapsed, _duration)
	var step := _source_time(_elapsed / _duration) - _source_time(before / _duration)
	if _loop:
		_elapsed = fmod(_elapsed, _duration)
	if _captain:
		_captain.tick(step)
	elif step > 0.0:
		_player.advance(step)
