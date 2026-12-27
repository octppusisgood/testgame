extends SceneTree
## --headless --script res://tests/facade55.gd
const Guide=preload("res://city/facade55.gd")
const City=preload("res://city/ink.gd")
const Damage=preload("res://city/damage.gd")
var failures:=0
var n:=0
var pieces:=0
var alpha:=1.
var slopes:=0
var walls:=0
func draw_polygon(points,colors,uv,_tex):
	pieces+=1
	if Geometry2D.triangulate_polygon(points).is_empty(): failures+=1
	for i in points.size():
		if not points[i].is_finite() or not Rect2(0,0,1.00001,1.00001).has_point(uv[i]): failures+=1
	if colors[0].a<alpha:return
	walls+=1
	var d:Vector2=points[3]-points[0]
	if absf(absf(d.y/d.x)-.5)<.0001: slopes+=1
	if absf(points[0].x-points[1].x)>.001 or absf(points[2].x-points[3].x)>.001: failures+=1

func _initialize():
	for id in City.SOURCES.size():
		var data=City.SOURCES[id]
		for stage in 4:
			var tex:Texture2D=Damage.SHEETS[data[0]] if stage==3 else City.BLOCKS[data[0]]
			var src:Rect2=Damage.FACE[data[0]][Damage.CELLS[id]] if stage==3 else data[1]
			var w:=502.
			var ht:=w/src.size.aspect()
			for flipped in [false,true]:
				n+=1
				walls=0
				slopes=0
				alpha=.25
				Guide.draw(self,tex,src,Vector2(150,720),w,ht,flipped,Color(1.,1.,1.,alpha),id,stage,true)
				if walls!=2 or (slopes!=2 and id not in [19,20]):
					printerr("Wall projection error ",id," ",stage)
					failures+=1
	print("R55_FACADES cases=",n," pieces=",pieces," failures=",failures)
	quit(int(failures>0))
