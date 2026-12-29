extends RefCounted
const FLARE := "res://r15/art/impact.webp"
const SPELL := "res://art/r3/fx/impact_r7.png"
const GLINT := "res://art/fx/hit.webp"
const AMBER := Color(1.00,.52,.21)
const GOLD := Color(1.00,.84,.48)
const JADE := Color(.32,1.00,.74)
const VENOM := Color(.71,1.00,.28)
const WINE := Color(.95,.30,.47)
const MIST := Color(.75,.48,1.00)
const ICE := Color(.38,.81,1.00)
const WHITE := Color(.78,.92,1.00)

const CLIPS := {
	"cut":[FLARE,6,4,[0,1,2,3,4,5],Vector2(80,80),.305],
	"crush":[FLARE,6,4,[7,8,9,10,11],Vector2(80,138),.32],
	"jab":[FLARE,6,4,[18,19,20,21,22,23],Vector2(79,80),.24],
	"bone":[SPELL,4,4,[0,1,2],Vector2(200,134),.18],
	"spirit":[SPELL,4,4,[4,5,6],Vector2(164,120),.30],
	"arc":[SPELL,4,4,[8,9,10,9,10],Vector2(19,137),.205],
	"bolt":[SPELL,4,4,[12,13,14,13,14],Vector2(126,222),.245],
	"glint":[GLINT,4,2,[0,1,2,3,4,5,6,7],Vector2(128,128),.22]
}
const FEEL := {
	"vanguard":[.042,.079,4.6,8.8,4.6,7.7,Color(1.,.74,.30),-6.5],
	"necromancer":[.029,.053,1.45,4.2,2.1,4.3,Color(.45,1.,.79),-9.0],
	"storm":[.017,.038,2.45,5.0,2.8,5.1,Color(.57,.84,1.),-8.0]
}
var fx: Node2D

func _init(scene:Node2D) -> void:
	fx=scene

func _strip(clip:String,p:Vector2,size:float,tint:Color,angle:=0.0,delay:=0.0,
		height:=.92,stretch:=1.0,mirror:=false,to:=Vector2.INF,lifetime:=0.0) -> void:
	if fx.items.size()>=145:return
	var row:Array=CLIPS[clip]
	var pic:Sprite2D=fx._pic(row[0],row[0]!=SPELL)
	pic.hframes=row[1]
	pic.vframes=row[2]
	pic.centered=false
	pic.offset=-Vector2(row[4])
	pic.rotation=angle
	pic.frame=row[3][0]
	pic.z_index=1
	pic.position=fx.room.to_px(p,height)
	pic.scale=Vector2(stretch, -1.0 if mirror else 1.0)*size*fx.room.metre(p)/float(pic.texture.get_width()/pic.hframes)
	pic.modulate=tint.lerp(Color.WHITE,.60) if row[0]==SPELL else tint
	pic.visible=delay<=0
	fx.items.append({"kind":"u1","clip":clip,"t":-delay,"life":lifetime if lifetime>0.0 else row[5],"n":pic,"frames":row[3],
		"from":pic.position,"to":pic.position if to==Vector2.INF else fx.room.to_px(to,height)})

static func advance(item:Dictionary,u:float,bright:float) -> void:
	var pic:Sprite2D=item.n
	pic.visible=item.t>=0
	if not pic.visible:return
	pic.frame=item.frames[mini(int(u*item.frames.size()),item.frames.size()-1)]
	pic.position=item.from.lerp(item.to,u)
	pic.modulate.a=clampf(bright,.25,1.0)*(1.0-smoothstep(.71,1.0,u))

func _arc(a:Vector2,b:Vector2,tone:Color,delay:=0.0,height:=.92) -> void:
	var d:Vector2=fx.room.to_px(b,height)-fx.room.to_px(a,height)
	if d.length()<3:return
	var length:=d.length()/maxf(1.0,fx.room.metre(a))
	var width:=clampf(.68*length,.66,2.4)
	_strip("arc",a,width,tone,d.angle(),delay,height,length*256.0/(width*220.0))

func _dir(a:Vector2,b:Vector2) -> float:
	var target:Vector2=fx.room.to_px(b,.92)-fx.room.to_px(a,.92)
	return target.angle()

func prepare(move: Dictionary, origin: Vector2, seconds: float) -> void:
	if not is_instance_valid(fx.room) or fx.items.size() >= 140:
		return
	var dir: Vector2 = move.face
	var side := dir.orthogonal()
	var hand := origin + dir * .53 - side * .19
	var angle := _dir(origin, origin + dir)
	var heavy: bool = move.n.mode == "burst"
	match move.n.job:
		"vanguard":
			var blade := origin - dir * .24 - side * (.82 if heavy else .56)
			_strip("glint", blade, 1.04 if heavy else .76, GOLD, angle, 0., 1.15, 1., false, hand, seconds)
		"necromancer":
			for sign_ in [-1.,1.]:
				var source: Vector2 = origin - dir * .28 + side * sign_ * .65
				_strip("spirit", source, .84, VENOM if move.cue[5]=="poison" else MIST,
					_dir(source,hand), 0., .96, 1., sign_<0, hand, seconds)
		"storm":
			var source := origin - side * .62
			_strip("arc",source,.82,ICE,_dir(source,hand),0.,1.10,1.13,false,hand,seconds)
			_strip("glint",hand,.65,WHITE,angle,seconds*.25,1.1,1.,false,Vector2.INF,seconds)

func _hit(g:Node2D,move:Dictionary,rows:Array,origin:Vector2) -> void:
	var job:String=move.n.job
	var weight:Array=FEEL[job]
	var heavy:bool=move.n.mode=="burst" or move.v==1
	var force:float=weight[3 if heavy else 2]
	var shake:float=weight[5 if heavy else 4]
	var target:Node2D=rows[0].actor
	var source:Vector2=target.spot
	g.hold=maxf(g.hold,float(weight[1 if heavy else 0]))
	var blow:Vector2=g.flip(move.face)
	if job=="storm":blow=Vector2(0,1)
	if job=="necromancer":blow=-blow
	if g.kick.length()<shake:g.kick=blow.normalized()*shake
	if heavy:g.punch=maxf(g.punch,.0021*shake)
	var sample:=("heavy_" if heavy else "hit_")+str(target.data.stuff)
	var director:=g.get_node_or_null("/root/AudioDirector")
	if director and sample!=move.cue[4]:director.play(sample,float(weight[7]))
	elif director:director.play({"vanguard":"dash_cut","necromancer":"pillar_break","storm":"bell_small"}[job],-10.)
	for row:Dictionary in rows:
		var actor:Node2D=row.actor
		if not is_instance_valid(actor):continue
		if actor.alive and actor!=g.boss and "push" in actor:
			if row.has("push"):
				actor.push=row.push
				continue
			var dir:=origin.direction_to(actor.spot)
			if dir.is_zero_approx():dir=move.face
			actor.push=dir*force*(.55 if actor.kind in ["heap","crab"] else 1.0)
	if heavy and rows[0].get("dealt",0)>0:fx.number(source,roundi(rows[0].dealt),false)
	if job=="vanguard":
		fx.burst(source,move.face,target.data.stuff,8 if heavy else 5,1.25,.58)
	elif job=="necromancer":
		fx.burst(source,-move.face,"stone",4 if heavy else 2,.82,.72)
		_strip("glint",source,1.16,JADE,1.7)
	else:
		fx.burst(source,move.face,"bronze",4 if heavy else 2,1.48,.24)
		_strip("glint",source,1.35,ICE,.0,.045)

func perform(g:Node2D,move:Dictionary,rows:Array,start:Vector2,dest:Vector2) -> bool:
	if not rows.is_empty():_hit(g,move,rows,start)
	var face:Vector2=move.face
	var side:=face.orthogonal()
	var p:Vector2=rows[0].actor.spot if not rows.is_empty() else dest+face*.65
	var angle:=_dir(start,start+face)
	var mid:=start.lerp(p,.58)
	match move.n.id:
		"vanguard_lampblade":
			_strip("cut",mid,3.9,AMBER,angle)
			_strip("glint",p,1.55,GOLD,angle-.4,.035)
			fx.lick(p,1.18)
		"vanguard_sundering":
			_strip("jab",p,3.25,WINE,angle+1.78)
			_strip("glint",p,2.0,GOLD,angle-.65,.044)
			fx.puff(p,-face,4,.7)
		"vanguard_twins":
			_strip("cut",p+side*.24,2.90,WINE,angle-.47)
			_strip("cut",p-side*.24,3.12,GOLD,angle+.47,.065,.96,1.,true)
		"vanguard_unchained":
			_strip("jab",p,2.75,WHITE,angle+.06)
			_strip("jab",p,2.85,ICE,angle+1.49,.032)
			fx.burst(p,-face,"bronze",6,1.51,.62)
		"vanguard_draw":
			_strip("cut",start,3.05,WHITE,angle-.3,0,1.,1.0,false,dest+face*.9)
			_strip("jab",p,2.72,GOLD,angle+.69,.04,.80,1.65)
		"vanguard_greatcut":
			_strip("cut",mid,4.5,GOLD,angle+.84)
			_strip("crush",p,3.25,AMBER,0,.046,.0)
			fx.puff(p,face,5,1.1)
		"vanguard_bulwark":
			for i in [-1,0,1]:
				_strip("jab",start+face*1.05+side*.68*i,1.68,GOLD,-.93,.028*absf(i),.70)
			_strip("glint",start+face,1.96,WHITE)
		"vanguard_boss":
			_strip("jab",mid,2.82,ICE,angle+.68)
			_strip("crush",p,2.8,WHITE,0,.04,.0)
		"vanguard_spike":
			for i in [-1,0,1]:
				var edge:Vector2=face.rotated(.67*i)
				_strip("jab",start+edge,1.75,VENOM,_dir(start,start+edge)+.64,absf(i)*.025,.68,1.,false,start+edge*2.)
			fx.pool(start,.36,VENOM,.68)
		"vanguard_recoil":
			_strip("cut",mid,2.4,ICE,angle+PI,.0,.8)
			_strip("cut",p,3.75,GOLD,angle,.075,.73,1.,true)
			fx.burst(start,face,"bronze",5,1.5,.6)
		"vanguard_shelter":
			_strip("crush",dest,2.32,GOLD,0,0,0)
			fx.reveal_pillar(start,GOLD,.42,.55)
			for i in [-1,1]:_strip("glint",start+side*.64*i,1.63,WHITE,.36*i,.1,.75)
		"vanguard_gate":
			for i in [-1,1]:
				var at:Vector2=p+side*i*.90
				_strip("crush",at,2.75,ICE,0,.0,.0)
				_strip("jab",at,2.38,GOLD,_dir(at,p)+.68,.066,.62,1.,false,p)
		"vanguard_ambush":
			_strip("jab",start,2.7,GOLD,angle+.68,0,.86,1.22,false,dest+face*.7)
			_strip("cut",p,2.82,AMBER,angle-.32,.055)
		"vanguard_hook":
			_strip("jab",mid,2.68,GOLD,angle+.68)
			_strip("cut",p,2.32,AMBER,angle+PI,.048,.9,.8,false,start+face*.45)
		"vanguard_ram":
			_strip("jab",start,2.88,AMBER,angle+.73,0,.8,1.55,false,dest+face)
			_strip("glint",p,2.12,GOLD,angle,.045,.55)
			fx.burst(p,face,"bronze",9,1.21,.48)
		"vanguard_fault":
			for i in 3:
				var at:=start.lerp(p,.25+.38*i)
				_strip("crush",at,1.78+.70*i,WINE,0,.058*i,0)
				fx.puff(at,side*(1 if i%2 else -1),2,.86)
		"vanguard_backstep":
			_strip("cut",start,3.08,MIST,angle+PI*.5)
			_strip("cut",dest,2.87,WHITE,angle-PI*.5,.084)
		"vanguard_breach":
			_strip("crush",dest,4.08,GOLD,0,0,0)
			for i in [-1,1]:_strip("cut",dest+side*.72*i,2.35,AMBER,angle+.38*i,.06,.86,1.,i>0)
		"vanguard_torch":
			_strip("jab",start,2.42,AMBER,angle+.68,.0,1.05,1.,false,p)
			_strip("crush",p,3.05,GOLD,0,.09,0)
			fx.lick(p,1.15)
		"vanguard_horn":
			for i in 3:
				_strip("cut",start+face*(.68+.7*i),2.1+.52*i,GOLD,angle-.6,.061*i,.94,.65)
			fx.puff(p,face,4,1.08)
		"vanguard_banner":
			_strip("jab",dest,3.1,WHITE,-.93)
			_strip("cut",dest,2.55,WINE,.25,.065,1.8)
			fx.reveal_pillar(dest,WINE,.58,.52)
		"vanguard_brand":
			_strip("cut",p,2.11,AMBER,angle+1.35)
			_strip("jab",p,2.19,GOLD,angle-.14,.064)
			fx.lick(p,1.34)
		"vanguard_drum":
			_strip("crush",start,2.4,AMBER,0,.0,.0)
			_strip("crush",p,3.44,WINE,0,.111,.0)
			fx.burst(mid,side,"bronze",6,.93)
		"vanguard_sunrise":
			for i in [-1,0,1]:
				_strip("jab",p+side*i*.62,3.71-.86*absf(i),GOLD,-.93+.48*i,.042*absf(i),1.13)
			_strip("glint",p,3.73,AMBER,0,.089,.66)
			fx.reveal_pillar(p,GOLD,.85,.38)
		"necromancer_soldier":
			_strip("crush",p,3.55,MIST,0,0,0)
			_strip("spirit",p,2.72,Color.WHITE,-.95,.04,.72,1.,false,p+face*.45)
			fx.puff(p,-face,3,.8)
		"necromancer_sentry":
			for i in [-1,1]:
				_strip("bone",start+face+side*.62*i,2.46,WHITE,-PI*.5+i*.16,.04,.95)
			_strip("glint",start+face,1.7,MIST)
		"necromancer_hound":
			_strip("spirit",start,2.96,WHITE,angle,0,.4,1.,false,p)
			_strip("bone",p,2.09,Color.WHITE,angle-.48,.1,.7)
			fx.puff(p,-face,3,.9)
		"necromancer_ravens":
			for i in [-1,0,1]:
				var at:Vector2=p+side*.92*i
				_strip("spirit",start+side*.55*i,1.87,MIST,_dir(start,at),.037*absf(i),1.4-.44*absf(i),1.,false,at)
		"necromancer_general":
			_strip("bone",p,3.6,WHITE,-1.45,.0,1.12)
			_strip("spirit",p,2.95,WINE,-1.68,.098,1.44)
			fx.burst(p,face,"stone",8,1.18)
		"necromancer_sovereign":
			_strip("spirit",p,4.13,MIST,angle,.0,1.53)
			_strip("crush",p,3.78,JADE,0,.09,0)
			for i in [-1,1]:_strip("bone",p+side*i,2.86,WHITE,-1.57+.5*i,.04,1.10)
		"necromancer_spear":
			_strip("bone",start+face*.65,2.62,Color.WHITE,angle,0,.92,1.22,false,p+face*.83)
			_strip("jab",p,3.45,JADE,angle+.68,.05)
		"necromancer_rib":
			_strip("cut",p,3.12,JADE,angle-.5)
			_strip("bone",mid,2.32,Color.WHITE,angle+.37,.05,1.06)
		"necromancer_lash":
			for i in 3:
				var at:=start.lerp(p,.3+.33*i)+side*(.4 if i!=1 else -.29)
				_strip("bone",at,1.83,Color.WHITE,angle+(.31 if i!=1 else -.38),.043*i,.84)
			_strip("glint",p,1.63,WINE,0,.12)
		"necromancer_skull":
			_strip("spirit",p,2.95,Color.WHITE,PI*.5)
			_strip("crush",p,3.6,MIST,.0,.083,.0)
			fx.burst(p,face,"stone",7,1.35)
		"necromancer_fangs":
			for i in [-1,0,1]:
				var end:Vector2=p+side*.68*i
				_strip("bone",start,2.01,Color.WHITE,_dir(start,end),absf(i)*.05,.85,1.0,false,end)
		"necromancer_spire":
			_strip("crush",p,3.63,ICE,0,.0,0)
			_strip("bone",p,3.37,WHITE,-1.57,.063,1.90,1.36)
			fx.reveal_pillar(p,JADE,.5,.6)
		"necromancer_corrosion":
			_strip("spirit",start,2.53,VENOM,angle,.0,.78,1.,false,p)
			_strip("crush",p,2.84,VENOM,.0,.10,.0)
			fx.pool(p,.78,JADE,.8)
		"necromancer_toxin":
			_strip("crush",p,3.33,VENOM,0,.0,0)
			for i in [-1,1]:_strip("cut",p+side*.4*i,2.35,JADE,angle+i*.72,.065,.55,1.,i<0)
		"necromancer_moth":
			for i in [-1,1]:
				_strip("cut",mid+side*.52*i,2.45,VENOM,angle+i*1.29,.0,1.27,.82,i<0,p+side*.83*i)
			_strip("spirit",mid,1.80,JADE,angle,.07,1.10,1.,false,p)
		"necromancer_briar":
			for i in [-1,1]:
				var at:Vector2=p+side*.82*i
				_strip("bone",at,2.37,WHITE,-1.57-.61*i,.0,.96)
				_strip("jab",at,2.04,WINE,-.93-.65*i,.059,.67)
		"necromancer_swamp":
			_strip("crush",p,3.82,VENOM,.0,.0,.0)
			_strip("spirit",p+side,2.33,JADE,_dir(p+side,p),.076,.27,1.,false,p-side)
			fx.pool(p,.83,VENOM,1.26)
		"necromancer_knell":
			_strip("crush",p,3.47,MIST,0,.0,.0)
			for i in [-1,1]:
				_strip("spirit",p,2.37,VENOM,_dir(p,p+side*i),.076,.55,1.,false,p+side*i*1.6)
		"necromancer_drain":
			for i in mini(3,rows.size()):
				var at:Vector2=rows[i].actor.spot
				_strip("spirit",at,2.53,Color.WHITE,_dir(at,start),i*.035,.96,1.,false,start)
			_strip("glint",start,1.91,JADE,.0,.185)
		"necromancer_candle":
			_strip("spirit",start,2.3,Color.WHITE,-1.2,.0,1.22)
			_strip("glint",start,2.17,MIST,.22,.106,1.87)
			fx.reveal_pillar(start,JADE,.55,.48)
		"necromancer_mirror":
			for i in [-1,1]:
				var at:Vector2=p+side*i*1.62
				_strip("spirit",at,2.95,WHITE,_dir(at,p),.0,.90,1.,false,p)
			_strip("glint",p,1.78,MIST,0,.13)
		"necromancer_scythe":
			_strip("cut",mid,4.2,JADE,angle-.61,0,.83)
			_strip("spirit",p+side,2.05,MIST,_dir(p+side,p),.058,1.,1.,false,p-side*1.4)
		"necromancer_cage":
			for i in [-2,-1,1,2]:
				_strip("bone",p+side*i*.49,2.46,WHITE,-PI*.5+float(i)*.17,.038*absf(i),1.1)
			_strip("crush",p,2.58,JADE,0,.03,0)
		"necromancer_hourglass":
			for i in [-1,1]:
				_strip("jab",p,3.30,MIST,-.94+i*.49,.0,.92)
				_strip("spirit",p,2.35,WINE,angle+PI,.06,1.0+.3*i,1.,false,start+side*i*.44)
		"storm_chain":
			var prev:=start
			for i in mini(rows.size(),4):
				var at:Vector2=rows[i].actor.spot
				_arc(prev,at,ICE,.039*i)
				_strip("glint",at,1.76,ICE,.3*i,.039*i)
				prev=at
		"storm_conductor":
			_strip("jab",p,3.47,ICE,-.93)
			_strip("bolt",p,3.10,WHITE,.0,.065,.55)
		"storm_arc":
			_strip("cut",mid,3.65,ICE,angle)
			_arc(p+side,p-side,WHITE,.055)
		"storm_web":
			for i in mini(rows.size(),3):
				var at:Vector2=rows[i].actor.spot
				_arc(start+side*.58,at,ICE,.03*i,.5)
				_arc(start-side*.58,at,WHITE,.03*i,.5)
		"storm_bipolar":
			for i in [-1,1]:
				_arc(p+side*1.66*i,p,ICE if i<0 else WHITE,.0)
				_strip("glint",p+side*1.66*i,1.68,GOLD if i>0 else ICE)
			_strip("crush",p,2.6,WHITE,0,.082,0)
		"storm_current":
			_arc(start,p,WHITE,0,.55)
			_arc(start+side*.38,p-side*.42,ICE,.061,1.2)
			_strip("jab",mid,3.57,ICE,angle+.69,.027,.8,1.25)
		"storm_bolt":
			_strip("bolt",p,5.28,WHITE,.0,.0,.32,.78)
			_strip("crush",p,2.76,ICE,0,.042,.0)
		"storm_anvil":
			_strip("crush",p,3.79,ICE,.0,.0,.0)
			_arc(p-side*1.65,p+side*1.65,WHITE,.052,.30)
		"storm_hammer":
			_strip("bolt",p,4.1,WHITE,-.34)
			_strip("crush",p,3.7,ICE,.0,.062,0)
			fx.burst(p,-face,"bronze",7,1.66)
		"storm_pillar":
			_strip("jab",p,4.23,GOLD,-.94,0,1.53)
			fx.reveal_pillar(p,ICE,.68,.64)
			_strip("bolt",p,3.74,WHITE,.0,.093,.1,.6)
		"storm_eye":
			for i in [-1,1]:
				_strip("cut",start+side*i*.56,3.13,ICE,angle+.84*i,.029,.73,1.,i>0)
			_strip("bolt",start,3.66,WHITE,.0,.11,.53)
		"storm_judgement":
			for i in [-1,0,1]:
				_strip("bolt",p+side*i*.88,4.58-.72*absf(i),WHITE,.17*i,.046*absf(i),.22,.63)
			_strip("crush",p,3.81,GOLD,0,.09,.0)
		"storm_orb":
			_strip("glint",start,2.27,WHITE,angle,0,1.02,1.,false,p)
			_arc(start,p,ICE,.07)
			_strip("glint",p,2.9,ICE,.0,.145)
		"storm_orbit":
			for i in [-1,1]:
				_strip("cut",p+side*.33*i,2.91,ICE,angle+i*1.36,.06 if i>0 else .0,.90,1.,i<0)
				_arc(p+side*1.35*i,p,WHITE,.10)
		"storm_cage":
			for i in [-1,1]:
				_strip("bolt",p+side*i,3.22,ICE,0,0,.2,.54)
				_arc(p+side*i,p-side*i,WHITE,.045,1.1+.46*i)
		"storm_prism":
			_strip("glint",mid,2.23,WHITE,angle,.0,1.54)
			_arc(start,mid,WHITE)
			for i in [-1,1]:_arc(mid,p+side*1.26*i,ICE,.067)
		"storm_aurora":
			for i in [-1,0,1]:
				var at:Vector2=p+side*i*1.35
				_strip("cut",at,2.55,JADE if i<0 else ICE,angle+.7*i,.048*(i+1),1.20)
				_arc(start,at,WHITE,.048*(i+1),1.06)
		"storm_starsea":
			for i in 4:
				var at:Vector2=rows[i].actor.spot if i<rows.size() else p+side*(i-1.8)*1.22
				_strip("glint",at,2.15,WHITE if i%2 else GOLD,1.4*i,.048*i,.94+.29*(i%2))
				if i<3:_strip("jab",at,2.83,ICE,1.76,.048*i)
		"storm_blink":
			_arc(start,dest if start.distance_to(dest)>.15 else p,ICE)
			_strip("glint",start,2.08,WHITE)
			_strip("bolt",dest,2.79,ICE,0,.065,.22)
		"storm_wings":
			for i in [-1,1]:
				var tip:Vector2=dest+side*i*1.45-face*.58
				_strip("cut",tip,2.66,WHITE,angle+i*1.03,.0,1.,1.,i<0)
				_arc(tip,p,ICE,.045)
		"storm_gate":
			for i in [-1,1]:
				_strip("jab",p+side*i,3.43,ICE,-.94,.0,1.04)
				_arc(start+side*i*.84,p+side*i,WHITE,.042)
		"storm_shadow":
			_strip("glint",dest,2.46,MIST)
			_strip("jab",dest,3.39,WHITE,angle+.70,.043)
			_arc(dest,p,ICE,.083)
		"storm_fracture":
			_strip("jab",p,3.89,WHITE,angle+.12)
			_strip("jab",p,2.39,ICE,angle+1.42,.039)
			_strip("bolt",p,3.23,ICE,.24,.114,.4)
		"storm_swift":
			for i in [-1,1]:
				_arc(start+side*i*.36,dest+face+side*i*.33,ICE,.04 if i>0 else .0,1.0+.18*i)
			_strip("jab",dest+face*.68,3.2,GOLD,angle+.63,.026,.94,1.16)
		_:return false
	return true
