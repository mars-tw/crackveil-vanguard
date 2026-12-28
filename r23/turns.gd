extends RefCounted
## 玩家看向下一站時，優先指向能直走的轉角。路線只在換目標或偏離時更新。
## 用現有連續碰撞檢查每一段，不跨牆或越過尚未開啟的王門。
var _steps:=PackedVector2Array()
var _last:=Vector2.INF
var _from:=Vector2.INF
var _until:=0.0

func turn(w:Node2D,p:Vector2,goal:Vector2,r:float,now:float) -> Vector2:
	if not goal.is_finite() or p.distance_squared_to(goal)<4.:return goal
	if _last.distance_squared_to(goal)>1. or _from.distance_squared_to(p)>169.:
		_steps.clear()
		_until=0.
	if not _last.is_finite():_until=0.
	_last=goal
	_from=p
	if now<_until:
		if _steps.is_empty():return Vector2.INF
		if p.distance_squared_to(_steps[0])>1.44 and w.nav._hit(p,_steps[0]-p,r).x>=1.:return _steps[0]
	if w.nav._hit(p,goal-p,r).x>=1.:
		_steps=PackedVector2Array([goal])
		_until=now+.23
		return goal
	while not _steps.is_empty() and p.distance_squared_to(_steps[0])<1.44:_steps.remove_at(0)
	if _steps.is_empty() or w.nav._hit(p,_steps[0]-p,r).x<1.:
		# 先沿兩條正交的街道找交點。距離轉角 18 公尺就會揭霧，此時不能斜穿建築。
		_steps.clear()
		var best:=INF
		for axis in [0,1]:
			for off in [0.,-1.,1.,-2.,2.]:
				var corner:=p
				corner[axis]=goal[axis]+off
				var d:=corner.distance_to(p)
				if d<1. or d+corner.distance_to(goal)>=best:continue
				if w.nav._hit(p,corner-p,r).x<1. or w.nav._hit(corner,goal-corner,r).x<1.:continue
				best=d+corner.distance_to(goal)
				_steps=PackedVector2Array([corner,goal])
		if _steps.is_empty():
			var points:PackedVector2Array=w.nav.path_to(p,goal,r,true)
			if points.size()>1:_steps=points.slice(1)
	for j in range(_steps.size()-1,0,-1):
		if w.nav._hit(p,_steps[j]-p,r+.08).x>=1.:
			_steps=_steps.slice(j)
			break
	_until=now+.25
	return _steps[0] if not _steps.is_empty() else Vector2.INF
