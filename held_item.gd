extends RefCounted
## The pose sheet owns the head, torso and elbows. The independent weapon
## follows a calibrated hand socket in each view and in the three air poses.
const Art=preload("res://armament.gd")
const OFFSET=[Vector2(0,11),Vector2(-44,2),Vector2(-44,2),Vector2(-33,1),Vector2(37,61)]
const INK=Color("101421")
const LEATHER=Color("353449")

static func body(v,source:Rect2,pivot:Vector2,tip:Vector2,row:int,col:Color,cut_hem:=false):
	# Only submit torso pixels on the inside of the wrist contour. The same
	# local cut is used for all actions so a second barrel cannot show through.
	var pts=PackedVector2Array()
	var start=source.position-pivot
	var end=source.end-pivot
	pts.append(start)
	pts.append(Vector2(end.x,start.y))
	if row in [1,2,3]:
		var corner=tip-pivot
		var edge=[[],[[-49,-12],[-59,0],[-54,11],[-48,14],[-49,25],[-55,31],[-56,38]],
			[[-48,-13],[-62,-8],[-64,5],[-56,12],[-53,23],[-60,31],[-68,42]],
			[[-41,-14],[-43,-2],[-35,6],[-36,16],[-43,26],[-52,37],[-54,44]]][row]
		pts.append(Vector2(end.x,corner.y+edge[0][1]))
		for knot in edge:
			var p=corner+Vector2(knot[0],knot[1])
			if p.y<end.y-1: pts.append(p)
		var tail=pts[pts.size()-1]
		if end.y-tail.y>5:
			pts.append(Vector2(end.x,tail.y+2))
			pts.append(end)
		else: pts.append(Vector2(tail.x,end.y))
	else: pts.append(end)
	if cut_hem:
		pts.append(Vector2(11,end.y))
		pts.append(Vector2(-6,5))
		pts.append(Vector2(-22,-4))
		pts.append(Vector2(start.x,-4))
	else: pts.append(Vector2(start.x,end.y))
	v.paint_piece(v.sheets[v.Hero.STAND],pts,pivot,col)

static func glove(v,p:Vector2,rot:float,side:float):
	v.draw_set_transform_matrix(v.figure_xform*Transform2D(rot,p).scaled_local(Vector2(side,1)*.75))
	v.draw_colored_polygon(PackedVector2Array([Vector2(-9,3),Vector2(-6,-4),Vector2(2,-5),Vector2(6,-2),Vector2(5,4),Vector2(0,6)]),INK)
	v.draw_line(Vector2(-6,1),Vector2(1,-2),LEATHER,6,true)
	for j in 3:
		v.draw_line(Vector2(1+j*.4,-2+j*2.4),Vector2(4+j*.3,-2.6+j*2.4),Color("eda470"),1.4,true)
	v.draw_line(Vector2(-6,2),Vector2(-4,-3),Color("76748b"),1.2,true)
	v.draw_set_transform_matrix(v.figure_xform)

static func weapon(v,mount:Vector2,foot:Vector2,side:float,row:int,col:Color):
	var g=v.game
	var s=g.s
	var d=s.field
	if d.get("unarmed",false):
		var age:float=s.time-d.fist_at
		var extend:=smoothstep(.028,.124,age)*(1.-smoothstep(.153,.322,age))
		var forward:Vector2=g.iso(Vector2.from_angle(s.face)).normalized()
		for i in [-1,1]:
			var hand:Vector2=mount+Vector2(6.*i,4.-3.*cos(s.phase)*i)
			if i==d.fist_side: hand+=forward*24.*extend
			glove(v,hand+v.kick,forward.angle(),side)
		return
	var id:int=d.fired_id if d.melee>0 and d.fired_id>=0 else d.weapon
	var i:int=g.field.model(id)
	var age:float=s.time-d.fired_at if id==d.fired_id else 20.
	var kick:float=Art.recoil(i,age)*g.cfg.guns[id].get("kick",1.)
	var roll:float=s["reload"]/g.field.reload_time()
	var rest:float=sin(clampf(roll,0.,1.)*PI)
	var swap:float=1.-smoothstep(0.,.19,s.time-d.swap_at)
	var action:float=Art.pulse(s.time-d.cast_at,.06,.36)
	var dir:Vector2=g.iso(Vector2.from_angle(s.face)).normalized()
	var grip=mount+Vector2(0,rest*3.+swap*4.-action*5.)
	if row==4: grip+=Vector2(2,-2)
	if row==2: grip.x-=side*[.5,2.4,4.,4.,4.,2.7,1.,4.,1.][i]
	if row==1: grip.x+=side*1.2
	if i==7: grip.y-=1.5
	if d.aim_set and (d.aim+g.aim_offset).length()>110.:
		var screen_ray=(d.aim+g.screen(s.player)-(v.figure_xform*(grip+v.kick)-v.kick)).normalized()
		if screen_ray.dot(dir)>.80: dir=screen_ray
	var angle=dir.angle()
	var up=Art.KICK[i]*kick
	if i==5: up+=.04*sin(s.time*67.)*kick
	if i==4: up-=.08*Art.pulse(age-.26,.25,.58)
	if i==2: up+=.065*Art.pulse(age-.18,.16,.31)
	var pitch=rest*.44+swap*.40-up-.38*action
	if i==8:
		pitch=-.64 if d.melee<=0 else lerpf(-1.38,.86,1.-d.melee/.22)
		grip+=dir*(6. if d.melee>0 else 0.)
	angle+=pitch*side
	var length=Art.held_scale(i)
	var axis=Vector2.from_angle(angle)
	var width=Vector2(-axis.y,axis.x)*side
	var point=grip-axis*kick*Art.PULL[i]*.66
	var ratio=1.-absf(dir.y)*.33
	if row in [0,4]:
		ratio=.42 if row==0 else .47
		width=width*.64
	if i==6:
		axis=Vector2(side,0)
		width=Vector2.DOWN
		ratio=1.
	if i==8: ratio=maxf(ratio,.78)
	var base=Transform2D(axis*length*ratio,width*length,point+v.kick)
	var mat=base.translated_local(-Art.GRIP[i])
	if i!=6 or (s.time-d.cast_at>.42 and (s.ammo>0 or d.grenades>0)):
		Art.draw(v,i,v.figure_xform*mat,age,roll,s.ammo>0,col,g.field.skin(id))
	v.draw_set_transform_matrix(v.figure_xform)
	var tip=mat*Art.NOSE[i]
	if i<6 and d.mods[id][2]:
		var end=tip+axis*(10 if row not in [0,4] else 5)
		v.draw_line(tip-axis*3,end,INK,6.,true)
		v.draw_line(tip-axis*2-width,end-width,Color("697d84"),1.4,true)
		tip=end
	if i<6 and d.scopes[id]>0 and i!=4:
		var lens=point+axis*2.-width*(5.+i*.7)
		var cap=axis*(2.+1.15*d.scopes[id])
		v.draw_line(lens-cap,lens+cap,INK,5,true)
		v.draw_line(lens-cap-width,lens+cap-width,Color("7096aa"),1.3,true)
		v.draw_circle(lens+cap,1.9,Color("fd5940") if d.scopes[id]==1 else Color("80efff"),true,-1,true)
	if i<6 and d.mods[id][0]:
		var lip=mat*Vector2(184 if i!=0 else 112,129 if i==0 else 102)
		v.draw_line(lip,lip+width*7,INK,6,true)
		v.draw_line(lip+width*5,lip+width*7,Art.COLOR[i],5,true)
	if i<6 and d.mods[id][3]:
		v.draw_circle(point+axis*6.,2.4,Color("5ffaff"),true,-1,true)
	# Only the south-facing cel looks into the bore. From the back, the
	# barrel's far end is occluded. Keep tip unchanged for flashes and tracers.
	if i<6 and row==0:
		v.draw_circle(tip,2.9,Color("8094a4"),true,-1,true)
		v.draw_circle(tip,1.85,INK,true,-1,true)
	if row!=4:
		var wrist=mount+Vector2(-6*side,6)
		v.draw_line(wrist,point+Vector2(0,5),INK,8,true)
		glove(v,point+Vector2(0,5)+v.kick,pitch*side,side)
		if i in [1,2,3,4,5,7] and row in [1,2,3]:
			var other=point+axis*ratio*(16.+Art.cycle(i,age).x*length if i==2 else (8. if i==1 else 12.))+width*5
			v.draw_line(wrist+Vector2(-3*side,2),other+v.kick,INK,5.,true)
			v.draw_line(wrist+Vector2(-3*side,2),other+v.kick,Color("bf7751"),2.7,true)
			glove(v,other+v.kick+Vector2(2*side,0),pitch*side,side)
	v.barrel=v.figure_xform*tip-v.kick
	v.eject=v.figure_xform*(point+axis*3.+v.kick)-v.kick
	v.gun_axis=axis
	v.draw_set_transform(v.kick)
