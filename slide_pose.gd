extends RefCounted
## Push off, slide and recover. The hand and ground contacts are in atlas pixels.
const Art=preload("res://armament.gd")
const SHEET=preload("res://sprites/slide.png")
const CELLS=[
	[[44,0,229,316,160,308,207,159],[306,12,350,309,469,311,512,194],[710,3,308,318,856,309,941,162]],
	[[24,324,250,311,142,621,218,461],[297,340,395,295,457,619,521,496],[705,333,309,299,843,616,931,480]],
	[[24,638,252,292,136,925,200,770],[287,678,402,252,445,918,501,814],[696,636,320,296,852,926,921,796]],
	[[22,940,254,303,143,1227,213,1080],[282,960,403,287,450,1216,495,1118],[704,942,317,300,854,1225,927,1110]],
	[[26,1246,252,290,136,1521,207,1373],[289,1264,395,272,451,1514,506,1417],[695,1241,307,295,851,1514,926,1384]]]
const PIXEL=.303
static func draw(v,feet:Vector2,tint:Color):
	var w=v.game
	var d=w.s.field
	var t=1.-d.dash/w.field.DASH_TIME
	var dir=w.iso(d.dash_dir).normalized()
	var k=v.sector(dir.angle())
	var row=v.ROWS[k]
	var side=-1. if k in [3,4,5] else 1.
	var step=0 if t<.19 else (1 if t<.77 else 2)
	var cell=CELLS[row][step]
	var source=Rect2(cell[0],cell[1],cell[2],cell[3])
	var pivot=Vector2(cell[4],cell[5])
	var mat=Transform2D(Vector2(side,0),Vector2.DOWN,feet+v.kick).scaled_local(Vector2.ONE*PIXEL)
	var i=w.field.model(d.weapon)
	var grip=mat*(Vector2(cell[6],cell[7])-pivot)
	var axis=dir.rotated((-.32 if step==1 else -.08)*side)
	var depth=1.-.55*absf(dir.y)
	if i==6:
		axis=Vector2(side,0)
		depth=1.
	var gun=Transform2D(axis*depth,Vector2(-axis.y,axis.x)*side,grip).scaled_local(Vector2.ONE*Art.held_scale(i)).translated_local(-Art.GRIP[i])
	var opacity=sin(t*PI)
	for j in (6 if v.motion_streaks else 0):
		var from=feet-dir*(9.+(j*11)%24)-Vector2(0,5+j*9)
		v.draw_line(from,from-dir*(12.+(j*41)%44)*opacity,Color("cffbff",opacity*(.27+j*.06)),1.6,true)
	for j in (9 if v.motion_streaks else 0):
		var grain=feet-dir*(16.+fposmod(j*21.+t*92.,74.))+Vector2((j%3-1)*12,-sin(t*PI)*((j*19)%26))
		v.draw_circle(grain,2.5+(j%4)*1.6,Color("dfceb1",.39*opacity),true,-1,true)
	if step==2 or row>2: Art.draw(v,i,v.figure_xform*gun,9.,0.,w.s.ammo>0,tint,w.field.skin(d.weapon))
	v.draw_set_transform_matrix(v.figure_xform*mat)
	v.draw_texture_rect_region(SHEET,Rect2(source.position-pivot,source.size),source,tint)
	if step!=2 and row<3:
		Art.draw(v,i,v.figure_xform*gun,9.,0.,w.s.ammo>0,tint,w.field.skin(d.weapon))
		preload("res://held_item.gd").glove(v,grip+Vector2(0,3),-.2*side,side)
	v.barrel=v.figure_xform*gun*Art.NOSE[i]-v.kick
	v.eject=v.figure_xform*grip-v.kick
	v.gun_axis=axis
	v.draw_set_transform(v.kick)
	if d.inv>.02: v.ellipse(feet,32*w.art_scale,11*w.art_scale,Color(.4,1.,.96,.10))
