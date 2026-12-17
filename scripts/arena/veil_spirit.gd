extends Node2D
## The sprite clock owns the six attack frames. The body is a separate articulated
## drawing, with two independently posed arms, feet, mantle, mask and weapon.
const COLORS := ["76f6ce", "a2bdff", "fed579", "cd9bff", "84f2ff"]
const DARK := Color("10192c")
const BONE := Color("fff5cb")
const ANGLES := [-0.7, -1.46, 0.06, 0.58, 0.38, 0.1]
var index := 0
var actor: AnimatedSprite2D
var birth := 0.0
var tint := Color.WHITE
var previous := ""
var size_factor := 1.0


func bind(unit: AnimatedSprite2D, i: int) -> void:
	actor = unit
	index = i
	tint = Color(COLORS[i])
	size_factor = 1.15 if i == 4 else 1.0
	actor.self_modulate = Color.TRANSPARENT
	actor.add_child(self)
	queue_redraw()


func _process(delta: float) -> void:
	var key := "%s/%d/%s" % [actor.animation, actor.frame, actor.flip_h]
	if birth < 0.6 or key != previous:
		birth += delta
		previous = key
		queue_redraw()


func _ribbon(points: Array, color: Color) -> void:
	var poly := PackedVector2Array(points)
	draw_colored_polygon(poly, color)
	poly.append(poly[0])
	draw_polyline(poly, DARK, 2.2, true)


func _bone(a: Vector2, b: Vector2, color: Color, weight: float) -> void:
	draw_line(a, b, DARK, weight + 4, true)
	draw_line(a, b, color, weight, true)


func _draw() -> void:
	var attacking := actor.animation == &"attack"
	var frame := mini(actor.frame, 5)
	var gait := sin(float(actor.frame) * PI / 4) if actor.animation == &"walk" else 0.0
	var breath := sin(actor.frame * PI / 2) if actor.animation == &"idle" else 0.0
	var turn := -1.0 if actor.flip_h else 1.0
	draw_set_transform(Vector2(0, 35), 0, Vector2(1, 0.32))
	draw_arc(Vector2.ZERO, 31, 0, TAU, 24, tint, 4.0, true)
	if birth < 0.6:
		var p := birth / 0.6
		draw_arc(Vector2.ZERO, 62 - 29*p, 0, TAU, 32, Color(tint, 1.0-p), 5.0)
		for i in 6:
			var foot := Vector2.RIGHT.rotated(i*PI/3+p) * 43
			draw_line(foot, foot + Vector2.UP * (110*p), Color(tint, 1.0-p), 4.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2(turn, 1) * size_factor)
	var shoulder := Vector2(0, -5 + 2*breath)
	var swing := float(ANGLES[frame]) if attacking else -0.15 + gait * 0.24
	for side in [-1.0, 1.0]:
		var knee := Vector2(9*side + gait*side*7, 22 - maxf(0, side*gait)*6)
		_bone(Vector2(6*side, 8), knee, Color("486478"), 8)
		_bone(knee, Vector2(10*side + gait*side*13, 33 - maxf(0, side*gait)*10), BONE, 7)
	for i in 3:
		var x := -12.0 + i*10
		_ribbon([Vector2(x-7, 0), Vector2(x+7, 0), Vector2(x+4, 18), Vector2(x-9+gait*6, 32-i*3), Vector2(x-8,16)], tint.darkened(0.52))
	_ribbon([shoulder+Vector2(-18,-5), shoulder+Vector2(16,-5), Vector2(11,14), Vector2(0,20), Vector2(-13,12)], Color("29344d"))
	_bone(shoulder+Vector2(-11,0), Vector2(-25, 8 - gait*6), tint, 8)
	_bone(Vector2(-25,8-gait*6), Vector2(-15,17-gait*9), BONE, 7)
	draw_circle(Vector2(0,6), 5.5, tint)
	var elbow := shoulder + Vector2(21, 0).rotated(swing+0.55)
	var palm := elbow + Vector2(17, 0).rotated(swing-0.4)
	_bone(shoulder+Vector2(10,0), elbow, tint.darkened(0.2), 9)
	_bone(elbow, palm, BONE, 7)
	var head := shoulder + Vector2(3 + 2*breath, -19)
	_ribbon([head+Vector2(-22,-5), head+Vector2(-11,-23), head+Vector2(10,-21), head+Vector2(22,-5), head+Vector2(15,10), head+Vector2(-18,12)], Color("21304a"))
	for sign_x in [-1.0,1.0]:
		var root := head + Vector2(13*sign_x,-6)
		_ribbon([root+Vector2(-5,0), root+Vector2(9*sign_x, -16-index*2), root+Vector2(5,4)], BONE)
	_ribbon([head+Vector2(-16,-8), head+Vector2(2,-2), head+Vector2(18,-9), head+Vector2(14,7), head+Vector2(3,18), head+Vector2(-12,8)], BONE)
	for sx in [-1.0,1.0]:
		var eye := head + Vector2(3+sx*7,4)
		draw_circle(eye,5,DARK)
		draw_circle(eye,3.2,tint)
	var blade := palm+Vector2(0,-28).rotated(swing)
	if index == 4 or index == 0:
		_bone(palm+Vector2(0,16).rotated(swing),blade,BONE,4)
		draw_arc(blade,15, swing-1.5,swing+1.7,14,tint,6,true)
	else:
		draw_circle(palm,8,tint)
		draw_circle(palm,4,Color.WHITE)
	if attacking and frame <= 3:
		var charge := palm if index != 0 and index != 4 else blade
		var radius := [9,17,30,38][frame] as int
		draw_arc(charge, radius, -PI, PI, 24, Color(tint,0.85 if frame < 3 else 0.4),3,true)
		for j in 4:
			var ray := Vector2.RIGHT.rotated(swing + j*PI/2)
			draw_line(charge+ray*(radius-7),charge+ray*(radius+6),BONE,2.5)
