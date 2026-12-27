extends SceneTree
const World=preload("res://world.gd")
const Ballistics=preload("res://ballistics.gd")
var total:=0
var bad:=0
func _initialize():call_deferred("test")
func direct_block(w,p:Vector2,margin:float)->bool:
	if maxf(absf(p.x),absf(p.y))>w.City.LIMIT-margin or w.city.water_blocked(p,margin):return true
	for rect:Rect2 in w.blocks:
		if rect.grow(margin).has_point(p):return true
	return false
func direct_sight(w,a:Vector2,b:Vector2)->bool:
	var test:=Rect2(a,b-a).abs().grow(.01)
	for rect:Rect2 in w.blocks:
		if not rect.intersects(test):continue
		var c:=rect.position
		var e:=rect.end
		var h:=Vector2(c.x,e.y)
		var k:=Vector2(e.x,c.y)
		for edge in [[c,h],[h,e],[e,k],[k,c]]:
			if Geometry2D.segment_intersects_segment(a,b,edge[0],edge[1])!=null:return false
	return true
func same(ok:bool,tag:String,p:Vector2):
	total+=1
	if not ok:
		if bad<4:push_error(tag+" "+str(p))
		bad+=1
func test():
	var w=World.new()
	w.configure(false,true)
	w.start(9206,[0,1,2],[])
	var rng=RandomNumberGenerator.new()
	rng.seed=7623
	var full=w.blocks
	for i in 3800:
		var a:=Vector2(rng.randf_range(-4200,4200),rng.randf_range(-4200,4200))
		var distance:float=[0.,18.,64.,64.01,288.,582.,640.,660.,702.][i%9]
		var dir:=Vector2.from_angle(i*2.3999) if i%4!=0 else Vector2.RIGHT.rotated((i%16)*.125*PI)
		if i%3==0:
			var r:Rect2=w.blocks[i%w.blocks.size()]
			a=[r.position,r.end,r.get_center()+Vector2(r.size.x*.5+20.,0.)][(i/3)%3]
		if i%11==0:a=Vector2(roundf(a.x/320.)*320.,roundf(a.y/320.)*320.)
		var b:=a+dir*distance
		same(w.blocked(a,distance)==direct_block(w,a,distance),"collision",a)
		same(w.clear_line(a,b,false)==direct_sight(w,a,b),"vision",a)
		var c=Ballistics.obstruction(w,a,dir,distance)
		var best=distance
		for rect:Rect2 in w.blocks:
			var lo=0.
			var hi=best
			for axis in 2:
				if absf(dir[axis])<.0001:
					if a[axis]<rect.position[axis] or a[axis]>rect.end[axis]:lo=INF
				else:
					var enter=(rect.position[axis]-a[axis])/dir[axis]
					var leave=(rect.end[axis]-a[axis])/dir[axis]
					lo=maxf(lo,minf(enter,leave))
					hi=minf(hi,maxf(enter,leave))
			if lo<=hi:best=lo
		same(is_equal_approx(best,c),"gun",a)
		if i==1537:
			w.s.field.houses[3].hp=0.
			w.field.refresh_terrain()
			same(not is_same(full,w.blocks),"changed houses",a)
	print("COVER ",total," checks ",bad," failures")
	quit(int(bad!=0))
