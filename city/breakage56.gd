extends RefCounted
const Parts=preload("res://city/facade_parts56.gd")
const Layout=preload("res://city/layout.gd")
static var cache:Dictionary={}
static func layer(id:int,level:int)->Texture2D:
	var key:=id*2+level-1
	if not cache.has(key):
		cache[key]=load("res://sprites/city/facades56/%02d_%d.png"%[id,level])
	return cache[key]
static func address(e)->int:
	var id:int=e.house.id
	if id>=0 and id<Layout.HOUSES.size() and Layout.HOUSES[id][0]==e.art:return id
	return e.art if e.art<20 else e.art+7
static func show(v,e,p:Vector2,level:int,tint:Color,clock:float):
	var id:=address(e)
	var row:Array=Parts.PARTS[id]
	var tex:=layer(id,level)
	var k:float=e.width/300.
	var mirror:=Vector2(-1.,1.) if e.flip else Vector2.ONE
	var size:=tex.get_size()
	var bottom:Vector2=p+(row[level-1]+size*Vector2(.25,.5))*k*mirror
	v.sprite(tex,Rect2(Vector2.ZERO,size),bottom,size.y*.5*k,e.flip,tint)
	if level==2 and tint.a>.49:
		blaze(v,p+row[2]*k*mirror,k*row[3],clock+id*.731)
static func blaze(v,at:Vector2,r:float,t:float):
	var flicker:=.88+.085*sin(t*12.)+.06*sin(t*19.7)
	var center:=at-Vector2(0,r*.35)
	# Soot stays above the ignition point. All particles derive from the
	# game clock so pausing, loading and repairing need no transient nodes.
	for j in 9:
		var age:=fposmod(t*.51+j*.111111,1.)
		var p:=center+Vector2(.24*sin(j*11.+t*1.2)*age+age*.35,-.31-age*2.05)*r
		var alpha:float=.47*sin(age*PI)
		v.ink.glow(v,p,r*(.52+age*.64),Color(.087,.076,.093,alpha))
	v.ink.glow(v,center,r*1.56,Color(1.,.23,.035,.7*flicker))
	for j in [-3,3,-2,2,-1,1,0]:
		var phase:=float(j)*3.36+t
		var base:=at+Vector2(j*.143,.06*sin(phase*2.6)-.09*absf(j)*cos(t*.5))*r
		var h:float=r*(1.22-absf(j)*.205)*(.86+.22*cos(phase*(7.8+j))+.124*sin(phase*13.))
		var side:float=r*(.153+.038*sin(t*9.+j*1.42))
		var bend:=sin(t*4.3+j*1.47)*.143*r
		for k in 3:
			var length:float=h*[1.,.79,.47][k]
			var width:float=side*[1.32,.96,.59][k]
			var col:Color=[Color("db3011ad"),Color("ff7510eb"),Color("fff3a6")][k]
			var shape:=PackedVector2Array()
			for n in range(-7,8):
				var u:=1.-absf(n)/7.
				var wave:float=(sin(phase*6.2-u*7.1)*.077*r+bend*u)*u
				var radius:=width*(1.-u)*(.34+1.05*sin(sqrt(u)*PI))
				shape.append(base+Vector2(wave+radius*signf(n),-u*length))
			v.draw_colored_polygon(shape,col)
	v.ink.glow(v,at,r*.63,Color(1.,.66,.14,.55))
	for j in 11:
		var u:=fposmod(t*.88+j*.314,1.)
		var p:=at+Vector2(sin(j*76.)*.38+u*.29+sin(j+5.*u)*.076,-.27-u*1.51)*r
		v.draw_line(p,p+Vector2(.014,-.06)*r,Color(1.,.79,.29,1.-u),maxf(.8,r*.032),true)
