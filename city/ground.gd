extends Node2D
## All pavement is in ground units. The projection is applied only once, at the
## canvas transform. These draw lists are cached while the camera pans.
const L=preload("res://city/layout.gd")
const NAVY=Color("283749")
const ASPHALT=Color("505968")
const PAINT=Color("f0efe2")
const OCHRE=Color("ffbf4b")
const CURB=Color("e7e7de")
const BLOCK=Color("a9b3bd")
const GREEN=Color("84b579")
var city
var water_nodes=[]
var water_material:ShaderMaterial
var surf:=ShaderMaterial.new()
var meadow:=ShaderMaterial.new()
var dunes:=ShaderMaterial.new()
var base_material:=ShaderMaterial.new()
var parts=[]

func setup(plan):
	city=plan
	name="Riverbend"
	show_behind_parent=true
	transform=Transform2D(Vector2(.70710678,.35355339),Vector2(-.70710678,.35355339),Vector2.ZERO)
	base_material.shader=preload("res://city/surface.gdshader")
	material=base_material
	water_material=ShaderMaterial.new()
	water_material.shader=preload("res://city/water.gdshader")
	surf.shader=preload("res://city/surf.gdshader")
	surf.set_shader_parameter("mouth",Vector2(L.WEST,L.EAST))
	meadow.shader=surf.shader
	meadow.set_shader_parameter("surface",1)
	dunes.shader=surf.shader
	dunes.set_shader_parameter("surface",2)
	outskirts()
	for segment in city.water:
		var water=Polygon2D.new()
		water.polygon=poly(segment)
		water.vertex_colors=PackedColorArray([Color.BLACK,Color.RED,Color.YELLOW,Color.GREEN])
		water.material=water_material
		add_child(water)
		water_nodes.append(water)
	# Fade the bridge shadow shader into open sea. Projected height and foam
	# are continuous at y=MOUTH, including at the ends of both concrete quays.
	var estuary=Polygon2D.new()
	estuary.polygon=poly(Rect2(L.WEST,L.MOUTH-198.,L.EAST-L.WEST,198.))
	estuary.vertex_colors=PackedColorArray([Color.BLUE,Color.BLUE,Color.CYAN,Color.CYAN])
	estuary.material=surf
	add_child(estuary)
	piece(Vector2(L.MID,L.MOUTH),channel_marks)
	# Fixtures and markings have their own culling regions, avoiding offscreen
	# draw submission even on the compatibility renderer.
	for plot in city.plots: piece(plot.position,sidewalk.bind(plot))
	for x in L.XS:
		for y in L.YS: piece(Vector2(x,y),crossing.bind(x,y))
	for i in L.BRIDGES.size(): piece(Vector2(L.MID,L.BRIDGES[i][0]),bridge.bind(i))
	for h in city.buildings: piece(h.p,plaza.bind(h))
	for p in L.PARKS: piece(p,park.bind(p))
	for v in L.PARKED:
		if v[0]<20: piece(Vector2(v[1],v[2]),parking.bind(v))
	for p in L.HELIPADS: piece(p,helipad.bind(p))
	for prop in city.furniture:
		if prop.prop_id in [L.TREE,L.MAPLE,L.STOP,L.BENCH,L.LIGHT]:
			piece(prop.p,foundation.bind(prop))
	piece(Vector2.ZERO,promenade)
	piece(Vector2.ZERO,rail_terminal)
	var barriers=preload("res://city/quays.gd").new()
	barriers.bind(city,transform)
	add_child(barriers)
	queue_redraw()

func piece(_at:Vector2,action:Callable):
	# The child owns the commands. Its local coordinates are world coordinates.
	var layer=Node2D.new()
	layer.name="Block"+str(parts.size())
	layer.use_parent_material=true
	layer.draw.connect(_paint.bind(layer,action))
	parts.append(layer)
	add_child(layer)
const Slab=preload("res://city/pavement.gd")
var g
func _paint(layer:CanvasItem,action:Callable):
	g=Slab.new()
	action.call()
	g.finish(layer)
	g=null

static func poly(rect:Rect2)->PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])

func path(r:Rect2,c:Color,cut:=0.):
	if cut==0.:
		g.draw_rect(r,c)
		return
	var a=r.position
	var b=r.end
	var q=minf(cut,minf(r.size.x,r.size.y)*.45)
	g.draw_colored_polygon(PackedVector2Array([a+Vector2(q,0),Vector2(b.x-q,a.y),Vector2(b.x,a.y+q),b-Vector2(0,q),b-Vector2(q,0),Vector2(a.x+q,b.y),Vector2(a.x,b.y-q),a+Vector2(0,q)]),c)

func strip(a:Vector2,b:Vector2,thick:float,c:Color):
	g.draw_line(a,b,c,thick,true)

func way(at:Vector2,dir:Vector2,length:float,width:float,c:Color):
	var d=dir*length*.5
	var r=dir.orthogonal()*width*.5
	g.draw_colored_polygon(PackedVector2Array([at-d-r,at+d-r,at+d+r,at-d+r]),c)

func _draw():
	g=Slab.new()
	path(Rect2(-L.TOWN,-L.TOWN,L.WIDTH,L.WIDTH),ASPHALT)
	for rect in city.streets:
		var vertical=rect.size.x<rect.size.y
		var major=mini(rect.size.x,rect.size.y)>=290
		path(rect,Color("485463") if major else Color("57616e"))
		var along:=Vector2.DOWN if vertical else Vector2.RIGHT
		var side:=along.orthogonal()
		var radius=minf(rect.size.x,rect.size.y)*.5
		var d=maxf(rect.size.x,rect.size.y)
		var p0=rect.get_center()-along*d*.5
		var p1=rect.get_center()+along*d*.5
		var previous=p0
		var cross_array=L.YS if vertical else L.XS
		for j in cross_array.size()+1:
			var next=p1
			if j<cross_array.size():
				if cross_array[j]<p0.dot(along) or cross_array[j]>p1.dot(along): continue
				next=p0+along*(cross_array[j]-p0.dot(along)-L.road_r(cross_array[j])-88.)
			if (next-previous).dot(along)>60:
				var center=(previous+next)*.5
				var span=(next-previous).length()
				for sign_f in [-1,1]:
					way(center+sign_f*side*(radius-19),along,span,3,Color("e6edeacc"))
					way(center+sign_f*side*(radius-10),along,span,15,Color("303e4e65"))
					way(center+sign_f*side*(radius-1),along,span,2,Color("202c37ba"))
					way(center+sign_f*side*51.,along,span,42,Color("203b490f"))
					if major: way(center+sign_f*side*4,along,span,3.6,OCHRE)
				if not major:
					for j2 in maxi(1,int(span/86)):
						way(previous+along*(34+j2*86),along,41,4.5,PAINT)
				if span>=277:
					for k in [-1,1]: arrow(center+side*radius*.47*k+along*(span*.5-67.)*k,along*k)
				if span>471.: drain(center+side*(radius-10),along)
			if j<cross_array.size(): previous=next+along*(L.road_r(cross_array[j])+88.)*2.
	g.finish(self)
	g=null

func arrow(o:Vector2,d:Vector2):
	var n=d.orthogonal()
	way(o-d*4,d,48,8,Color("fbf6decd"))
	g.draw_colored_polygon(PackedVector2Array([o+d*32,o+n*18,o+d*5,o-n*18]),Color("fbf6decd"))

func drain(o:Vector2,d:Vector2):
	way(o,d,51,17,NAVY)
	for j in range(-20,21,6):
		way(o+d*j,d,2,15,Color("8d9b9d"))

func crossing(x:int,y:int):
	var p=Vector2(x,y)
	var rx=L.road_r(x)
	var ry=L.road_r(y)
	path(Rect2(p-Vector2(rx,ry),Vector2(rx,ry)*2.),Color("4c5868") if x in [0,1200] or y==300 else ASPHALT)
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var n=d.orthogonal()
		var lead=rx if d.x else ry
		var size=ry if d.x else rx
		if absf((p+d*(lead+78)).dot(d))>L.TOWN: continue
		if (x==0 and d==Vector2.RIGHT or x==1200 and d==Vector2.LEFT) and L.bridge_at(y)<0:
			way(p+d*(lead+106),n,size*1.6,7,OCHRE)
		if x in [0,1200,-1030] or y in [-2030,300,2180]:
			var origin=p+d*(lead+34)
			for j in range(-104,114,26):
				if absf(j)>size-24: continue
				way(origin+n*j,d,52,13,Color("fffbeddb"))
			for side in [-1,1]:
				way(origin+n*(size+10)*side,d,52,12,Color("ffbf61"))
			way(origin+d*41.-n*size*.49,n,size-27,7.5,PAINT)
		else:
			way(p+d*(lead+44)-n*size*.5,n,size-27,6.,PAINT)
	if x==0 and y==300:
		for edge in [-1,1]:
			strip(p+Vector2(-119,131*edge),p+Vector2(-102,131*edge),2.8,PAINT)
	if x in [0,1200,-2040] and y in [-2030,1310]:
		var o=p+Vector2(-68,-47)
		g.draw_circle(o,28,Color("384552"))
		g.draw_arc(o,24,0,TAU,24,Color("899299"),2.4,true)
		for i in range(-12,14,6):
			strip(o+Vector2(-14,i),o+Vector2(14,i),2.,Color("76828b"))

func sidewalk(r:Rect2):
	path(r.grow(4.),Color("242e39"),29.)
	path(r,Color("6c7687"),25.)
	path(r.grow(-4),CURB,23.)
	path(r.grow(-16),Color("929eaa"),17.)
	path(r.grow(-18),Color("bdc5ca"),14.)
	var start=r.position+Vector2.ONE*18.
	
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		var n:=Vector2(axis.y,axis.x)
		var span:float=r.size.dot(axis)-36
		var breadth:float=r.size.dot(n)-36
		var count=maxi(1,roundi(span/62))
		for j in range(1,count):
			var pt=start+axis*(span*j/count)
			strip(pt,pt+n*breadth,1.45,Color("74899382"))
			strip(pt+axis*2,pt+n*breadth+axis*2,1.,Color("fdf5ee6d"))
			for rim in [pt-n*12,pt+n*(breadth+4)]: strip(rim,rim+n*8,1.65,Color("6e8088"))
	if r.size.x>224 and r.size.y>255:
		var interior=r.grow(-85)
		var residential=r.get_center().x< -1130 and absf(r.get_center().y)>1000
		path(interior.grow(4),Color("909faa"),17)
		path(interior,Color("dcded8"),14)
		path(interior.grow(-9),GREEN if residential else Color("a1aab4"),8)
		if r.get_center().y< -1070 and r.get_center().y> -2040 and r.get_center().x> -970 and r.get_center().x<550:
			path(interior.grow(-9),Color("798691"),8)

func plaza(h:Dictionary):
	g.slope=h.p.x< -L.TOWN
	if h.art>=20:
		landing(h)
		return
	var rect:Rect2=h.bounds
	var p:Vector2=h.p
	var outer=rect.grow(39)
	var slab=Color("e4e1d7") if h.art in [3,11,12,13,15] else Color("cdd3d5")
	path(outer.grow(5),Color("4e6372"),14)
	path(outer,slab,11)
	path(outer.grow(-9),Color("b6bdbe"),8)
	var dir:=Vector2.RIGHT if h.flip else Vector2.DOWN
	var side=dir.orthogonal()
	var entry=p+dir*(rect.size.y*.5+39.)
	for j in range(5):
		way(entry+dir*(j*7-12),side,105-j*2,7.,Color("f5f1e8"))
		way(entry+dir*(j*7-8),side,105-j*2,2.,Color("899298"))
	if h.art in [0,1,3,8,9,11,12,13,15,17,18,19]:
		for sign_f in [-1,1]:
			var q=entry+side*sign_f*(rect.size.x*.5-35)
			way(q,side,79,31,Color("818f94"))
			way(q-dir*3,side,75,30,CURB)
			way(q-dir*3,side,68,22,Color("58855c"))
			for j in 4:
				g.draw_circle(q-dir*4+side*(j*16-24),10,Color("75b260") if j%2 else Color("8ecb6a"))
	elif h.art in [6,7,10,16]:
		for j in range(-4,5):
			way(entry+side*j*26,dir,43,12,OCHRE)
	elif h.art==2:
		for v in [side,dir]: way(entry+dir*53,v,53,17,Color("e64047"))

func park(p:Vector2):
	var sz=Vector2(307,453) if p.x<L.WEST else Vector2(454,424)
	var bounds=Rect2(p-sz*.5,sz)
	path(bounds.grow(8),Color("e1e4d9"),56)
	path(bounds,Color("719e67"),53)
	path(bounds.grow(-8),Color("8abe78"),50)
	for i in range(1,4):
		var off=sz.x*(.5-i*.25)
		way(p+Vector2(off,0),Vector2.DOWN,sz.y-42,sz.x/9,Color("49834124"))
	for d in [Vector2.RIGHT,Vector2.DOWN]:
		var n=sz.dot(d)
		way(p,d,n+30.,69,Color("7b9e74"))
		way(p,d,n+29.,64,Color("f4e3be"))
		for j in range(int(-n*.5),int(n*.5),25): way(p+d*j,d,1.,60,Color("b4a481"))
	g.draw_circle(p,79,Color("688c65"))
	g.draw_circle(p,76,Color("ead9b7"))
	for a in range(36):
		var v=Vector2.from_angle(a*TAU/36)
		way(p+v*66,v,18,2,Color("c7b28c"))
	g.draw_circle(p,51,Color("81979b"))
	g.draw_circle(p,46,Color("f4f2db"))
	g.draw_circle(p,39,Color("3c94af"))
	g.draw_circle(p+Vector2(2,2),36,Color("75d5dd"))

func bridge(i:int):
	var b=L.BRIDGES[i]
	var y=b[0]
	var r=b[1]
	var d=Vector2.RIGHT
	var o=Vector2(L.MID,y)
	var span=L.EAST-L.WEST+62
	var road=L.road_r(y)
	var tint=[Color("446389"),Color("d1c5af"),Color("48a8a3"),Color("c56957")][i]
	way(o,d,span,2*r,Color("303e50"))
	way(o,d,span,2*r-6,Color("d8d4ca"))
	way(o,d,span,2*road,Color("465262"))
	for sign_i in [-1,1]:
		var n=Vector2.DOWN*sign_i
		way(o+n*5,d,span,3.,OCHRE)
		way(o+n*(r-6),d,span,11,tint)
		way(o+n*(road-11),d,span,4.5,PAINT)
		way(o+n*(road-4),d,span,6,Color("879bab"))
		way(o+n*(r-19),d,span,4,Color("f6ce71"))
		way(o+n*(road*.48),d,span,60,Color("2628321c"))
		for j in range(-6,7):
			way(o+n*((r+road)*.5)+d*j*32,n,r-road-11,1.4,Color("788691"))
		var seam=o+d*(span*.5-6)*sign_i
		way(seam,n,road*2,8,Color("1f2f40"))
		way(seam+d*2,n,road*2,2.7,Color("8698a2"))
		if i==2: arrow(o+n*road*.48,d*sign_i)
	if i==0 or i==3:
		for j in range(-5,6):
			way(o+d*j*34,Vector2.DOWN,road*2-26,1.6,Color("738698"))
	if i==1:
		for sign_i in [-1,1]:
			way(o+Vector2(0,sign_i*181),d,span,24,Color("56ad9e"))
			for j in [-1,0,1]: way(o+Vector2(127*j,sign_i*181),d,23.,3.2,PAINT)

func parking(v:Array):
	var origin=Vector2(v[1],v[2])
	var dir=Vector2.from_angle(v[3]*PI*.25)
	var n=dir.orthogonal()
	var large=v[0] in [6,8,9,10,11,12,15,17,18,19]
	var radius=77 if large else 60
	var length=305 if large else 238
	var stripe=Color("e7e9e4c5")
	if v[0] in [5,6,9]: stripe=Color("fff0bc")
	for side in [-1,1]:
		var end=origin+dir*length*.5*side
		way(end,n,radius*2,4,stripe)
		way(end-dir*side*22+n*radius,dir,44,4,stripe)
		way(end-dir*side*22-n*radius,dir,44,4,stripe)
	if v[0]>=12:
		for side in [-1,1]:
			way(origin+n*side*radius,dir,length,3,Color("f7d28d"))
	elif v[0] in [5,6,9]:
		for side in [-1,1]:
			way(origin+n*side*radius,dir,length,6.,Color("58b7ee") if v[0]==5 else Color("e6655a"))

func helipad(p:Vector2):
	var d=Vector2.ONE*186
	path(Rect2(p-d,d*2),Color("475562"),34)
	g.draw_arc(p,167,0,TAU,52,OCHRE,5,true)
	g.draw_arc(p,146,0,TAU,52,PAINT,7,true)
	for dir in [-1,1]:
		way(p+Vector2(52*dir,0),Vector2.DOWN,165,23,PAINT)
	way(p,Vector2.RIGHT,100,23,PAINT)
	for i in 12:
		var q=p+Vector2.from_angle(i*PI/6.)*168
		g.draw_circle(q,9,NAVY)
		g.draw_circle(q,5,Color("ffe56b"))

func foundation(e:Dictionary):
	g.slope=e.p.x< -L.TOWN
	var p=e.p
	var d=Vector2.RIGHT if not e.flip else Vector2.DOWN
	if e.prop_id in [L.TREE,L.MAPLE]:
		path(Rect2(p-Vector2.ONE*32,Vector2.ONE*64),Color("6b7c89"),9)
		path(Rect2(p-Vector2.ONE*30,Vector2.ONE*60),Color("e7e2d1"),8)
		path(Rect2(p-Vector2.ONE*24,Vector2.ONE*48),Color("6b895e"),5)
		for j in 9:
			var v=Vector2.from_angle(j*TAU/9.)
			g.draw_circle(p+v*15,8,Color("8cbd6c") if j%2==0 else Color("75ae66"))
	elif e.prop_id==L.STOP:
		way(p,d,210,90,NAVY)
		way(p,d,205,87,Color("d1dce0"))
		way(p+d.orthogonal()*40,d,190,7,OCHRE)
	elif e.prop_id==L.BENCH:
		way(p,d,105,55,Color("8c9da5"))
		way(p,d,102,52,Color("dbdcd5"))
	else:
		g.draw_circle(p,17,Color("718699"))
		g.draw_circle(p,13,Color("e9e5d8"))

func promenade():
	# Continuous riverside paths meet the four bridge decks. Cross streets
	# ending at the waterfront stop short of the pedestrian and bike lanes.
	for part in city.water:
		var len_y=part.size.y
		for bank in [-1,1]:
			var foot=Vector2(L.WEST if bank==-1 else L.EAST,part.get_center().y)
			var away=Vector2.RIGHT*bank
			way(foot+away*38,Vector2.DOWN,len_y,76,Color("ccd1cc"))
			way(foot+away*56,Vector2.DOWN,len_y,29,Color("55a9a0"))
			way(foot+away*56,Vector2.DOWN,len_y,2.3,Color("c3efe3"))
			way(foot+away*71,Vector2.DOWN,len_y,3,PAINT)
			way(foot+away*8,Vector2.DOWN,len_y,14,Color("738797"))
			for j in range(12,int(len_y),36):
				way(foot+away*26+Vector2(0,j-len_y*.5),Vector2.RIGHT,31,1.9,Color("889797"))
			for end in [-1,1]:
				if end==1 and part.end.y==L.MOUTH:
					way(foot+away*38+Vector2.DOWN*(len_y*.5-4),Vector2.RIGHT,76,8,Color("ccd1cc"))
				else: way(foot+away*62+Vector2.DOWN*(len_y*.5-4)*end,Vector2.RIGHT,123,8,OCHRE)
	for y in [-3000,-910,3000]:
		for x in [L.WEST-100,L.EAST+103]:
			way(Vector2(x,y),Vector2.DOWN,250,6,OCHRE)

func rail_terminal():
	# Two tracks reach the outbound platform along the southwest edge.
	var p:=Vector2(-2520,2580)
	way(p+Vector2(0,270),Vector2.RIGHT,550,116,Color("adb5b5"))
	for y in [2880,2959]:
		var origin=Vector2(-2785,y)
		way(origin,Vector2.RIGHT,810,57,Color("4c5867"))
		for j in range(-393,402,18):
			way(origin+Vector2(j,0),Vector2.DOWN,48,7,Color("8d7761"))
		for d in [-1,1]:
			way(origin+Vector2(0,d*14),Vector2.RIGHT,805,5.,Color("333e46"))
			way(origin+Vector2(0,d*14+1),Vector2.RIGHT,805,2.5,Color("ecefe7"))
		way(origin+Vector2(393,0),Vector2.DOWN,52,9.,Color("fcd065"))
	way(p+Vector2(0,263),Vector2.RIGHT,549,8.,OCHRE)

func cover(a:Vector2,b:Vector2,c:Vector2,d:Vector2,mat:ShaderMaterial):
	var layer=Polygon2D.new()
	layer.polygon=PackedVector2Array([L.projected(a),L.projected(b),L.projected(c),L.projected(d)])
	layer.vertex_colors=PackedColorArray([Color.BLACK,Color.BLACK,Color.RED,Color.RED])
	layer.material=mat
	add_child(layer)

func outskirts():
	# Split the surrounding meadow around the streets. Center-screen combat pays
	# nothing for the forest terrain when all of it is outside the viewport.
	for r in [Rect2(-5800,-5900,2600,9100),Rect2(-3200,-5900,6400,2700),Rect2(3200,-5900,2600,9100)]:
		var q=poly(r)
		cover(q[0],q[1],q[2],q[3],meadow)
	for i in range(-4,4):
		var p=Vector2(i*1024.,-4200.)
		for r in [Rect2(p,Vector2(1024,1000)),Rect2(-4200.,i*1024.,1000.,1024.),Rect2(3200.,i*1024.,1000.,1024.)]:
			piece(r.position,wildflowers.bind(r))
	for j in range(1,L.SHORE.size()):
		var a:Vector2=L.SHORE[j-1]
		var b:Vector2=L.SHORE[j]
		if a.x!=L.WEST: cover(Vector2(a.x,L.TOWN),Vector2(b.x,L.TOWN),b,a,dunes)
		cover(a,b,b+Vector2(0,2500),a+Vector2(0,2500),surf)
		if a.x!=L.WEST: piece(a,beach.bind(a,b,j))
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
		piece(d*L.TOWN,shoulder.bind(d))
		piece(d*L.LIMIT,edge_fence.bind(d))
	for trail in L.TRAILS:
		piece(trail.front(),footpath.bind(trail))
	for pair in [[Vector2(-3200,-910),Vector2(-3570,-910)],[Vector2(-3200,-2030),Vector2(-3870,-2030)],[Vector2(-2040,-3200),Vector2(-2040,-3608)],[Vector2(0,-3200),Vector2(0,-3528)],[Vector2(-3500,848),Vector2(-3810,781)],[Vector2(-3570,300),Vector2(-3920,236)],[Vector2(3200,300),Vector2(3670,225)],[Vector2(3200,-2030),Vector2(3590,-2130)],[Vector2(3200,1310),Vector2(3595,1310)]]:
		piece(pair[0],footpath.bind(pair,85.))
	for p in [Vector2(-3570,-910),Vector2(-3870,-2030),Vector2(-2040,-3608),Vector2(0,-3528),Vector2(-3500,848),Vector2(-3570,300),Vector2(3670,225),Vector2(3590,-2130),Vector2(3595,1310)]:
		piece(p,junction.bind(p))
	piece(Vector2(-3920,236),lookout)
	for i in L.PIERS.size():
		var pier=L.PIERS[i]
		piece(pier.position,dock.bind(pier,i))

func footpath(route:Array,width:=114.):
	g.slope=true
	var rng=RandomNumberGenerator.new()
	rng.seed=int(route[0].x*3-route[0].y)
	for layer in 5:
		var size=width*[1.4,1.293,1.16,1.081,1.][layer]
		var color=[Color("5969373d"),Color("7f8b4e9f"),Color("857e49"),Color("c79958"),Color("e9c487")][layer]
		for j in range(1,route.size()):
			var a:Vector2=route[j-1]
			var b:Vector2=route[j]
			strip(a,b,size,color)
			if j+1<route.size(): g.draw_circle(b,size*.5,color)
	for j in range(1,route.size()):
		var a:Vector2=route[j-1]
		var b:Vector2=route[j]
		var d=a.direction_to(b)
		var n=d.orthogonal()
		var distance=a.distance_to(b)
		var samples=ceili(distance/12.)
		for k in samples:
			var t=(k+.5)/samples
			var pt=a.lerp(b,t)
			var offset=rng.randf_range(-.4,.4)*width
			way(pt+n*offset,d,rng.randf_range(7,40),rng.randf_range(2,10),Color("bf8d4540") if k%3 else Color("fff4bf69"))
			for side in [-1,1]:
				var q=pt+side*n*width*rng.randf_range(.453,.689)
				if k%3: way(q,d,rng.randf_range(5,17),rng.randf_range(2,7),Color("8e894d9d"))
				if k%4==0: pebble(q+rng.randf_range(-.13,.06)*side*n*width,rng.randf_range(2.6,7.9),Color("998573"),d)
				if rng.randf()<.6: tuft(q+side*n*width*.17,rng,d)
			if rng.randf()<.35: pebble(pt+n*offset,rng.randf_range(1.7,4.6),Color("bda577"),d)
		if absf(a.x-b.x)>320 and b.x<=-3500 and a.x<=-3200 and width>100.:
			for k in range(6,ceili(distance/18.)-5):
				var q=a+d*k*18.
				if k%8 in [0,1]: continue
				var beam_width=width*rng.randf_range(.73,.81)
				way(q,n,beam_width,11,Color("92643c"))
				way(q+d*2,n,beam_width,7,Color("c69a68"))
				way(q+d*5,n,beam_width-1,2,Color("ffe1a6"))
				for sign_f in [-1,1]:
					g.draw_circle(q+n*(beam_width*.5-7)*sign_f,1.85,Color("674536"))

func tuft(p:Vector2,rng:RandomNumberGenerator,d:=Vector2.RIGHT):
	var n=d.orthogonal()
	for k in 3:
		var lean=(k-1)*4
		var sz=rng.randf_range(5.,12.)
		var tip=p-Vector2.ONE*sz+n*lean
		var mid=p+n*lean*.3
		g.draw_colored_polygon(PackedVector2Array([mid-d*2,tip,mid+d*2]),[Color("4e7b39"),Color("90bb4b"),Color("b4d557")][k])

func pebble(p:Vector2,size:float,c:Color,d:=Vector2.RIGHT):
	var n=d.orthogonal()
	g.draw_colored_polygon(PackedVector2Array([p-d*size,p-n*size*.84,p+d*size*.97,p+n*size*.83]),c.darkened(.24))
	g.draw_colored_polygon(PackedVector2Array([p-d*size,p-n*size*.84,p+d*size*.77-Vector2.ONE*size*.3,p+n*size*.57]),c.lightened(.22))

func beach(a:Vector2,b:Vector2,index:int):
	g.slope=true
	var rng=RandomNumberGenerator.new()
	rng.seed=758+index*617
	var len_x=b.x-a.x
	var center=Vector2((a.x+b.x)*.5,3260)
	var d=Vector2.RIGHT
	var side=Vector2.DOWN
	# Continuous coastal boardwalk, stopping on both sides of the estuary.
	way(center,d,len_x,124,Color("5f4237"))
	var count=ceili(len_x/18.)
	var interval=len_x/count
	for k in count:
		var p=Vector2(a.x+interval*(k+.5),center.y)
		way(p,side,115,interval-1.,Color("bb865a").lightened(rng.randf_range(.015,.19)))
		way(p+d*(interval*.5-2.),side,116,1.65,Color("ffdd9b"))
		way(p-d*3+side*rng.randf_range(-24,24),side,38,1.26,Color("8e5f3d8e"))
	for sign_f in [-1,1]:
		way(center+side*sign_f*55,d,len_x,7.5,Color("764e3c"))
		way(center+side*sign_f*54,d,len_x,3.5,Color("ffe2a5"))
	for i in int(len_x*.12):
		var p=a.lerp(b,rng.randf())
		p.y=rng.randf_range(3344,p.y-20)
		var c=[Color("cea96d"),Color("f6d49d"),Color("f6ebe1")][rng.randi()%3]
		pebble(p,rng.randf_range(1.9,5.),c)
		for j in 3:
			var q=p+Vector2(rng.randf_range(-14,13),rng.randf_range(-13,13))
			way(q,d,rng.randf_range(1,6),rng.randf_range(1,2.3),Color("bd986489"))
	for i in int(len_x*.019):
		var p=Vector2(lerpf(a.x,b.x,rng.randf()),rng.randf_range(3327,3390))
		for j in 5: tuft(p+Vector2(rng.randf_range(-12,12),rng.randf_range(-6,7)),rng)

func dock(r:Rect2,index:int):
	var d=Vector2.DOWN
	var n=Vector2.RIGHT
	var len_y=r.size.y
	var breadth=r.size.x
	var m=r.get_center()
	var center=Vector2(m.x,r.position.y)
	var rng=RandomNumberGenerator.new()
	rng.seed=716+index
	for k in 3:
		var offset=Vector2(24.-k*4.,11.-k*3)
		way(m+offset,d,len_y+18-k*7,breadth+12-k*5,Color("11253c29"))
	way(m+Vector2.ONE*8,d,len_y,breadth,Color("443334"))
	way(m+Vector2.ONE*3,d,len_y,breadth,Color("794b35"))
	way(m,d,len_y,breadth,Color("4f3a31"))
	var count=ceili(len_y/21.)
	var step=len_y/count
	for k in count:
		var p=center+d*step*(k+.5)
		var hue=[Color("b5744d"),Color("bc885f"),Color("aa6d43")][index]
		way(p,n,breadth-5,step-2.,hue.lightened(rng.randf_range(.07,.26)))
		way(p-d*(step*.5-2.),n,breadth-5,1.6,Color("ffe1a7"))
		for q in 4:
			var offset=n*rng.randf_range(-.3,.3)*breadth+d*rng.randf_range(-7,7)
			way(p+offset,n,rng.randf_range(20.,58.),1.45,Color("693c355e"))
		for sign_f in [-1,1]:
			way(p+n*(breadth*.5-20)*sign_f,n,3.5,3.5,Color("624436"))
	for sign_f in [-1,1]:
		var edge=center+n*(breadth*.5-8)*sign_f
		strip(edge,edge+d*len_y,14,Color("714730"))
		strip(edge-n*3,edge-n*3+d*len_y,7,Color("ddb579"))
		var poles=ceili((len_y-81)/110.)
		var previous=edge
		for j in range(poles+1):
			var p=edge+d*lerpf(74.,len_y-12.,float(j)/poles)
			if j>0 and (j<4 or j==poles):
				var mid=(previous+p)*.5-Vector2.ONE*3.
				var high=Vector2.ONE*13.
				for delta in [0.,-1.5]:
					var v=Vector2.ONE*delta
					var color=Color("6a4c36") if delta==0 else Color("efcc91")
					var size=6. if delta==0 else 2.1
					strip(previous-high+v,mid+v,size,color)
					strip(mid+v,p-high+v,size,color)
			previous=p
			post(p,11.,j==poles)
			if j in [1,4] and sign_f==1: life_ring(p+n*11.-Vector2.ONE*10.)
			elif j>=4 and j<poles and sign_f<0: cleat(p-n*9+d*42.)
	way(center+d*(len_y-7),n,breadth-29,10,Color("714730"))
	way(center+d*(len_y-9),n,breadth-29,4,Color("ffe1a7"))
	for k in range(3):
		var q=center+d*(len_y-52.+k*6.)
		way(q,n,breadth*.39-k*13,3.6,Color("f8e9c0cd"))
	if index==2:
		for sign_f in [-1,1]:
			var start=center+n*(breadth*.5-26)*sign_f
			strip(start+d*75.,start+d*(len_y-31),8.,Color("363f43"))
			for i in range(83,int(len_y)-42,22):
				way(start+d*i,d,13.,8.,OCHRE)

func post(p:Vector2,sz:float,light:=false):
	var high=p-Vector2.ONE*sz*1.85
	strip(p+Vector2(6,0),p+Vector2(21,-1),sz*1.8,Color("3c283b50"))
	strip(p,high,sz*2.68,Color("53352c"))
	strip(p-Vector2(3,-3),high-Vector2(3,-3),sz*.96,Color("845639"))
	g.draw_circle(high,sz*1.36,Color("49352f"))
	g.draw_circle(high,sz,Color("ddab73"))
	g.draw_circle(high,sz*.67,Color("a37548"))
	if light:
		g.draw_circle(high,sz,Color("445363"))
		g.draw_circle(high-Vector2.ONE*3,sz*.66,Color("fff6a4"))

func lookout():
	g.slope=true
	var m=Vector2(-3910,228)
	var radius=179.
	g.draw_circle(m,radius+8,Color("40382d"))
	g.draw_circle(m,radius+4,Color("9a6944"))
	g.draw_circle(m,radius,Color("624737"))
	for j in range(-10,11):
		var q=m+Vector2(j*17,0)
		var extent=2.*sqrt(radius*radius-(absi(j)*17.+7.)**2)
		way(q,Vector2.DOWN,extent,15.75,Color("cd9360") if j%3 else Color("d29b6c"))
		way(q-Vector2(6.,0),Vector2.DOWN,extent,1.8,Color("ffe1a4"))
	g.draw_arc(m,radius-8,0,TAU,72,Color("895334"),12.,false)
	for j in range(3,15):
		var q=m+Vector2.from_angle(j*PI/9.)*(radius-7)
		post(q,10.,j%3==0)

func landing(h:Dictionary):
	var m:Vector2=h.p
	var axis=Vector2.RIGHT if h.flip else Vector2.DOWN
	var side=axis.orthogonal()
	var side_len=h.bounds.size.x+63.
	var wood=[Color("a1a9ae"),Color("b98960"),Color("8097a3"),Color("845338")][h.art-20]
	var trim=[Color("f05349"),Color("e95540"),Color("2883b1"),Color("326348")][h.art-20]
	var count=ceili(side_len/23.)
	var step=side_len/count
	way(m+Vector2.ONE*7.,axis,side_len+9.,side_len+9.,Color("3d2d3749"))
	way(m+Vector2.ONE*3.,axis,side_len+6.,side_len+6.,wood.darkened(.57))
	way(m,axis,side_len,side_len,wood.darkened(.43))
	for k in count:
		var q=m+axis*(k+.5-count*.5)*step
		var c=wood.lightened(.14+float((k*13)%5)*.024)
		way(q,side,side_len-6.,step-1.5,c)
		way(q-axis*(step*.5-2.),side,side_len-6.,1.6,wood.lightened(.5))
		if k%2:
			var cut=q+side*((k%5)*.13-.24)*side_len
			way(cut,axis,step,1.55,wood.darkened(.3))
	for sign_f in [-1,1]:
		var a=m+side*sign_f*(side_len*.5-8.)
		way(a,axis,side_len,12.,wood.darkened(.55))
		way(a,axis,side_len,7.,wood.lightened(.5))
		for k in [-1,1]:
			var cap=a+axis*(side_len*.5-9.)*k
			way(cap,axis,14.,14.,trim)
	var entry=m+axis*(side_len*.5+8.)
	for k in range(4):
		var p=entry+axis*(k*9.-9.)
		way(p,side,101-k*2,9.,wood.darkened(.3))
		way(p-axis*2.,side,99-k*2,5.,wood.lightened(.56))
	for sign_f in [-1,1]:
		var q=entry+side*(side_len*.25+24)*sign_f-axis*12.
		var extent=side_len*.5-62.
		way(q,side,extent,10.,wood.darkened(.44))
		way(q-axis*2.,side,extent,5.,wood.lightened(.4))
		for i in [-1,1]:
			post(q+side*(extent*.5-5.)*i,7.,true)

func life_ring(p:Vector2):
	# Built from arcs in the vertical plane of the pier rail.
	var lateral=Vector2.DOWN*18.
	var vertical=Vector2.ONE*22.
	for j in range(18):
		var a=j*TAU/18.
		var b=(j+1)*TAU/18.
		var q0=p+lateral*cos(a)+vertical*sin(a)
		var q1=p+lateral*cos(b)+vertical*sin(b)
		var c=Color("fff3d7") if j%5<2 else Color("ed5530")
		strip(q0,q1,12.,Color("5b453c"))
		strip(q0-Vector2.ONE*2.,q1-Vector2.ONE*2.,8.,c)
		g.draw_circle(q0-Vector2.ONE*2.,4.,c)

func cleat(p:Vector2):
	way(p,Vector2.DOWN,23.,15.,Color("482c22"))
	way(p-Vector2.ONE*3.,Vector2.DOWN,21.,11.,Color("808b8e"))
	way(p-Vector2.ONE*4.,Vector2.DOWN,12.,9.,Color("283242"))
	way(p-Vector2.ONE*8.,Vector2.DOWN,26.,6.,Color("e8e7e0"))

func junction(p:Vector2):
	g.slope=true
	g.draw_circle(p,54.,Color("e9c487"))
	var rng=RandomNumberGenerator.new()
	rng.seed=int(p.x*2+p.y)
	for i in 21:
		var tilt=Vector2.from_angle(rng.randf()*TAU)
		var q=p+tilt*rng.randf_range(13.,51.)
		way(q,tilt,rng.randf_range(6,19),rng.randf_range(2,5),Color("c596577a") if i%2 else Color("f2d59c"))

func shoulder(dir:Vector2):
	g.slope=true
	var axis=Vector2.RIGHT if dir==Vector2.UP else Vector2.DOWN
	var d=dir*L.TOWN
	var spans=[Vector2(-L.TOWN,L.TOWN)]
	if dir==Vector2.UP: spans=[Vector2(-L.TOWN,L.WEST-74.),Vector2(L.EAST+74.,L.TOWN)]
	for span in spans:
		var a=d+axis*span.x
		var b=d+axis*span.y
		strip(a+dir*18,b+dir*18,36.,Color("647381"))
		strip(a+dir*15,b+dir*15,26.,Color("b5c2bf"))
		strip(a+dir*4,b+dir*4,3.,Color("f4f3dc"))
		strip(a+dir*25,b+dir*25,4.,Color("98a798"))
		for j in range(0,int(span.y-span.x)-12,46):
			strip(a+axis*j+dir*3.,a+axis*j+dir*28.,1.6,Color("75818a"))
	var coords=L.XS if axis==Vector2.RIGHT else L.YS
	for v in coords:
		if axis==Vector2.RIGHT and v>L.WEST-70 and v<L.EAST+70: continue
		var p=d+axis*v
		var radius=L.road_r(v)-18.
		for sign_f in [-1,1]:
			way(p+axis*sign_f*(radius-26.),axis,50.,10.,OCHRE)
			way(p+axis*sign_f*(radius-26.)-dir*3,axis,50.,2.,Color("fff3bd"))
			var q=p+axis*sign_f*(radius-17.)+dir*23.
			post(q,8.,true)

func edge_fence(dir:Vector2):
	# Trail boundary is visible at the movement limit, outside the waterside.
	g.slope=true
	var axis=Vector2.RIGHT if dir==Vector2.UP else Vector2.DOWN
	var spans=[Vector2(-L.LIMIT,L.coast_y(dir.x*L.LIMIT)-36.)]
	if dir==Vector2.UP: spans=[Vector2(-L.LIMIT,L.WEST-79.),Vector2(L.EAST+79.,L.LIMIT)]
	for span in spans:
		var n=ceili((span.y-span.x)/122.)
		var step=(span.y-span.x)/n
		var origin=dir*L.LIMIT+axis*span.x
		for i in range(n):
			var p=origin+axis*i*step
			var a=p-Vector2.ONE*10.
			strip(a,a+axis*step,7.,Color("513e2c"))
			strip(a-Vector2.ONE*2.,a-Vector2.ONE*2.+axis*step,3.,Color("bc9663"))
			post(p,8.,i%4==0)
		post(origin+axis*(span.y-span.x),8.,true)

func wildflowers(r:Rect2):
	g.slope=true
	var rng=RandomNumberGenerator.new()
	rng.seed=int(r.position.x*10001+r.position.y*97+3417.)
	for j in range(29):
		var center=r.position+Vector2(rng.randf(),rng.randf())*r.size
		if center.x>392. and center.x<1103. or center.y>3130.: continue
		if maxf(absf(center.x),absf(center.y))<L.TOWN+86.: continue
		var t=Vector2.from_angle(rng.randf_range(0,TAU))
		var c=[Color("ffe47c"),Color("fff7d9"),Color("edaaf1"),Color("91cbed")][rng.randi()%4]
		var blooms=j%3==0
		for k in 8:
			var q=center+t*rng.randf_range(-56.,56.)+t.orthogonal()*rng.randf_range(-25.,25.)
			way(q,t,rng.randf_range(9.,27.),rng.randf_range(3.,8.),Color("4669365c"))
			tuft(q,rng,t)
			if blooms and k%3:
				var high=q-Vector2.ONE*rng.randf_range(7.,15.)
				strip(q,high,1.8,Color("4c7930"))
				g.draw_circle(high,4.5,Color("4d662761"))
				g.draw_circle(high-Vector2.ONE,3.9,c)
				g.draw_circle(high-Vector2.ONE*2,1.9,Color("ffb526"))

func channel_marks():
	for index in 2:
		var base=Vector2(L.WEST-22. if index==0 else L.EAST+22.,L.MOUTH-18.)
		var lens=Color("41dfab") if index==0 else Color("fc5547")
		# The two markers sit on the ends of the breakwaters.
		var top=base-Vector2.ONE*63.
		g.draw_circle(base,18.,Color("314255"))
		g.draw_circle(base-Vector2.ONE*4,16.,Color("8b96a5"))
		strip(base-Vector2.ONE*4,top,19.,Color("243c47"))
		strip(base-Vector2.ONE*4,top,14.,lens.darkened(.3))
		for cap in [13.,36.,55.]:
			var at=base-Vector2.ONE*cap
			strip(at-Vector2.ONE*4.,at+Vector2.ONE*4.,14.5,Color("faf3e0"))
		strip(base-Vector2(6,2),top-Vector2(2,-2),2.6,Color("ffffff91"))
		for step in [0.,13.]:
			var joint=top-Vector2.ONE*step
			g.draw_circle(joint,15.,Color("324152"))
			g.draw_circle(joint-Vector2.ONE*1.8,11.,Color("a7b2b9"))
		strip(top-Vector2.ONE*2,top-Vector2.ONE*14.,18.,Color("142833"))
		strip(top-Vector2.ONE*2,top-Vector2.ONE*14.,13.,lens)
		g.draw_circle(top-Vector2.ONE*9.,4.,Color("fffae8"))
		g.draw_circle(top-Vector2.ONE*10.,19.,Color(lens,.22))
		for k in range(5):
			var q=base+Vector2((12+k*9)*(-1 if index==0 else 1),13+4*(k%2))
			pebble(q,10.+k%2*5.,Color("817e74"))
