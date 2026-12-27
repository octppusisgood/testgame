extends Node2D
## Visibility fans for the scene, in projected half-resolution coordinates.
## Every emitter goes through the same cover test as the simulation. Fixed
## emitters reuse their clipped fan until one of their local blockers moves.
const Meter=preload("res://tests/load_marks.gd")
const C=preload("res://senses/cover.gd")
const L=preload("res://senses/lights.gd")
const SCALE:=.5
var view
var cache:Dictionary={}
var points:=PackedVector2Array()
var uv:=PackedVector2Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var last_visible:=0
var prepared:=0
var last_fans:=0
var shadow_tests:=0

func setup(v):
	view=v
	material=ShaderMaterial.new()
	material.shader=preload("res://senses/pools.gdshader")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

func directions(center:Vector2,r:float,boxes:Array,axis:Vector2,half:float)->PackedVector2Array:
	var cone:=half>0.
	var start:=axis.angle() if cone else PI
	var span:=half if cone else PI
	var slices:=12 if cone else 32
	var angles:=PackedFloat32Array()
	var d2:=r*r
	for i in range(slices+1):
		angles.append(-span+span*2.*float(i)/slices)
	# Bracket discontinuities on both sides of each potential silhouette.
	# This keeps shadows attached to a corner even on very narrow beams.
	for obstacle:Rect2 in boxes:
		var lo:=obstacle.position
		var hi:=obstacle.end
		for corner:Vector2 in [lo,hi,Vector2(lo.x,hi.y),Vector2(hi.x,lo.y)]:
			var v:Vector2=corner-center
			if v.length_squared()>d2:continue
			var a:=wrapf(v.angle()-start,-PI,PI)
			if a< -span or a>span:continue
			angles.append(maxf(-span,a-.0006))
			angles.append(minf(span,a+.0006))
	angles.sort()
	var offsets:=PackedVector2Array()
	for angle in angles:
		var dir:=Vector2.from_angle(angle+start)
		offsets.append(dir*C.ray(center,dir,r,boxes))
	shadow_tests+=offsets.size()
	return offsets

func offsets(w,src:Dictionary)->PackedVector2Array:
	var key:Vector2=src.p
	var fixed:bool=src.half==0.
	var prior:Array=cache.get(key,[])
	var revision:int=w.senses.cover.revision
	if fixed and not prior.is_empty() and prior[3]==revision and prior[1]==src.r:return prior[2]
	var boxes:Array=w.senses.cover.local(w,src.p,src.r)
	if not fixed:return directions(src.p,src.r,boxes,src.axis,src.half)
	if prior.is_empty() or prior[0]!=boxes or prior[1]!=src.r:
		if cache.size()>=384:cache.clear()
		prior=[boxes,src.r,directions(src.p,src.r,boxes,src.axis,src.half),revision]
		cache[key]=prior
	else:prior[3]=revision
	return prior[2]

func accumulate(w,src:Dictionary,at:Vector2,intensity:float):
	var rim:=offsets(w,src)
	var base:=points.size()
	var col:Color=L.TINT[src.kind]*minf(1.,intensity)
	col.a=maxf(.01,src.edge)
	points.append(at*SCALE)
	uv.append(Vector2(.5,.5))
	colors.append(col)
	var k:=.5/float(src.r)
	var f:Vector2=src.axis if src.half>0. else Vector2.RIGHT
	var side:=f.orthogonal()
	var mountain:bool=src.p.x-src.r< -w.City.TOWN
	var i:=base
	for offset in rim:
		var screen:=Vector2((offset.x-offset.y)*.70710678,(offset.x+offset.y)*.35355339)
		if mountain:screen.y+=w.City.elevation(src.p.x)-w.City.elevation(src.p.x+offset.x)
		points.append((at+screen)*SCALE)
		uv.append(Vector2(.5+offset.dot(f)*k,.5+offset.dot(side)*k))
		colors.append(col)
		if i>base:
			indices.append(base)
			indices.append(i)
			indices.append(i+1)
		i+=1
	last_fans+=1

func _draw():
	if not is_instance_valid(view) or not view.is_visible_in_tree():return
	var w=view.game
	if w==null or w.s.is_empty():return
	if Meter.active:Meter.start("fans")
	var field=w.senses.lights
	last_fans=0
	shadow_tests=0
	points.clear()
	uv.clear()
	colors.clear()
	indices.clear()
	for src:Dictionary in field.sources:
		if src.value<.012:continue
		var p:Vector2=w.screen(src.p)+view.kick
		var r:float=src.r
		if p.x< -r or p.x>1280.+r or p.y< -r*.65 or p.y>720.+r*.65:continue
		var value:float=src.value
		if src.kind in [L.ROAD,L.CAMP,L.BASE,L.BEACON]:value*=field.night_mix
		if value>.01:accumulate(w,src,p,value)
	if not indices.is_empty():RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,points,colors,uv)
	prepared+=1
	if Meter.active:Meter.stop("fans")
