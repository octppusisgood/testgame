extends RefCounted
## Render the server's support event. Every launch tube contributes one visible round.
## All trajectories end at b.p when b.left reaches zero, with one shared damage event.
const Salvo=preload("res://camp/salvo.gd")
const Art=preload("res://armament.gd")
const Imprint=preload("res://void_weapon.gd")
const Model=preload("res://camp/render.gd")
const SCREEN:=Rect2(-170,-190,1620,1100)
const WHITE_HOT:=Color("fff8d6")
const NAVY:=Color("101c32")
const NAME:=["曳光弹","尾翼弹","增压弹","分流弹","回旋弹","星冠弹"]
const BURST:=["破片爆炸","环形气浪","迸裂火簇","二次震波","交错爆流","星冠冲击"]

static func tint(level:int,phase:int)->Color:
	return Imprint.TINT[phase] if phase>0 else Salvo.HEAT[level]

static func fly(v,w,b:Dictionary):
	var start:Vector2=w.screen(b.origin)+v.kick
	var end:Vector2=w.screen(b.p)+v.kick
	var k:float=Model.PPM*Model.Size.UNITS[b.battery]
	flight(v,b,start,end,k,b.total-b.left+w.presentation_time)

static func trajectory(start:Vector2,end:Vector2,exit:Vector2,height:float,fan:Vector2,u:float)->Vector2:
	# Use the bore's direction at the very start, then join the parabolic flight.
	var arc:=start.lerp(end,u)+(fan+Vector2.UP*height)*(4.*u*(1.-u))
	if u>=.153:return arc
	var straight:=start+exit*(u*(.78*start.distance_to(end)+height*1.9))
	return straight.lerp(arc,smoothstep(0.,.153,u))

static func flight(v,b:Dictionary,base:Vector2,goal:Vector2,k:float,elapsed:float,scale:=1.):
	var id:int=b.battery
	var lv:int=b.level
	var phase:int=b.phase
	var heat:=tint(lv,phase)
	var dir:=Salvo.forward(b.frame)
	var mortar:=id==5
	var exit:Vector2=(dir*.46+Vector2.UP*(.888*Salvo.Z_PROJ)).normalized() if mortar else dir.normalized()
	var tips:Array=Salvo.Ports.OUTLETS[id][lv]
	var span:=goal.distance_to(base)
	var apex:=clampf((.154 if mortar else .085)*span+(114. if mortar else 55.)*scale,67.*scale,(315. if mortar else 176.)*scale)
	var launch:=Salvo.displacement(id,lv,0.,dir)
	var side:=(goal-base).normalized().orthogonal()
	if side.is_zero_approx():side=Vector2.RIGHT
	for i in tips.size():
		var delay:float=i*Salvo.STEP[id]
		if elapsed<delay or elapsed>=b.total:continue
		var u:float=(elapsed-delay)/(b.total-delay)
		var j:=Salvo.barrel_index(id,tips.size(),i)
		var origin:=base+(launch+Salvo.project(tips[j],dir))*k
		var dispersion:float=tips[j].y*.68+((i%2)-.5)*.457 if tips.size()>1 else 0.
		var fan:=side*dispersion*minf(89.*scale,span*.29)
		var height:=apex+(0. if tips.size()==1 else (i%3-1)*15.*scale)
		var p:=trajectory(origin,goal,exit,height,fan,u)
		if not SCREEN.has_point(p):continue
		var before:=trajectory(origin,goal,exit,height,fan,maxf(0.,u-.004))
		var axis:=before.direction_to(p) if u>.0001 else exit
		if axis.is_zero_approx():axis=exit
		var q:=p
		var step:=.0095+lv*.0019
		var segments:=5+lv
		var turn:=u*TAU*2.3+i*.634
		for h in segments:
			var prev:=maxf(0.,u-(h+1)*step)
			var trail:=trajectory(origin,goal,exit,height,fan,prev)
			var fade:=1.-float(h)/segments
			var thickness:=(1.9+lv*.41)*fade*scale
			v.draw_line(trail,q,Color(heat,fade*.29),thickness*2.5,true)
			v.draw_line(trail,q,Color(WHITE_HOT if h<2 else heat,fade*.81),maxf(1.,thickness*.68),true)
			if lv>=3 or phase>0:
				var wing:=axis.orthogonal()*scale*(3.6+.66*lv)
				var a:=turn+(h+1)*.724
				var offset:=wing*(sin(a) if lv>=4 else 1.)*fade
				var old:=wing*(sin(a-.724) if lv>=4 else 1.)*fade
				var rim:=Color("71fff6") if phase else Color("87edff") if lv==5 else heat
				v.draw_line(trail+offset,q+old,Color(rim,.83*fade),1.34*scale,true)
				v.draw_line(trail-offset,q-old,Color(heat,.61*fade),1.22*scale,true)
			if prev<=0.:break
			q=trail
		shell(v,p,axis,lv,phase,turn,scale*(.87 if mortar else 1.13),mortar)
		if u>.84 and i==0:
			var fade:=(u-.84)/.16
			v.ink.glow(v,goal,scale*(16.+32.*fade),Color(heat,.48*fade))

static func shell(v,p:Vector2,axis:Vector2,lv:int,phase:int,turn:float,k:float,mortar:bool):
	var hue:=tint(lv,phase)
	var tip:=axis*k
	var side:=tip.orthogonal()
	var side_color:=Color("59fff0") if phase or lv==5 else hue
	var length:=8.4 if mortar else 11.4
	var tail:=p-tip*(length*.73)
	var nose:=p+tip*length
	var width:=3.4 if mortar else 3.
	var flame:=tail-tip*(7.+lv*1.63+2.*sin(turn*3.))
	v.ink.glow(v,tail,(13.+lv*2.)*k,Color(hue,.69))
	v.draw_colored_polygon(PackedVector2Array([tail-side*width,tail+side*width,flame]),hue)
	v.draw_line(tail,flame.lerp(tail,.32),WHITE_HOT,k*1.66,true)
	if lv>=1:
		for s in [-1.,1.]:
			var fin:Vector2=side*s
			v.draw_colored_polygon(PackedVector2Array([tail-fin*.5,tail+fin*(width+3.)-tip*2.1,p+fin*1.44]),NAVY)
			v.draw_line(tail+fin*(width+2.)-tip,p+fin*1.7,hue,k*1.76,true)
	v.draw_colored_polygon(PackedVector2Array([tail-side*width,tail+side*width,p+tip*4.+side*width,nose,p+tip*4.-side*width]),NAVY)
	v.draw_line(tail+tip,p+tip*4.,Color("5f778e") if lv<3 else hue,k*(width*1.49),true)
	v.draw_line(tail+tip,p+tip*4.,WHITE_HOT,k*1.16,true)
	v.draw_colored_polygon(PackedVector2Array([p+tip*3.-side*width,p+tip*3.+side*width,nose]),hue)
	if lv>=2:
		v.draw_line(p-side*4.,p+side*4.,side_color,k*2.1,true)
		v.draw_line(tail-side*3.4,tail+side*3.4,hue,k*1.5,true)
	if lv>=4 or phase>=2:
		for j in [0.,PI]:
			var c:=p+side*(8.*sin(turn+j))+tip*(4.*cos(turn+j))
			v.draw_line(c-tip*(3.+lv),c,side_color,1.9*k,true)
			if lv==5 or phase>=3:
				v.draw_colored_polygon(PackedVector2Array([c-tip*3.,c+side*1.87,c+tip*4.4,c-side*1.87]),WHITE_HOT)
	if lv==5:
		v.ink.glow(v,nose,9.*k,hue)
		v.draw_line(nose-tip*4.,nose+tip*2.,WHITE_HOT,1.79*k,true)


static func wave(v,p:Vector2,r:float,age:float,hue:Color,power:float,segments:int,spin:=0.):
	if age<0. or age>=1.:return
	var progress:=1.-pow(1.-age,3.)
	var opacity:float=(1.-age*age)*.88
	v.draw_set_transform(p,0.,Vector2(1.,.5))
	for j in segments:
		var first:float=TAU*j/segments+spin
		var last:float=first+TAU/segments*(.82 if segments>1 else 1.)
		var rad:=maxf(.5,progress*r)
		v.draw_arc(Vector2.ZERO,rad,first,last,6 if segments>1 else 64,Color(hue,.23*opacity),power*3.1,true)
		v.draw_arc(Vector2.ZERO,rad,first,last,6 if segments>1 else 64,Color(hue,opacity),power,true)
	v.draw_set_transform(Vector2.ZERO)

static func detonate(v,p:Vector2,b:Dictionary,age:float,scale:=1.):
	if age<0. or age>=1.:return
	var lv:int=b.level
	var phase:int=b.phase
	var radius:float=b.r*scale
	if p.x< -radius-90 or p.x>1370+radius or p.y< -radius or p.y>820+radius:return
	var hue:=tint(lv,phase)
	var shock:=Color("62fcff") if phase else Color("fff3ba") if lv!=5 else Color("78ffff")
	var mortar:bool=b.battery==5
	var rotation:float=b.frame*PI/16.
	var u:=minf(age/.76,1.)
	var flare:float=1.-smoothstep(.025,.318,age)
	var growth:float=1.-pow(1.-u,4.)
	var center:=p+Vector2.UP*(radius*(.087+.279*u))
	var fade:float=1.-smoothstep(.23,.83,age)
	# Ground pressure follows the same ellipse as the damage indicator.
	wave(v,p,radius,age/.476,hue,2.2+lv*.32,1)
	if lv>=1:wave(v,p,radius*.73,(age-.066)/.441,shock,1.96,10,rotation+age*.45)
	if lv>=3:wave(v,p,radius*.943,(age-.201)/.545,hue,3.16,14,rotation-age*.26)
	if lv==5:wave(v,p,radius*.612,(age-.353)/.541,shock,2.2,1)
	if flare>0.:
		v.ink.glow(v,p,radius*1.24,Color(hue,.88*flare))
		v.ink.glow(v,center,radius*.613,Color(WHITE_HOT,.94*flare))
	if lv>=2:
		var count:=3 if lv<4 else 5 if lv==4 else 8
		for j in count:
			var t:float=(age-.061-j%3*.044)/.502
			if t<0. or t>=1.:continue
			var axis:=Vector2.from_angle(TAU*j/count+rotation+.149*sin(j*3.771))
			var at:=p+axis*radius*(.309+.22*sqrt(t))*Vector2(1.,.51)-Vector2(0.,radius*.204*t)
			var strength:=1.-smoothstep(.22,.99,t)
			var col:=Color("d2a4ff") if phase>=3 else Color("fff4d9")
			Art.burst(v,8,at,axis.angle()*.27,radius*(.186+.263*sqrt(t)),Color(col,strength*.871))
			v.ink.glow(v,at,radius*.229,Color(hue,strength*.68))
	if lv>=4 or phase>=2:
		# Streaks are fragments of the one explosion, with no second damage event.
		var rays:=7 if lv!=5 else 12
		for j in rays:
			var t:float=(age-.053-(j%4)*.021)/.628
			if t<=0. or t>=1.:continue
			var dir:=Vector2.from_angle(rotation+j*TAU/rays)
			var rise:float=4.*t*(1.-t)*(.174+.157*sin(j*1.77))
			var d:=dir*Vector2(1.,.54)
			var pos:=p+(d*(.241+.708*sqrt(t))+Vector2.UP*rise)*radius
			var a:=1.-smoothstep(.35,.97,t)
			var col:=hue if j%2==0 else shock
			var motion:=(d+Vector2.UP*(.45-t)).normalized()
			var wing:=motion.orthogonal()*scale*(2.+2.*(1.-t))
			v.draw_line(pos-motion*radius*.211,pos,Color(col,a*.47),scale*3.48,true)
			v.draw_colored_polygon(PackedVector2Array([pos-motion*radius*.117,pos+wing,pos+motion*radius*.053,pos-wing]),Color(col,a))
			v.ink.glow(v,pos,13.*scale,Color(col,a*.78))
	if fade>0.:
		var col:=Color("f3c0ff") if phase>=3 else Color("fff9ee")
		Art.burst(v,8,center,rotation*.071,radius*(.49+.586*growth),Color(col,fade),1.108 if mortar else .923)
		v.ink.glow(v,center,.532*radius,Color(hue,fade*.53))
		if age<.213:
			Art.burst(v,6,center,-rotation*.31,radius*.85,Color(WHITE_HOT,.91*(1.-age/.213)))
	if lv==5 or phase>=3:
		var length:float=radius*(.322+.668*growth)
		var strength:=1.-smoothstep(.073,.61,age)
		var ray:=Vector2.UP*length
		var side:=ray.orthogonal()*(.147*strength)
		if strength>.024:
			v.draw_colored_polygon(PackedVector2Array([p,p+ray*.39+side,p+ray,p+ray*.39-side]),Color(hue,.728*strength))
			v.draw_line(p,p+ray*.816,Color(WHITE_HOT,.945*strength),scale*(1.+5.3*strength),true)
			v.ink.glow(v,p+ray*.46,.24*radius,Color(shock,strength*.79))
	# Ejecta with gravity and distinct hot and cooling states.
	for j in 13+lv*3:
		var t:float=age/(.533+.069*(j%7))
		if t>=1.:continue
		var axis:=Vector2.from_angle(j*2.39996+rotation)
		var reach:float=radius*(.466+.49*(.5+.5*sin(j*11.373)))
		var fall:float=radius*(.149+.079*(j%4))
		var pos:=p+axis*reach*Vector2(1.,.51)*(2.*t-t*t)-Vector2.DOWN*(4.*t*(1.-t)*fall)
		var velocity:=(axis*Vector2(1.,.51)*(2.-2.*t)-Vector2.DOWN*1.59*(1.-2.*t)).normalized()
		var chip:=Color(WHITE_HOT if t<.263 else hue,1.-t*t)
		v.draw_line(pos-velocity*scale*(4.+11.*(1.-t)),pos,chip,1.94*scale,true)

