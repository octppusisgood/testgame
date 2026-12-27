extends SceneTree
const World=preload("res://world.gd")
var checks:=0
var errors:=0
func _initialize():call_deferred("run")
func baseline(w,p:Vector2,r:float)->Dictionary:
	var best:=r*r
	var candidate:={}
	for entity in w.crowd.units:
		if entity.hp<=0.:continue
		var d2:=p.distance_squared_to(entity.p)
		if d2<best and w.clear_line(p,entity.p):
			candidate=entity
			best=d2
	return candidate

func run():
	var w=World.new()
	w.configure(false,true)
	w.start(234742,[0,1,2],[])
	w.crowd.units.clear()
	var rng=RandomNumberGenerator.new()
	rng.seed=100467
	for i in 500:
		var p:=Vector2.from_angle(i*2.39996)*sqrt(i+1)*27.+Vector2(0,285)
		w.crowd.spawn(p,i%2,true)
	for i in 1060:
		var p:=Vector2(rng.randf_range(-1140,1140),rng.randf_range(-1140,1140))+Vector2(0,285)
		var dir:=Vector2.from_angle(i*2.39996)
		var r:float=[90.,120.,140.,360.,578.][i%5]
		if i%43==0:
			w.crowd.spawn(p+Vector2(25,0),0,true)
			w.crowd.spawn(p-Vector2(25,0),0,true)
		if i%15==0:
			w.crowd.units[rng.randi_range(10,311)].hp=0.
			w.crowd.tick(1./60.,w)
		var actual:Dictionary=w.field.nearest_enemy(p,r)
		var target:=baseline(w,p,r)
		checks+=1
		if actual.get("uid",-1)!=target.get("uid",-1):
			errors+=1
			if errors<4:push_error("target mismatch "+str(p))
		var hits:Array=w.crowd.near_path(p,p+dir*r)
		for u in w.crowd.units:
			if u.hp<=0 or u.p.distance_squared_to(Geometry2D.get_closest_point_to_segment(u.p,p,p+dir*r))>22.*22.:continue
			checks+=1
			if not hits.has(u):
				errors+=1
				if errors<4:push_error("missed shot "+str(u.uid))
	print("TARGETS ",checks," checks ",errors," failures")
	quit(int(errors>0))
