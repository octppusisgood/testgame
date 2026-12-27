extends RefCounted
## One indexed mesh per street block. The coordinates remain in land units,
## including on the sloped terrain. Use convex polygons only.
const L=preload("res://city/layout.gd")
var slope:=false
var xy:=PackedVector2Array()
var rgba:=PackedColorArray()
var idx:=PackedInt32Array()

func draw_rect(rect:Rect2,col:Color):
	var a=rect.position
	var b=rect.end
	draw_colored_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),col)

func draw_colored_polygon(path:PackedVector2Array,col:Color):
	var base:=xy.size()
	if slope:
		for p in path: xy.append(L.projected(p))
	else: xy.append_array(path)
	for i in path.size(): rgba.append(col)
	for i in range(1,path.size()-1):
		idx.append(base)
		idx.append(base+i)
		idx.append(base+i+1)

func draw_line(a:Vector2,b:Vector2,c:Color,size:float,_aa=true):
	var normal=a.direction_to(b).orthogonal()*(size*.5)
	draw_colored_polygon(PackedVector2Array([a+normal,a-normal,b-normal,b+normal]),c)

func draw_circle(center:Vector2,radius:float,c:Color):
	var n=clampi(ceili(radius*.6),10,44)
	var pts=PackedVector2Array()
	for i in n: pts.append(center+Vector2.from_angle(i*TAU/n)*radius)
	draw_colored_polygon(pts,c)

func draw_arc(center:Vector2,r:float,a:float,b:float,n:int,col:Color,size:float,aa:bool):
	var last=center+Vector2.from_angle(a)*r
	for i in range(1,n+1):
		var p=center+Vector2.from_angle(lerpf(a,b,float(i)/n))*r
		draw_line(last,p,col,size,aa)
		last=p

func make_mesh()->ArrayMesh:
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=xy
	arr[Mesh.ARRAY_COLOR]=rgba
	arr[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func finish(canvas:CanvasItem):
	if idx.is_empty(): return
	var mesh:=make_mesh()
	canvas.set_meta("pavement_mesh",mesh)
	canvas.draw_mesh(mesh,null)
