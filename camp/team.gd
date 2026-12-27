extends RefCounted
const TEX=preload("res://camp/crew.png")
const TIP=preload("res://camp/sockets.gd").MUZZLES
const SIZE=3.15
const ORIGIN=Vector2(SIZE*.5,SIZE*.5+.68*.8660254)

static func pose(v,p:Vector2,e:Dictionary,id:int,state:int,h:float,ray:Vector2,age:float,armed:bool,flinch:float)->Vector2:
	var yaw:=posmod(roundi(atan2(ray.x,ray.y*2.)*4./PI),8)
	var index:=0
	if state==5:
		index=9 if age<-.041 or age>.355 else (11 if age>=0. and age<.094 else 10)
	elif state>0: index=11+state
	elif e.get("moving",false): index=1+posmod(roundi(e.get("walk",0.)*8./62.),8)
	elif armed:index=9
	var tint:=Color(.74,.78,.81) if state==4 else Color.WHITE.lerp(Color(1.45,.54,.55),flinch)
	var scale:=h/1.675
	var cell=Vector2(yaw*4+index%4,id*4+index/4)
	v.draw_texture_rect_region(TEX,Rect2(p-ORIGIN*scale,Vector2.ONE*SIZE*scale),Rect2(cell*96.,Vector2.ONE*96.),tint)
	return p+TIP[(id*8+yaw)*2+int(index==11)]*scale

