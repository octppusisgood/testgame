extends RefCounted
## Presentation only. Each gameplay attack still spends and resolves exactly once.
## +X points down the barrel. +Y points across it, Z is above the rotating mount.
const Ports=preload("res://camp/ports.gd")
const HEAT:=[Color("ffb347"),Color("ffcd66"),Color("ff8642"),Color("74e4ff"),Color("7eeaff"),Color("ffc44b")]
const STEP:={2:.036,5:.087,8:.023,22:.113}
const KICK:={2:.117,5:.104,8:.075,22:.205}
const RETURN:={2:.098,5:.172,8:.081,22:.209}
const Z_PROJ:=.8660254

static func forward(frame:int)->Vector2:
	return Vector2.from_angle(frame*PI/16.)*Vector2(1.,.5)

static func project(port:Vector3,dir:Vector2)->Vector2:
	return dir*port.x+Vector2(2.*dir.y,-.5*dir.x)*port.y+Vector2.UP*(.85+port.z)*Z_PROJ

static func barrel_index(id:int,count:int,sequence:int)->int:
	# Alternating banks, then the next pair. Mortars sweep the two rows in turn.
	if id in [2,8] and count>=4:
		return sequence/2+sequence%2*(count/2)
	return sequence

static func displacement(id:int,lv:int,age:float,dir:Vector2)->Vector2:
	var count:int=Ports.OUTLETS[id][lv].size()
	var step:float=STEP[id]
	var impulse:=age-mini(count-1,floori(age/step))*step
	var kick:float=KICK[id]*pow(clampf(1.-impulse/RETURN[id],0.,1.),2.)
	var axis:=dir*.46+Vector2.UP*(.888*Z_PROJ) if id==5 else dir
	return -axis*kick

static func draw(v,id:int,lv:int,age:float,anchor:Vector2,dir:Vector2,k:float,heat:Color,alpha:float,aim:Vector2):
	var outlets:Array=Ports.OUTLETS[id][lv]
	var step:float=STEP[id]
	var heavy:=id==5 or id==22
	var life:=.242 if heavy else .113
	var last:=mini(outlets.size()-1,floori(age/step))
	var first:=maxi(0,floori((age-life)/step)+1)
	var shot_dir:Vector2=(dir*.46+Vector2.UP*(.888*Z_PROJ)).normalized() if id==5 else dir.normalized()
	for i in range(first,last+1):
		var offset:=project(outlets[barrel_index(id,outlets.size(),i)],dir)
		var end:=anchor+k*offset
		var t:=age-step*i
		var fraction:=t/life
		var radius:=k*(.186 if heavy else .096 if id==2 else .077)
		var flare:=maxf(0.,1.-fraction*1.67)
		var length:=k*(1.019 if heavy else .686 if id==2 else .57)
		var ray:=shot_dir
		if not heavy and not aim.is_zero_approx():
			var to:=aim-k*(offset+Vector2.DOWN*.54)
			if to.dot(ray)>k*.9:
				ray=to.normalized()
		if flare>0.:
			var peak:=end+shot_dir*(length*flare)
			var mid:=end.lerp(peak,.29)
			var spread:=shot_dir.orthogonal()*radius*sqrt(flare)
			v.ink.glow(v,mid,radius*4.7,Color(heat,alpha*flare*.83))
			v.draw_colored_polygon(PackedVector2Array([end,mid+spread,peak,mid-spread]),Color(heat,alpha*.93))
			v.draw_line(end,end.lerp(peak,.81),Color(1.,.99,.87,alpha),maxf(.8,radius*.73*flare),true)
		if heavy:
			# Flight is rendered separately in world space, even if this launcher disappears.
			if fraction>.13:
				v.draw_circle(end+ray*k*(.3+fraction*.55)+Vector2.UP*k*.37*fraction,radius*(.67+fraction),Color(.82,.874,.94,.49*alpha*(1.-fraction)),true,-1.,true)
		else:
			var length_limit:=minf(187.,aim.distance_to(k*(offset+Vector2.DOWN*.54))) if not aim.is_zero_approx() else 187.
			var distance:=t*1780.
			if distance<length_limit+31.:
				var color:=Color(heat,alpha*(1.-fraction))
				var tail:=end+ray*maxf(0.,distance-31.)
				var head:=end+ray*minf(length_limit,distance)
				v.draw_line(tail,head,color,maxf(1.2,radius*(.46+lv*.049)),true)
				if lv>=2:
					v.draw_line(tail.lerp(head,.51),head,Color(1.,.98,.84,color.a),1.1,true)
				if lv>=3:
					var shift:=ray.orthogonal()*(2.1+lv*.45)
					v.draw_line(tail+shift,head,Color(heat,color.a*.84),1.27,true)
					if lv>=4:v.draw_line(tail-shift,head,Color(heat,color.a*.84),1.27,true)
					if lv==5:v.ink.glow(v,head,9.,color)

