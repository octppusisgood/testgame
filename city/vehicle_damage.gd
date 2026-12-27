extends RefCounted
## Cropped eight-way renders from the original mesh, loaded only on demand.
const PATH="res://sprites/wear/%02d_%d.png"
const LABELS=["正常","轻度损坏","中度损坏","严重损坏","残骸"]
const Art=preload("res://armament.gd")
const Ink=preload("res://combat_ink.gd")
const ENGINE_HEIGHT=[1.1,1.,1.1,1.1,1.3,1.1,1.22,1.23,1.53,1.53,1.53,1.53,1.47,1.29,1.65,1.53,1.24,1.65,1.79,1.53,2.27,2.97]
var atlas={}
var cache={}
var touched={}
var sweep=0
func _init():
	atlas=JSON.parse_string(FileAccess.get_file_as_string("res://data/wear.json"))

static func level(ratio:float)->int:
	if ratio<=0.: return 4
	if ratio<=.30: return 3
	if ratio<=.65: return 2
	return 1 if ratio<1. else 0

func trim():
	var now=Engine.get_process_frames()
	if now<sweep: return
	sweep=now+120
	for key in touched.keys():
		if now-touched[key]>240:
			cache.erase(key)
			touched.erase(key)

func sprite(v,id:int,stage:int,frame:int,top:Vector2,scale:float,tint:Color):
	var path=PATH%[id,stage]
	if not cache.has(path): cache[path]=load(path)
	touched[path]=Engine.get_process_frames()
	var crop=atlas[path][frame]
	var size=Vector2(crop[3],crop[4])
	var dest=Rect2(top+Vector2(crop[1],crop[2])*scale,size*scale)
	v.draw_texture_rect_region(cache[path],dest,Rect2(Vector2(crop[0],0),size),tint)

static func fire(v,at:Vector2,size:float,t:float,fade:float,lean:float):
	Ink.glow(v,at-Vector2(0,size*.23),size*.96,Color(1.,.31,.028,fade*(.68+.13*sin(t*21.))))
	for j in [0,2,1]:
		var phase=t*12.+j*2.37
		var h=size*[.59,1.03,.74][j]*(.91+.14*sin(phase)+.067*cos(phase*2.46))
		var tip=at+Vector2((j-1)*size*.084,cos(phase)*2.)
		Art.burst(v,5,tip,-PI*.5+lean+(j-1)*.26+.162*sin(phase*.61),h,Color(1.,.91+.085*cos(phase),.77,fade),1.21)
	v.draw_set_transform(v.kick)
	Ink.glow(v,at-Vector2(0,size*.065),size*.24,Color(1.,.86,.23,fade*.91))
	for j in 6:
		var u=fposmod(t*1.24+j*.17,1.)
		var spark=at+Vector2(lean*u+sin(4.*u+j*3.)*.261,-u*1.34)*size
		v.draw_line(spark,spark+Vector2(1,-4),Color("ffbc34",fade*(1.-u)),1.9,true)

static func plume(v,origin:Vector2,size:float,t:float,alpha:float,lean:float):
	# Smoke rolls upward and darkens near the fire. It trails the car.
	for i in range(8,-1,-1):
		var u=fposmod(t*.67+i/9.,1.)
		var x=sin(t*3.-u*8.)*.082+u*(lean+.18)
		var p=origin+Vector2(x,-u*1.52-.21)*size
		var r=size*(.13+u*.21)
		var a=alpha*(1.-smoothstep(.46,1.,u))*.84
		var col=Color("252430").lerp(Color("65616a"),u)
		for j in 3:
			var center=p+Vector2.from_angle(j*2.094+t*1.81+u*2.)*r*.415
			v.draw_circle(center,r*.84,Color(col.darkened(.23),a),true,-1.,true)
		v.draw_circle(p-Vector2(r*.12,r*.17),r*.98,Color(col,a),true,-1.,true)
		v.draw_arc(p-Vector2(r*.12,r*.17),r*.84,3.5,4.96,10,Color("a59c97",a*.48),r*.116,true)

static func ground(v,p:Vector2,x:Vector2,y:Vector2,age:float):
	# The ground fragments are the final positions of the airborne chips.
	for i in 12:
		var a=Vector2.from_angle(i*2.4)
		var pos=p+(x*a.x+y*a.y)*(1.11+.22*sin(i*31.))
		v.draw_circle(pos,14.+8.*sin(i*13.),Color("211e2c36"),true,-1.,true)
		if age<.71+i*.028: continue
		var edge=Vector2.from_angle(i*1.794)*(.93+posmod(i,5)*.42)
		v.draw_line(pos-edge*2.,pos+edge*2.,Color("111725"),5.,true)
		v.draw_line(pos-edge*2.-Vector2.DOWN,pos+edge*.83-Vector2.DOWN,Color("657380"),1.45,true)

static func effects(v,e,stage:int,projected:Vector2,front:Vector2,side:Vector2,ppm:float,age:float,fade:float,velocity:Vector2):
	if stage<2 or (stage==4 and age>14.): return
	var id:int=e.model
	var t:float=v.game.s.time+id*.32+e.p.y*.0003
	var hot=stage>=3
	var wreck=stage==4
	var alpha=fade*(1.-smoothstep(8.,14.,age) if wreck else 1.)
	var lean=clampf(-velocity.x*.0013,-.52,.52)
	var size=clampf(ppm*2.02,64.,86.)
	var offset=.71
	if id in [12,13]: offset=-.73
	if id>=20: offset=.04
	var y:float=ENGINE_HEIGHT[id]*ppm*.866*(.5 if wreck else 1.)
	var at=projected+front*offset-Vector2(0,y)
	var burn=size*(.46 if not hot else 1.)
	if wreck: burn*=1.-.58*smoothstep(.7,6.,age)
	var flame=alpha*(1.-smoothstep(3.,7.,age) if wreck else 1.)
	plume(v,at,burn*1.09 if not wreck else size,t,alpha*(.79 if hot else .47),lean)
	if flame<.01: return
	fire(v,at,burn,t,flame,lean)
	if hot:
		var door=projected+side*(1. if side.y>0. else -1.)*.86+front*(-.3 if id in [6,8,9,10,11] else .11)-Vector2(0,y*.64)
		fire(v,door,burn*.69,t+2.3,flame,lean)

