extends RefCounted
const BASE=preload("res://sprites/city/supplies55.svg")
const ATLAS=preload("res://sprites/studio/icons.svg")
static func chip(v,spec,index:int,r:Rect2,worn:=false):
	var accent=Color("78ffcc") if worn else Color({"gear":"79bdff","heal":"ff8787","food":"90ed9d"}.get(spec.get("effect",""),"f8c175"))
	v.draw_rect(r,Color("101f31de"))
	v.draw_rect(Rect2(r.position+Vector2(2,r.size.y-3),Vector2(r.size.x-4,2)),accent)
	var dst=r.grow(-1.)
	var n=int(spec.get("sprite",-1))
	if spec.has("art_icon"):v.draw_texture_rect(spec.art_icon,dst,false)
	elif index<4 and n<0:v.draw_texture_rect_region(BASE,dst,Rect2(index*96,0,96,96))
	elif n>=0:
		var cols:=int(ATLAS.get_width()/96.)
		v.draw_texture_rect_region(ATLAS,dst,Rect2(96*(n%cols),96*int(n/cols),96,96))
	else:v.prop(6,r.get_center()+Vector2(0,r.size.y*.33),r.size.x*.85)
	if worn:v.draw_polyline(PackedVector2Array([r.end+Vector2(-15,-11),r.end+Vector2(-11,-6),r.end+Vector2(-2,-17)]),accent,3,true)

static func pile(v,e,p:Vector2):
	var goods=[]
	for i in mini(e.goods.size(),v.game.cfg.goods.size()):
		if e.goods[i]>0:
			goods.append(i)
			if goods.size()==3:break
	if goods.is_empty():
		v.prop(6,p,38)
		return
	v.ellipse(p,22.+goods.size()*4.,8.,Color("0615209b"))
	for j in range(goods.size()-1,-1,-1):
		var index:int=goods[j]
		chip(v,v.game.cfg.goods[index],index,Rect2(p+Vector2(-16+(j-(goods.size()-1)*.5)*19,-31-j*6),Vector2(32,32)))
