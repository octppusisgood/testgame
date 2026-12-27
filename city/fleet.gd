extends RefCounted
## Frame 0 looks screen-right. The other seven cels advance by 45° in
## ground space. Their apparent diagonal angle is atan(1/2), matching lanes.
const Layout=preload("res://city/layout.gd")
const CELL:=Vector2i(384,336)
const FOOT:=Vector2(192,222)
const DEPTH := .86602540378
const ATLAS := "res://sprites/fleet/%02d.png"
# Width of the virtual orthographic camera in metres. Ground scale is kept
# fixed within families; larger vehicles use a small readability adjustment.
const SPAN := [5.65,5.85,5.15,5.65,5.85,5.85,7.,6.3,7.85,8.4,8.2,8.65,10.4,8.4,6.75,8.15,6.55,7.75,8.35,8.8,13.1,14.6]
const PPM := [43.,43.,43.,43.,43.,43.,42.,42.,40.,39.,39.,39.,35.,36.,41.,38.,41.,38.,37.,37.,32.,31.]
const BODY := [4.45,4.64,3.94,4.45,4.62,4.64,5.6,4.92,6.3,6.64,6.5,7.,6.45,5.0,5.24,6.4,5.15,6.1,6.63,7.,9.6,10.7]
const BEAM := [1.8,1.94,1.77,1.8,1.92,1.88,2.33,2.04,2.37,2.48,2.43,2.43,3.35,2.75,2.36,2.46,2.08,2.7,2.98,2.54,2.8,3.0]
const ROTOR := [Vector3(.52,2.83,0.),Vector3(.7,3.57,0.)]
# Maximum height above FOOT measured over all 8 cels. Keeping this value
# fixed while steering prevents the durability bar jumping between cels.
const ROOFS := [85,93,95,85,116,111,159,133,174,150,154,176,158,139,134,153,108,148,153,138,182,197]
const Ink=preload("res://combat_ink.gd")
# Local front and rear bulb centres. Coordinates match the grille and
# armour geometry, including the offset tracks of both tank variants.
const LAMP_Y=[.685,.576,.685,.685,.854,.685,.728,.728,.815,.815,.815,.815,1.225,1.053,1.117,.815,.854,1.117,1.227,.815]
const LAMP_Z=[.612,.655,.593,.612,.645,.632,.696,.667,.796,.796,.796,.796,1.477,1.189,.721,.796,.683,.820,.914,.796]
var sheets:Dictionary={}
const Wear=preload("res://city/vehicle_damage.gd")
var wear=Wear.new()

static func frame(dir:Vector2)->int:
	return posmod(roundi(dir.angle()/(PI*.25))+1,8)

static func region(model:int,dir:Vector2)->Rect2:
	return Rect2(Vector2(frame(dir)*CELL.x,0),CELL)
static func scale_for(model:int)->float:
	return SPAN[model]*PPM[model]/float(CELL.x)
static func radius(model:int)->float:
	return BEAM[model]*PPM[model]*.50

static func max_hp(model:int)->float:
	return 360. if model>=12 else 175.

static func health_color(ratio:float)->Color:
	return Color("ff684e") if ratio<=.30 else (Color("ffbd45") if ratio<=.65 else Color("65edcd"))

func sheet(model:int)->Texture2D:
	if not sheets.has(model): sheets[model]=load(ATLAS%model)
	return sheets[model]

# Do not recover a driving angle from the atlas cell number. Ground space
# rotates 45 degrees before the camera foreshortens its vertical axis.
static func yaw(dir:Vector2)->float:
	return dir.angle()+PI*.25

static func slope(car:Dictionary)->float:
	return Layout.GRADE if car.p.x< -Layout.TOWN else 0.

static func axis_on_map(dir:Vector2,grade:=0.)->Vector2:
	return Vector2((dir.x-dir.y)*.70710678,(dir.x+dir.y)*.35355339+dir.x*grade)

static func project(model:int,dir:Vector2,at:Vector3,grade:=0.)->Vector2:
	var ground:=Vector2(at.x,at.z).rotated(dir.angle())
	return (axis_on_map(ground,grade)-Vector2(0.,DEPTH*at.y))*PPM[model]

# A lower resolution viewport for each visible crew-driven vehicle.
# Unoccupied and off-screen cars never create render targets.
var pilot_views:Dictionary={}
var occupied:Dictionary={}
var shadow_mesh:ArrayMesh
# The footprint is always an affine transform of these three layers.
# Build the local hull just once for parked cars and active drivers.
func build_shadow()->ArrayMesh:
	var geometry=preload("res://city/pavement.gd").new()
	for j in 3:
		var x:=1.04-j*.039
		var y:=1.17-j*.098
		geometry.draw_colored_polygon(PackedVector2Array([Vector2(-x,-y*.64),Vector2(-x*.91,-y),Vector2(x*.89,-y),Vector2(x,-y*.61),Vector2(x,y*.62),Vector2(x*.92,y),Vector2(-x*.92,y),Vector2(-x,y*.7)]),Color(.045,.078,.145,.152))
	return geometry.make_mesh()

var last_visible:Dictionary={}
func prepare_pilots(view,pose_source):
	var field:Dictionary=view.game.s.field
	var now:=Engine.get_process_frames()
	occupied.clear()
	for member in field.members:
		if member.job!=9 or member.hp<=0 or member.seat<0 or member.seat==field.riding or member.seat>=field.cars.size(): continue
		var slot:=int(member.seat)
		var car:Dictionary=field.cars[slot]
		if car.hp<=0.: continue
		var p:Vector2=view.game.screen(car.p)
		if p.x< -202 or p.x>1482 or p.y< -130 or p.y>1090: continue
		if not pilot_views.has(slot):
			var layer=pose_source.new()
			layer.supersample=1
			view.add_child(layer)
			pilot_views[slot]=layer
		occupied[slot]=car
		last_visible[slot]=now
		pilot_views[slot].update_pose(car,Wear.level(car.hp/max_hp(car.model)),slope(car))
	for slot in pilot_views.keys():
		if now-last_visible[slot]>90:
			pilot_views[slot].queue_free()
			pilot_views.erase(slot)
			last_visible.erase(slot)

func draw(view,e,p:Vector2,pose=null):
	var s=view.game.s
	if p.x< -202 or p.x>1482 or p.y< -130 or p.y>1090: return
	var model:int=e.model
	var stage=Wear.level(e.hp/max_hp(model))
	var age:float=s.time-e.get("wreck_at",-99.)
	var wreck=stage==4
	var controlled=s.field.riding>=0 and is_same(s.field.cars[s.field.riding],e)
	var pilot=false
	if not controlled:
		for slot in occupied:
			if is_same(occupied[slot],e):
				pilot=true
				pose=pilot_views.get(slot)
				break
	var active=(controlled or pilot) and not wreck
	var actual=scale_for(model)
	var angle:=yaw(e.dir)
	var head:=Vector2.from_angle(angle)
	var grade:=slope(e)
	var shift=Vector2(0,-104.+4.*sin(s.time*3.)) if e.fly and active else Vector2.ZERO
	var center=p+shift
	var body=Rect2(center-FOOT*actual,Vector2(CELL)*actual)
	var player=view.game.screen(s.player)-Vector2(0,31.+s.height*view.game.art_scale)
	var obscured=not wreck and not controlled and body.grow(-6).has_point(player) and p.y>=player.y+12.
	if not e.fly and not active:
		obscured=obscured and absf(player.x-center.x)<(absf(head.x)*BODY[model]+absf(head.y)*BEAM[model])*PPM[model]*.51
	var tint=Color(1.,1.,1.,.41) if obscured else Color.WHITE
	var hit=clampf(1.-(s.time-e.get("hit_at",-2.))/.14,0.,1.)
	if hit>0.: tint=tint.lerp(Color(1.5,.62,.46,tint.a),hit)
	var base=p+Vector2(7,4) if not (e.fly and active) else p+Vector2(43,11)
	var front:=axis_on_map(e.dir,grade)
	var side:=axis_on_map(e.dir.orthogonal(),grade)
	var x=front*(BODY[model]*PPM[model]*.49)
	var y=side*radius(model)
	if wreck: Wear.ground(view,p,x,y,age)
	if not shadow_mesh:shadow_mesh=build_shadow()
	view.draw_mesh(shadow_mesh,null,Transform2D(x,y,base),Color(1.,1.,1.,tint.a))
	if not active and view.game.party:
		for slot in view.game.senses.lights.drivers:
			if slot<s.field.cars.size() and is_same(e,s.field.cars[slot]):active=not wreck
	var lit:bool=active and stage<3 and e.get("headlights",view.game.night())
	var appearance:int=3 if wreck and age<.12 else stage
	if pose!=null and pose.matches(e,appearance,grade):
		pose.draw_body(view,center,actual,tint)
	else:
		# A parked car can have any saved yaw. Align the closest baked cel
		# around the ground anchor when the live layer belongs to another car.
		var cell:=frame(e.dir)
		var source:=Vector2.from_angle(cell*PI*.25)*Vector2(1.,.5)
		var turn:=source.angle_to(front)
		var aligned:=absf(turn)<.00001
		if not aligned: view.draw_set_transform(center+view.kick,turn)
		var top:Vector2=body.position if aligned else -FOOT*actual
		if stage==0: view.draw_texture_rect_region(sheet(model),Rect2(top,body.size),region(model,e.dir),tint)
		else: wear.sprite(view,model,appearance,cell,top,actual,tint)
		if not aligned: view.draw_set_transform(view.kick)
	if active and stage<3:
		var reverse:bool=controlled and s.vel.dot(e.dir)<-3.
		running_lights(view,e,center,front,grade,stage,lit,reverse,s.time)
	if stage!=0:
		var velocity=view.game.iso(s.vel) if controlled else Vector2.ZERO
		Wear.effects(view,e,stage,center,x,y,PPM[model],age,tint.a,velocity)
	if wreck: return
	if e.fly:
		var hub=center+project(model,e.dir,ROTOR[model-20],grade)
		var len_r=PPM[model]*(4.52 if model==20 else 5.084)
		var spin=angle+(s.time*14.5 if active else .78)
		for i in 4:
			var h=Vector2.from_angle(spin+i*PI*.5)
			var run=h*Vector2(1.,.5)*len_r
			var across=h.orthogonal()*Vector2(1.,.5)*3.9
			view.draw_colored_polygon(PackedVector2Array([hub+across*.5,hub-across*.5,hub+run-across,hub+run+across]),Color(.06,.11,.14,tint.a*(.61 if active else .97)))
			view.draw_line(hub+run*.92,hub+run,Color(1.,.73,.22,tint.a),3.,true)
			if active:
				var points=PackedVector2Array()
				for j in 8: points.append(hub+h.rotated(-j*.082)*Vector2(1.,.5)*len_r)
				view.draw_polyline(points,Color("d2efed3c"),2.4,true)
		view.draw_circle(hub,5.,Color("182636"),true,-1,true)
		view.draw_circle(hub,3.,Color("8c9aa9"),true,-1,true)
	if stage<3 and model in [5,6,9] and (active or view.game.night()):
		var at={5:Vector3(-.212,1.65,0),6:Vector3(1.13,2.14,0),9:Vector3(2.512,2.53,0)}[model]
		var k=1. if fmod(s.time, .542)<.271 else -1.
		var glow=center+project(model,e.dir,at+Vector3(0,0,k*.496),grade)
		var c=Color("54a8ff") if model==5 and k<0 else Color("ff5149")
		for j in 4: view.draw_circle(glow,18.-j*3.8,Color(c,.177*tint.a),true,-1.,true)
		view.draw_circle(glow,3.4,Color(1.,1.,1.,tint.a),true,-1.,true)

static func power(stage:int,side:int,time:float)->float:
	if stage>=3: return 0.
	if stage==2 and side<0: return .18 if fposmod(time*4.,1.)<.26 else .62
	return 1.

static func bulb(v,position:Vector2,col:Color,alpha:float):
	Ink.glow(v,position,15.,Color(col,.76*alpha))
	v.draw_circle(position,2.34,Color(col.lightened(.64),alpha),true,-1.,true)

static func running_lights(v,e,center:Vector2,front:Vector2,grade:float,stage:int,lit:bool,reverse:bool,time:float):
	var id:int=e.model
	if e.fly:
		var fin:=Vector3(-5.77,2.92,0.) if id==20 else Vector3(-6.43,3.31,0.)
		if fposmod(time,1.24)<.16:
			bulb(v,center+project(id,e.dir,fin,grade),Color("ff372b"),1.)
		for k in [-1,1]:
			var tip:=Vector3(.262,1.314,k*2.359) if id==20 else Vector3(-5.432,2.298,k*1.01)
			bulb(v,center+project(id,e.dir,tip,grade),Color("f83947") if k<0 else Color("42ffe5"),.9 if lit else .53)
		return
	var tracked:=id==12 or id==13
	var reach:float=BODY[id]*.5
	if tracked: reach=3.018 if id==12 else 2.344
	for k in [-1,1]:
		var strength:=power(stage,k,time)
		var z:float=LAMP_Z[id]*k
		if front.y>.04 and lit:
			var source:=Vector3(reach,LAMP_Y[id],z)
			bulb(v,center+project(id,e.dir,source,grade),Color("ffe797"),strength)
		elif front.y<-.04 and (lit or reverse):
			var tail:=Vector3(-reach+.104 if tracked else -reach,1. if tracked else LAMP_Y[id]-.015,z)
			bulb(v,center+project(id,e.dir,tail,grade),Color("ff3733"),strength*.79)
			if reverse:
				tail.z*=.78
				bulb(v,center+project(id,e.dir,tail,grade),Color("e2f3ff"),strength)

# Draw after world depth sorting, weather and combat. A lamp, a building
# label or the compact HUD must never remove a vehicle's health indicator.
func draw_bars(view):
	var w=view.game
	var d=w.s.field
	var selected:int=d.riding if d.riding>=0 else w.field.nearest_car()
	for i in d.cars.size():
		if i==selected: continue
		_bar(view,d.cars[i],false)
	if selected>=0: _bar(view,d.cars[selected],true)

func _bar(view,car:Dictionary,selected:bool):
	if car.hp<=0.: return
	var w=view.game
	var p:Vector2=w.screen(car.p)+view.kick
	if p.x<0. or p.x>1280. or p.y<0. or p.y>964.: return
	var model:int=car.model
	var max_health:=max_hp(model)
	var ratio:float=clampf(car.hp/max_health,0.,1.)
	var color:=health_color(ratio)
	var flying:bool=w.Driving.airborne(w,car)
	var ground_y:=p.y-(104. if flying else 0.)
	var bar_y:float=ground_y-ROOFS[model]-14.
	if not selected and bar_y<3.: return
	if not selected and w.s.field.riding>=0:
		var own=w.s.field.cars[w.s.field.riding]
		var anchor:Vector2=w.screen(own.p)-Vector2(0,104 if own.fly else 0)
		if absf(p.x-anchor.x)<w.Driving.size(own.model).x+34. and bar_y>anchor.y-ROOFS[own.model]-42. and bar_y<anchor.y+62.:
			# This car is in front of us. Move its bar under its wheels
			# instead of drawing it across the active car or its label.
			var f:=Vector2.from_angle(yaw(car.dir))
			bar_y=ground_y+11.+.5*Vector2(absf(f.y),absf(f.x)).dot(w.Driving.size(model))
	# If the roof is off-screen, pin the strip to the upper edge.
	if bar_y>716. or ground_y+40.<0.: return
	var caption=selected and not view.compact_hud
	var width:=130. if caption else (96. if selected else 64.)
	var height:=7. if selected else 5.
	var x:=roundf(clampf(p.x-width*.5,4.,1276.-width))
	var y:=roundf(maxf(29. if caption else 4.,bar_y))
	var ink:=Color("091521f2")
	if w.s.field.riding<0 and w.s.field.inside<0:
		var actor:Vector2=w.screen(w.s.player)+view.kick
		var top:float=(151.+w.s.height)*w.art_scale+13.
		var guard:=Rect2(actor-Vector2(47.,top),Vector2(94.,top+15.))
		var box:=Rect2(x-3.,y-(23. if caption else 2.),width+6.,height+(25. if caption else 4.))
		if box.intersects(guard):
			var original_x:=x
			var left:bool=(p.x<actor.x and guard.position.x>width+10.) or guard.end.x+width+10.>1280.
			x=roundf(clampf(guard.position.x-width-7. if left else guard.end.x+7.,4.,1276.-width))
			if selected:
				var tip:=Vector2(original_x+width*.5,ground_y)
				var start:=Vector2(x+width*.5,y+height+2.)
				if not guard.has_point(tip) and (tip.x<guard.position.x if left else tip.x>guard.end.x):
					view.draw_line(start,tip,Color(color,.66),1.3,true)
	if caption:
		var title="%s   %d / %d"%[w.cfg.cars[model][1],ceili(car.hp),int(max_health)]
		view.draw_rect(Rect2(x-3.,y-23.,width+6.,23.),ink)
		view.draw_string(view.font,Vector2(x,y-6.),title,HORIZONTAL_ALIGNMENT_CENTER,width,13,Color("f3fbfa"))
	view.draw_rect(Rect2(x-2.,y-2.,width+4.,height+4.),ink)
	view.draw_rect(Rect2(x,y,width,height),Color("3b4b56"))
	var age:float=w.s.time-car.get("hit_at",-2.)
	if age<.55:
		var prior:float=car.get("previous_hp",car.hp)/max_health
		view.draw_rect(Rect2(x,y,width*lerpf(prior,ratio,smoothstep(.11,.55,age)),height),Color("ffc6a2"))
	view.draw_rect(Rect2(x,y,maxf(1.,roundf(width*ratio)),height),color)
	for j in range(1,5):
		view.draw_rect(Rect2(x+roundf(width*j*.2),y,1.,height),Color("0c1e2a85"))
