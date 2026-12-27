extends RefCounted
## Per-cutout facade survey. Column 0 is the nearest vertical corner, then
## front eave Y, left/right pitches at eave and at curb, curb Y in source UV.
const LANDMARKS:=[
	[.555,.33,.22,.33,.245,.40,.965],
	[.556,.325,.23,.32,.25,.40,.978],
	[.64,.38,.26,.43,.268,.59,.976],
	[.599,.465,.20,.41,.27,.48,.99],
	[.602,.386,.214,.283,.21,.335,.955],
	[.56,.49,.24,.40,.29,.47,.98],
	[.665,.49,.24,.506,.26,.518,.945],
	[.547,.49,.29,.45,.42,.59,.976],
	[.566,.277,.265,.31,.274,.412,.965],
	[.5,.408,.39,.41,.39,.46,.97],
	[.379,.503,.24,.30,.32,.33,.978],
	[.508,.55,.227,.34,.26,.366,.97],
	[.599,.34,.36,.41,.336,.432,.975],
	[.59,.366,.23,.31,.29,.399,.97],
	[.49,.516,.25,.41,.28,.46,.98],
	[.582,.525,.23,.56,.27,.57,.974],
	[.599,.63,.293,.65,.33,.65,.977],
	[.55,.648,.42,.49,.41,.56,.98],
	[.589,.588,.27,.49,.29,.49,.97],
	[.5,.259,0.,0.,0.,0.,.97],
	[.413,.298,0.,0.,0.,0.,.96],
	[.59,.292,.026,.03,.02,.07,.946],
	[.43,.548,.04,.07,.07,.07,.96],
	[.85,.682,.01,.25,.025,.25,.958]]
const SILL:=[.25,.23,.22,.23,.23,.235,.233,.243,.22,.228,.207,.229,.228,.22,.221,.23,.23,.229,.218,.19,.158,.174,.18,.205]
const HALF:=.70710678/1.465

## Demolished variants have their own camera/crop, not simply a change of color.
const DAMAGED:=[
	[.538,.332,.24,.31,.258,.40,.963],
	[.556,.331,.27,.33,.267,.42,.965],
	[.64,.38,.24,.42,.27,.54,.967],
	[.586,.467,.21,.38,.28,.42,.965],
	[.598,.40,.26,.39,.24,.39,.941],
	[.55,.485,.25,.39,.26,.43,.962],
	[.659,.49,.26,.57,.275,.59,.937],
	[.531,.49,.35,.47,.37,.60,.96],
	[.561,.277,.28,.34,.284,.38,.957],
	[.5,.414,.39,.41,.39,.46,.963],
	[.38,.51,.28,.34,.30,.34,.965],
	[.502,.54,.25,.32,.29,.40,.96],
	[.612,.354,.37,.46,.35,.52,.958],
	[.589,.36,.25,.35,.295,.43,.967],
	[.486,.514,.24,.4,.28,.43,.953],
	[.576,.52,.25,.53,.27,.59,.96],
	[.615,.631,.29,.68,.33,.74,.958],
	[.549,.64,.4,.48,.41,.56,.96],
	[.56,.585,.27,.52,.30,.54,.957],
	[.51,.262,0.,0.,0.,0.,.966],
	[.42,.298,0.,0.,0.,0.,.96],
	[.571,.31,.02,.034,.02,.08,.943],
	[.399,.548,.01,.07,.07,.05,.953],
	[.846,.68,.0,.25,.02,.25,.942]]
## Depth of the roof plane relative to the street. On towers, barrel vaults
## and domes keep the vertical ornamentation and the curved silhouette intact.
const DEPTH:=[1.76,1.69,1.33,1.22,1.93,1.23,1.25,1.21,1.62,1.1,1.28,1.33,1.3,1.49,1.09,1.12,1.1,1.04,1.04,1.,1.,1.92,1.15,1.05]

static func draw(v,tex:Texture2D,src:Rect2,foot:Vector2,w:float,ht:float,flip:bool,tint:Color,art:int,stage:int,fade:bool):
	var spec:Array=DAMAGED[art] if stage==3 else LANDMARKS[art]
	var center:=foot-Vector2(0,w*SILL[art]+3.)
	var side:=-1. if flip else 1.
	if art==4 and stage!=3:
		forecourt(v,tex,src,center,w,side,tint,fade)
		return
	var pivot:float=spec[0]
	var circular:=art in [19,20]
	var anchor:=center+Vector2.DOWN*HALF*w*.5
	var eave:float=spec[1]*ht
	var base:float=spec[6]*ht
	var height:=base-eave
	var depth:float=DEPTH[art]
	if stage==3: depth=minf(depth,.985/maxf(.40,spec[2]+spec[3]))
	if circular: anchor=foot-Vector2((.5-pivot)*w*side,ht-base)
	var roof:=tint
	if fade: roof.a*=.24
	var front:=anchor-Vector2(0,height)
	var top:=front-Vector2(0,eave*depth)
	var uv_scale:=src.size/tex.get_size()
	# The neighbouring damaged sprite leaves a detached vertical strip.
	if stage==3 and art in [6,10]: uv_scale.x=uv_scale.x*(.97 if art==6 else .986)
	var uv_origin:=src.position/tex.get_size()
	var ridge_uv:=uv_origin+Vector2(uv_scale.x*pivot,0)
	var front_uv:=ridge_uv+Vector2(0,uv_scale.y*spec[1])
	var base_uv:=ridge_uv+Vector2(0,uv_scale.y)
	for i in 2:
		var dx:=float(i)-pivot
		var dist:=absf(dx)*w
		var h:float=eave-spec[2+i]*dist
		var y:float=base-spec[4+i]*dist
		var offset:=dx*w if circular else signf(dx)*HALF*w
		if art==23 and i==1: offset=w*.266
		var vertical:=0. if circular else absf(offset)*.5
		var end:=front+Vector2(side*offset,-vertical)
		var rear:=end-Vector2(0,h*depth)
		if art in [23,11]:
			rear.y=top.y
		var edge_uv:=uv_origin+Vector2(float(i)*uv_scale.x,0)
		var end_uv:=edge_uv+Vector2(0,h/ht*uv_scale.y)
		var sill_uv:=edge_uv+Vector2(0,uv_scale.y)
		if art==21:
			# Separate the observation-post flag so the shallow canopy can
			# gain depth without doubling the height of the pole.
			var cut:=.176
			var peak:=front-Vector2(0,w*.323)
			var tip:=end-Vector2(0,w*.027)
			var dv:=Vector2(0,cut*uv_scale.y)
			v.draw_polygon(PackedVector2Array([peak,front,end,tip]),PackedColorArray([roof]),PackedVector2Array([ridge_uv+dv,front_uv,end_uv,edge_uv+dv]),tex)
			var pole:=Vector2(0,ht*cut)
			v.draw_polygon(PackedVector2Array([peak-pole,peak,tip,tip-pole]),PackedColorArray([roof]),PackedVector2Array([ridge_uv,ridge_uv+dv,edge_uv+dv,edge_uv]),tex)
		else:
			v.draw_polygon(PackedVector2Array([top,front,end,rear]),PackedColorArray([roof]),PackedVector2Array([ridge_uv,front_uv,end_uv,edge_uv]),tex)
		v.draw_polygon(PackedVector2Array([front,anchor+Vector2(0,ht-base),end+Vector2(0,height+ht-y),end]),PackedColorArray([tint]),PackedVector2Array([front_uv,base_uv,sill_uv,end_uv]),tex)

## The forecourt and service building overlap. A single roof transform would
## kink the rear parapet at the canopy seam, and stretch the air conditioner.
## Source pixel XY -> orthographic XY, in units of 1/612 of a lot, around
## its centre. Separate quads keep the canopy and cabinet edges straight.
const STATION:=[
	[0,132,-283,-315.5],[362,209,0,-174],[612,138,286,-317],
	[230,78,-52,-431],[451,124,121,-344.5],[591,87,262,-415],
	[321,52,23,-469],[321,0,23,-521],[413,0,115,-517],
	[413,42,115,-475],[321,74,23,-440],[386,89,80,-414],
	[413,72,115,-430],[0,0,-283,-545],[612,0,286,-534],
	[0,559,-283,79],[362,559,0,153],[612,559,286,100],
	[568,150.496,235.664,-291.832],[612,80,286,-430]]
const FACES:=[
	[0,1,4,3],[1,18,4],[3,4,11,10],[11,4,5,12],[5,9,12],
	[10,11,12,9],[6,10,9,8],[7,6,8],[3,10,6],[0,3,6,13],[13,6,7],
	[8,9,5,14],[14,5,19],[19,5,2],[2,5,18],[5,4,18],
	[0,15,16,1],[1,16,17,2]]
static func forecourt(v,tex:Texture2D,src:Rect2,center:Vector2,w:float,side:float,tint:Color,fade:bool):
	var coords:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for row in STATION:
		coords.append(center+Vector2(row[2]*side,row[3])*(w/612.))
		uv.append((src.position+Vector2(row[0],row[1]))/tex.get_size())
	for face in FACES:
		var pts:=PackedVector2Array()
		var values:=PackedVector2Array()
		for id in face:
			pts.append(coords[id])
			values.append(uv[id])
		var color:=tint
		if fade and face[1] not in [15,16]: color.a*=.24
		v.draw_polygon(pts,PackedColorArray([color]),values,tex)

