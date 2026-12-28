extends Control
## 掛在選關頁的 sheet，隨 clear_page 一起釋放。只載入目前所選的起始造型。
const AVATAR := preload("res://scripts/actors/avatar.gd")
const ART := preload("res://art/r3/selection/thresholds.png")
const FRAMING := preload("res://art/r3/selection/thresholds.gdshader")
const SHADOW := preload("res://art/fx/glow.png")
const SERIF := preload("res://fonts/serif.ttf")
const SANS := preload("res://fonts/sans.ttf")
const ORDER := ["vanguard", "necromancer", "storm"]
const EDGE := [Color("ffac65"), Color("76ebbc"), Color("91cdff")]
const KEY := [Color("ffe2c9"), Color("f9e8d1"), Color("dde8ff")]
const ACCENT := [Color("f3a251"), Color("4bdba4"), Color("b4e7ff")]
const TURN := [15.0, -15.0, 14.0]
const MODEL_HEIGHT := [2.54, 2.65, 2.84]
var slot: int
var lens := Camera3D.new()
var screen := SubViewport.new()
var actor: Node3D
var skel: Skeleton3D
var player: AnimationPlayer
var light := OmniLight3D.new()
var elapsed := 0.0
var period := 0.0
var layers: Array = []
var previous: Array[Quaternion] = []

func mount(sheet: Control, job: Dictionary, view: Vector2, pad := Vector2.ZERO) -> void:
	slot = ORDER.find(job.get("id", ""))
	if slot < 0 or not ResourceLoader.exists(job.get("body", "")):
		free()
		return
	name = "ClassStage"
	size = view
	mouse_filter = MOUSE_FILTER_IGNORE
	sheet.add_child(self)

	var left := view.x - 762.0
	var margin := clampf(pad.x, 0.0, left * 0.16)
	# The job comparison panel occupies y=16..148. Reserve it before framing the model.
	var top := 156.0
	var frame := Vector2(left - margin, view.y - top - 14.0)
	var backdrop := _image(ART, view)
	var mat := ShaderMaterial.new()
	mat.shader = FRAMING
	mat.set_shader_parameter("slot", float(slot))
	mat.set_shader_parameter("screen_px", view)
	mat.set_shader_parameter("stage_width", left)
	backdrop.material = mat
	screen.size = Vector2i(frame.round())
	screen.own_world_3d = true
	screen.transparent_bg = true
	screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	screen.msaa_3d = Viewport.MSAA_2X
	screen.handle_input_locally = false
	add_child(screen)
	var portrait := _image(screen.get_texture(), frame)
	portrait.position = Vector2(margin, top)
	var center := (left + margin) * 0.5
	_caption(job.title, SANS, 20, EDGE[slot], Vector2(center, view.y * 0.867))
	_caption(job.name, SERIF, 39, Color("ffeed1"), Vector2(center, view.y * 0.925))
	_light_stage(frame)
	_dress(job)
	_pose(0.0)

func _image(map: Texture2D, bounds: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = bounds
	image.texture = map
	add_child(image)
	return image

func _caption(title: String, font: Font, pixels: int, ink: Color, center: Vector2) -> void:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = title
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .9))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 4)
	add_child(label)
	label.size = label.get_minimum_size()
	label.position = (center - label.size * .5).round()

func _light_stage(frame: Vector2) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c0cce7")
	env.ambient_light_energy = .57
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	lens.environment = env
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = maxf(MODEL_HEIGHT[slot], 1.69 * frame.y / frame.x)
	var aim := Vector3(0.0, lens.size * .302, 0.0)
	lens.position = aim + Vector3(0, .98, 8.0)
	screen.add_child(lens)
	lens.look_at(aim)
	lens.current = true
	var sun := DirectionalLight3D.new()
	sun.light_color = KEY[slot]
	sun.light_energy = 1.53
	sun.rotation_degrees = Vector3(-34, -29, 0)
	screen.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.light_color = EDGE[slot]
	rim.light_energy = 2.38
	rim.rotation_degrees = Vector3(-16, 141, 0)
	screen.add_child(rim)
	light.light_color = ACCENT[slot]
	light.omni_range = .96
	light.omni_attenuation = 1.35
	screen.add_child(light)
	var shadow := Sprite3D.new()
	shadow.texture = SHADOW
	shadow.modulate = Color(.012, .008, .021, .96)
	shadow.pixel_size = 2.04 / SHADOW.get_width()
	shadow.scale.y = .64
	shadow.rotation_degrees.x = -90.0
	screen.add_child(shadow)

func _dress(job: Dictionary) -> void:
	if slot == 0:
		var captain := AVATAR.new()
		actor = captain
		screen.add_child(actor)
		captain.base_path = job.body
		captain.build()
		for key in job.own:
			captain.equip(job.own[key])
		captain.equip("w_base01")
		# 選角室沒有戰場探針，保留隊長裝備實際色圖、法線、金屬與粗糙度。
		for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				var old := part.get_active_material(i) as ShaderMaterial
				if not old:
					continue
				var m := ORMMaterial3D.new()
				m.albedo_texture = old.get_shader_parameter("col_tex")
				m.orm_texture = old.get_shader_parameter("orm_tex")
				m.normal_texture = old.get_shader_parameter("nrm_tex")
				m.normal_enabled = m.normal_texture != null
				if old.shader == captain.CUT:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m.cull_mode = BaseMaterial3D.CULL_DISABLED
				part.set_surface_override_material(i, m)
		captain.play("stand", 0.0)
		skel = captain.skel
		player = captain.player
		# 壓低刀肩，左臂護燈，視線回正。
		layers = [["spine_02", Vector3(3,-4,-3), Vector3(.6,1,0)],
			["head", Vector3(-3,-8,3), Vector3(-.5,.6,0)],
			["upperarm_l", Vector3(-8,-5,5), Vector3(-2,0,2)],
			["lowerarm_l", Vector3(-21,-11,6), Vector3(-3,2,1)],
			["upperarm_r", Vector3(6,0,-4), Vector3(0,1,0)]]
	else:
		actor = (load(job.body) as PackedScene).instantiate() as Node3D
		screen.add_child(actor)
		skel = actor.find_children("*", "Skeleton3D", true, false)[0]
		player = actor.find_children("*", "AnimationPlayer", true, false)[0]
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play("idle", 0.0)
		if slot == 1:
			# 右手杖靠肩，左手舉冊引魂，兜帽偏向咒書。
			layers = [["spine_02", Vector3(3,7,-5), Vector3(1.3,1,0)],
				["head", Vector3(6,14,6), Vector3(-2,2,1)],
				["upperarm_r", Vector3(4,0,4), Vector3(1,0,1)],
				["lowerarm_r", Vector3(9,0,2), Vector3(0,0,1)],
				["upperarm_l", Vector3(-10,7,8), Vector3(-1,3,1)],
				["lowerarm_l", Vector3(-11,-7,1), Vector3(-5,0,1)],
				["prop_l", Vector3(0,-16,10), Vector3(1,3,0)]]
		else:
			# 雷杖高舉，胸廓後展，另一手平伸托球，兩邊肩線高低交錯。
			layers = [["spine_02", Vector3(-5,-4,4), Vector3(1,0,1)],
				["head", Vector3(2,-10,-6), Vector3(1,-1,0)],
				["upperarm_r", Vector3(-11,0,-16), Vector3(-2,1,0)],
				["lowerarm_r", Vector3(-8,3,12), Vector3(-2,0,1)],
				["prop_r", Vector3(0,0,-13), Vector3(1,0,2)],
				["upperarm_l", Vector3(-1,9,-1), Vector3(0,1,0)],
				["lowerarm_l", Vector3(25,17,0), Vector3(-3,0,0)]]
	actor.rotation_degrees.y = TURN[slot]
	actor.position.x = [.085, .01, .09][slot]
	period = player.current_animation_length
	for layer in layers:
		layer[0] = skel.find_bone(layer[0])
		previous.append(Quaternion.IDENTITY)

func _process(dt: float) -> void:
	if player and is_visible_in_tree():
		_pose(dt)

func _pose(dt: float) -> void:
	# 還原未疊加的關節後才取下一格，避免 GLB 被最佳化成單一鍵的骨頭逐幀累積偏轉。
	if elapsed > 0.0 or dt > 0.0:
		for i in layers.size():
			if layers[i][0] >= 0:
				skel.set_bone_pose_rotation(layers[i][0], previous[i])
	elapsed = fmod(elapsed + dt, period)
	player.seek(elapsed, true)
	var phase := TAU * elapsed / period
	for i in layers.size():
		var row: Array = layers[i]
		var b: int = row[0]
		if b < 0:
			continue
		previous[i] = skel.get_bone_pose_rotation(b)
		var degrees: Vector3 = row[1] + row[2] * sin(phase - .26 * i)
		var offset := Basis.from_euler(degrees * PI / 180.0)
		var frame := skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.orthonormalized()
		var delta := (frame.inverse() * offset * frame).get_rotation_quaternion()
		skel.set_bone_pose_rotation(b, (delta * previous[i]).normalized())
	if slot == 0:
		actor._stay_up()
		for tail in actor.tails.values():
			tail.ground = 0.0
			tail.lantern = actor.wick()
			tail.tick(minf(dt, .04))
		light.position = actor.wick() + Vector3(.08,0,.09)
	else:
		var id := skel.find_bone("prop_l" if slot == 1 else "tip_r")
		light.position = skel.global_transform * skel.get_bone_global_pose(id).origin + Vector3(0, .06, .08)
	light.light_energy = (1.22 if slot == 2 else .83) * (1.0 + .21 * sin(2 * phase))
