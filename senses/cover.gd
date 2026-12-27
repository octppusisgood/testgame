extends RefCounted
## Shared ground-plane occluders for field light, vision and audio.
## The static city index belongs to World. Moving hulls use conservative
## inset boxes, leaving space at their corners to see around parked cars.
const Driving=preload("res://city/driving.gd")
var dynamic:Array[Rect2]=[]
var revision:=0
var static_rev:=-1
var box_count:=-1

func reset():
	dynamic.clear()
	revision+=1
	static_rev=-1
	box_count=-1

func sync(w):
	var current:Array[Rect2]=[]
	for b:Dictionary in w.s.buildings:
		if b.hp<=0 or b.has("footprint"):continue
		var radius:float
		match b.kind:
			"wall":radius=26.
			"core","storage","fabricator","lab":radius=24.
			_:continue
		var half:=Vector2.ONE*radius
		current.append(Rect2(b.p-half,half*2.))
	for car:Dictionary in w.s.field.cars:
		if car.hp<=0. or Driving.airborne(w,car):continue
		var ext:=Driving.extent(Driving.axis(car.dir),Driving.size(car.model))*.79
		current.append(Rect2(car.p-ext,ext*2.))
	if static_rev!=w.cover_version or box_count!=w.blocks.size() or current!=dynamic:
		revision+=1
		static_rev=w.cover_version
		box_count=w.blocks.size()
		dynamic=current

func local(w,at:Vector2,radius:float,skip_origin:=true)->Array[Rect2]:
	var b:=Rect2(at-Vector2.ONE*radius,Vector2.ONE*(radius*2.))
	var out:Array[Rect2]=[]
	for box:Rect2 in w.nearby_cover(at,radius):
		if box.intersects(b) and not (skip_origin and box.has_point(at)):out.append(box)
	for box:Rect2 in dynamic:
		if box.intersects(b) and not (skip_origin and box.has_point(at)):out.append(box)
	return out

# Exact segment / axis aligned box separation, without four line objects
# or a call through the physics server. Touching the boundary blocks a ray.
static func clear(a:Vector2,b:Vector2,boxes:Array,allow_source:=false)->bool:
	var delta:Vector2=b-a
	var axis:Vector2=delta.orthogonal()
	var diag:Vector2=axis.abs()
	var lo:Vector2=a.min(b)
	var hi:Vector2=a.max(b)
	for box:Rect2 in boxes:
		if lo.x>box.end.x or hi.x<box.position.x or lo.y>box.end.y or hi.y<box.position.y:continue
		if absf((box.get_center()-a).dot(axis))*2.<=box.size.dot(diag):
			if allow_source and box.has_point(b):continue
			return false
	return true

static func transmission(a:Vector2,b:Vector2,boxes:Array)->float:
	var axis:Vector2=(b-a).orthogonal()
	var diag:=axis.abs()
	var lo:=a.min(b)
	var hi:=a.max(b)
	var amount:=1.
	for box:Rect2 in boxes:
		if lo.x>box.end.x or hi.x<box.position.x or lo.y>box.end.y or hi.y<box.position.y:continue
		if absf((box.get_center()-a).dot(axis))*2.>box.size.dot(diag):continue
		if box.has_point(a) or box.has_point(b):continue
		amount*=.46 if box.size.length_squared()>30000. else .67
		if amount<.19:break
	return maxf(.14,amount)

# Nearest shadow edge. Receives the same shortlist as clear().
static func ray(p:Vector2,dir:Vector2,reach:float,boxes:Array)->float:
	var inv:=Vector2(1./dir.x if absf(dir.x)>.00001 else 100000.,1./dir.y if absf(dir.y)>.00001 else 100000.)
	for box:Rect2 in boxes:
		var d1:Vector2=(box.position-p)*inv
		var d2:Vector2=(box.end-p)*inv
		var lo:Vector2=d1.min(d2)
		var hi:Vector2=d1.max(d2)
		var near:=maxf(lo.x,lo.y)
		if near>=0. and near<reach and near<=minf(hi.x,hi.y):reach=near
	return reach
