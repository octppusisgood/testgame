extends RefCounted
## Ground illumination shared by the renderer and the observer code. No
## gameplay decisions ever sample a viewport, pixel, LOD or monitor setting.
const Cover=preload("res://senses/cover.gd")
const Drive=preload("res://city/driving.gd")
const Street=preload("res://city/layout.gd")
const Fleet=preload("res://city/fleet.gd")
const Imprint=preload("res://camp/imprint.gd")
const ROAD:=0
const CAMP:=1
const BEACON:=2
const HAND:=3
const CAR:=4
const FLASH:=5
const BLAST:=6
const FIRE:=7
const BASE:=8
const TINT=[Color("ffcb82"),Color("ffd690"),Color("cff6ff"),Color("fff1c0"),Color("fff2ba"),Color("ffcb73"),Color("ff8841"),Color("ff8536"),Color("65bdd6")]
var roads:Array=[]
var sources:Array=[]
var daylight:=1.
var twilight:=0.
var ambient:=1.
var fog:=1.
var drivers:Dictionary={}
var burning:Array[Vector2]=[]
var beacons:Array=[]
var night_mix:=0.
var sun:=.5

static func beam(kind:int,p:Vector2,r:float,value:float,axis:=Vector2.ZERO,half_angle:=0.,id:=0)->Dictionary:
	return {"kind":kind,"p":p,"r":r,"value":value,"axis":axis,"half":half_angle,"edge":cos(half_angle) if half_angle>0. else -2.,"id":id}

func reset(w):
	roads.clear()
	beacons.clear()
	for obj:Dictionary in w.scenery:
		if obj.get("art",-1)==20 and obj.has("house"):beacons.append(obj)
	sources.clear()
	drivers.clear()
	for item:Dictionary in w.city.furniture:
		if item.prop_id==Street.LAMP:roads.append(beam(ROAD,item.p,149.,.74,Vector2.ZERO,0.,roads.size()))

static func falloff(emitter:Dictionary,p:Vector2)->float:
	var offset:Vector2=p-emitter.p
	var d2:=offset.length_squared()
	if d2>=emitter.r*emitter.r:return 0.
	var t:=1.-sqrt(d2)/float(emitter.r)
	var gain:float=t*t*(3.-2.*t)*emitter.value
	if emitter.half>0. and d2>.1:gain*=smoothstep(emitter.edge,lerpf(emitter.edge,1.,.46),offset.dot(emitter.axis)/sqrt(d2))
	return gain

func at(p:Vector2,occluders:Array,skip:=-1)->float:
	var level:=ambient
	if level>=.99:return 1.
	for src:Dictionary in sources:
		if src.kind==HAND and src.id==skip:continue
		var value:=falloff(src,p)
		if src.kind in [ROAD,CAMP,BEACON,BASE]:value*=night_mix
		if value<.004 or not Cover.clear(p,src.p,occluders,true):continue
		level+=value
		if level>=1.:return 1.
	return level

func refresh(w,people:Array):
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var progress:float=w.day_progress()
	daylight=1.-smoothstep(.56,.635,progress)+smoothstep(.947,1.,progress)
	twilight=sin(daylight*PI)
	night_mix=smoothstep(.03,.49,1.-daylight)
	sun=clampf(progress/.615,0.,1.) if progress<.947 else 0.
	fog=[1.,.91,.76][d.weather]
	ambient=(.10+daylight*.9)*[1.,.8,.63][d.weather]
	sources.clear()
	drivers.clear()
	if daylight<.97:
		sources.append_array(roads)
		if s.portal.hp>0.:sources.append(beam(BASE,s.portal.p,202.,.53))
		for tower:Dictionary in beacons:
			if tower.house.hp<tower.house.get("max",1000.)*.32:continue
			sources.append(beam(BEACON,tower.p,861.,.77,Vector2.from_angle(s.time*.87),.107))
		for b:Dictionary in w.field.base_nodes:
			if b.hp<=0.:continue
			if b.kind=="core":
				sources.append(beam(BASE,b.p,184.,.39))
			elif b.kind=="lamp" and d.power>=d.load:
				var upgrade:float=Imprint.bonus(b)
				sources.append(beam(CAMP,b.p,188.*upgrade,.95))
				var fwd:=Vector2.from_angle(s.time*.62+float(b.id)*2.39996)
				sources.append(beam(BEACON,b.p,382.*upgrade,.96,fwd,.262))
	for vp in people:
		if vp.car>=0:
			drivers[vp.car]=true
		elif vp.torch:
			sources.append(beam(HAND,vp.p,428.*fog,.97,vp.facing,.49,vp.id))
	for m:Dictionary in d.members:
		if m.job==9 and m.hp>0. and m.seat>=0:drivers[m.seat]=true
	for i in drivers:
		if i>=d.cars.size():continue
		var c:Dictionary=d.cars[i]
		if not car_lit(w,c) or c.fly:continue
		var forward:=Drive.axis(c.dir)
		var half:=Drive.size(c.model)
		var nose:Vector2=c.p+forward*(half.x+2.)
		for side in [-1.,1.]:
			var at_head:Vector2=nose+forward.orthogonal()*half.y*.66*side
			sources.append(beam(CAR,at_head,335.*fog,.76,forward.rotated(.085*side),.36,i))
	burning.clear()
	# The damaged facade, camp and vehicle sprites have real thermal light.
	# Anchor a house fire on its street-facing edge, not deep inside its box.
	for house:Dictionary in d.houses:
		if house.hp<=0. or house.hp>house.get("max",1000.)*.65:continue
		var edge:Rect2=w.scenery[house.id].bounds
		var anchor:=edge.get_center()+edge.size*Vector2(.26,.43)
		flame(anchor,214.,s.time)
	for b:Dictionary in s.buildings:
		if b.hp<=0. or b.has("source_house") or b.hp>b.get("max",b.hp)*.30:continue
		flame(b.p,117.,s.time)
	for c:Dictionary in d.cars:
		if c.hp<=0. or c.hp>=Fleet.max_hp(c.model)*.39:continue
		flame(c.p,118.,s.time)
	for pulse:Dictionary in s.sensory.flashes:
		var t:float=(s.time-pulse.time)/pulse.life
		if t<0. or t>=1.:continue
		sources.append(beam(pulse.kind,pulse.p,pulse.radius,pulse.peak*(1.-t*t)))

func flame(where:Vector2,radius:float,time:float):
	burning.append(where)
	if daylight<.98:sources.append(beam(FIRE,where,radius,.56+.1*sin(time*13.+where.x)))

static func car_lit(w,c:Dictionary)->bool:
	return c.hp>0. and Fleet.Wear.level(c.hp/Fleet.max_hp(c.model))<3 and c.get("headlights",w.night())
