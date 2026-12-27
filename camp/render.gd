extends RefCounted
# Orthographic Cycles bakes. Z and world coordinates use the city and character metre scale.
const Salvo=preload("res://camp/salvo.gd")
const Fixtures=preload("res://camp/fixtures.gd")
const Size=preload("res://camp/sizes.gd")
const Awaken=preload("res://camp/imprint.gd")
const LEVELS=preload("res://camp/levels.png")
# Each tier is baked with its own hardware under the same four crystal stages.
const FORMS=[preload("res://camp/void3.png"),preload("res://camp/void4.png"),preload("res://camp/void_modules.png")]
const BASE=preload("res://camp/modules.png")
const ROTORS=preload("res://camp/rotors.png")
const PARTS=preload("res://camp/motion.png")
const PPM:=76.*.575
const SLOT:=Vector2(384,448)
const ARTICULATED:={2:0,5:1,8:2,22:3,7:4,13:5}
const LAMPS:={0:Vector3(.59,-1.09,.59),3:Vector3(.75,-.545,1.38),7:Vector3(-.32,-.79,.58),11:Vector3(.148,-.86,.85),13:Vector3(.39,-.56,.6),15:Vector3(.61,-.906,.65),17:Vector3(0,-.84,.54),18:Vector3(.75,-.545,1.38),20:Vector3(.55,-.19,1.4),21:Vector3(.66,-.32,1.45),23:Vector3(-.89,-1.05,.9)}
static func width(id:int)->float:
	var m:Array=Size.METRES[id]
	return (m[0]+m[1])*.70710678*PPM

static func height(id:int,level:int)->float:
	return Fixtures.HEIGHTS[level-1][id] if level>0 else Size.METRES[id][2]/Size.UNITS[id]

static func iso(x:float,y:float,z:float)->Vector2:
	return Vector2((x+y)*.70710678,(x-y)*.35355339-z*.8660254)

static func base(v,id:int,p:Vector2,k:float,color:Color,phase:=0,level:=0):
	if level>0:
		var active:bool=phase>0 and level>=Awaken.UNLOCK
		var tex:Texture2D=FORMS[level-Awaken.UNLOCK] if active else LEVELS
		var idx:=id+((phase if active else level)-1)*24
		var area:=Vector2(288,336)
		var ratio:=k*3.95/288.
		v.draw_texture_rect_region(tex,Rect2(p-Vector2(144,277)*ratio,area*ratio),Rect2(Vector2(idx%12,idx/12)*area,area),color)
		return
	var scale:=k*(3.95/384.)
	v.draw_texture_rect_region(BASE,Rect2(p-Vector2(192,336)*scale,SLOT*scale),Rect2(Vector2(id%6,id/6)*SLOT,SLOT),color)

static func part(v,id:int,p:Vector2,k:float,color:Color,frame:int,slide:=Vector2.ZERO,level:=0):
	var index:int=ARTICULATED[id]*32+posmod(frame,32)
	var pivot:=iso(0.,-.39,2.64) if id==13 else iso(0.,0.,1.64 if id==7 else .85)
	var span:=Salvo.Ports.SPAN*k
	var target:=Rect2(p+(pivot+slide)*k-Vector2(.5,Salvo.Ports.ANCHOR)*span,Vector2.ONE*span)
	index+=(level%3)*192
	v.draw_texture_rect_region(ROTORS if level>=3 else PARTS,target,Rect2(Vector2(index%24,index/24)*168,Vector2.ONE*168),color)

static func icon(v,id:int,center:Vector2,tint:Color,phase:=0,level:=0):
	var h:float=height(id,level)
	var k:=minf(16. if id in [2,5,8,22] else 19.5,39./(.86*h+1.05))
	var p=center+Vector2(0,k*h*.39)
	base(v,id,p,k,tint,phase,level)
	if ARTICULATED.has(id):
		var shade:=tint.lerp(tint*Color(.86,.62,1.28),phase*.25)
		part(v,id,p,k,shade,4,Vector2.ZERO,level)

static func draw(v,id:int,p:Vector2,w:float,tint:Color,b:Dictionary,on:bool):
	var g=v.game
	var t:float=g.s.time
	var k:float=Size.UNITS[id]*PPM*w/width(id)
	var a:=tint.a
	var preview:=b.is_empty()
	var shade=tint if on or preview or id in [0,1,6,9,23] else tint*Color(.74,.78,.85)
	if not preview:
		var half:=Vector2(1.,.49)*k*(1.32 if id in [4,10,13] else 1.92)
		v.draw_texture_rect(v.ink.bloom,Rect2(p+Vector2(.16,.07)*k-half,half*2.),false,Color(.025,.058,.1,.89*a))
	var phase:=Awaken.phase(b)
	var level:=Awaken.level(b)
	base(v,id,p,k,shade,phase,level)
	if phase>0:shade=shade.lerp(shade*Color(.86,.62,1.28),phase*.25)
	if ARTICULATED.has(id):
		if id==13 or id==7:
			var frame:=int(t*(8.67*Salvo.Ports.BLADES[level] if id==13 else 8.)) if on else 0
			part(v,id,p,k,shade,frame,Vector2.ZERO,level)
		else:
			var shot=g.defense_shots.get(b.get("id",-1))
			var axis:Vector2=shot[1] if shot!=null else Vector2(.89,.45)
			var age:float=t-shot[0] if shot!=null else 10.
			var frame:=roundi(atan2(axis.y*2.,axis.x)*16./PI)
			if age<.91 and shot!=null and shot.size()>=5:
				level=shot[3]
				phase=shot[4]
			if age<0 or age>.91:
				part(v,id,p,k,shade,frame,Vector2.ZERO,level)
			else:
				var dir:=Salvo.forward(frame)
				var slide:=Salvo.displacement(id,level,age,dir)
				var heat:Color=Awaken.Rules.TINT[phase] if phase else Salvo.HEAT[level]
				var target:Vector2=shot[2] if shot.size()>2 else Vector2.ZERO
				var far_side:=dir.y<-.18 and id!=5
				if not far_side:part(v,id,p,k,shade,frame,slide,level)
				Salvo.draw(v,id,level,age,p+slide*k,dir,k,heat,a,target)
				if far_side:part(v,id,p,k,shade,frame,slide,level)
	if preview:return
	if LAMPS.has(id):
		var pos:Vector3=LAMPS[id]
		var led:=p+iso(pos.x,pos.y,pos.z)*k
		v.ink.glow(v,led,k*.17,Color("52ffd0" if on else "ff6028",a*(.77+.18*sin(t*4.))))
	if not on:return
	match id:
		0,14,15,17:
			var center:=p+k*Vector2.UP*((2.656 if level>=3 else 2.18) if id==0 else 1.97 if id==14 else (2.396 if level>=3 else 1.34) if id==17 else .79)
			v.ink.glow(v,center,k*.59,Color("bd78ff" if id in [14,17] else "5dfff9",a*(.48+.23*cos(t*4.))))
		10:
			for light:Vector4 in Fixtures.LAMPS[level]:
				v.ink.glow(v,p+iso(light.x,light.y,light.z)*k,k*light.w*Awaken.factor(phase),Color(Awaken.Rules.TINT[phase] if phase else Color(1.,.84,.46),a*.61))
		11:
			for fan:Vector4 in Fixtures.FANS[level]:
				var hub:=p+iso(fan.x,fan.y,fan.z)*k
				for j in 3:
					var ray:=Vector2.from_angle(t*8.+j*PI/3.)*Vector2(1.,.5)*fan.w*k
					v.draw_line(hub-ray,hub+ray,Color(.62,.74,.81,.49*a),k*.16*fan.w,true)
		18:
			var target=p+iso(sin(t*4.)*.22,.05,1.37 if level>=2 else 1.31)*k
			if level<2:
				v.draw_line(p+iso(0,.06,1.53)*k,target,Color(.17,1.,.96,a),1.5,true)
			else:
				v.draw_line(p+iso(-.359 if level==2 else -.217,-.069,1.61)*k,target,Color(.17,1.,.96,a),1.5,true)
				if level>=3:v.draw_line(p+iso(.217,-.069,1.498)*k,target,Color(1.,.54,.18,a),1.5,true)

