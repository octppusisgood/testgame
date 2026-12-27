extends RefCounted
## Short, tapered strokes. No physics bodies or per-particle nodes.
static func streak(v,p:Vector2,q:Vector2,r:float,c:Color):
	if p.distance_squared_to(q)<.8: return
	var side=p.direction_to(q).orthogonal()*r
	var mid=p.lerp(q,.68)
	v.draw_colored_polygon(PackedVector2Array([p,mid+side,q,mid-side]),c)

static func cut(v,w,p:Vector2):
	var d=w.s.field
	var u=clampf(1.-d.melee/.22,0.,1.)
	var dir:Vector2=d.get("cut_dir",Vector2.from_angle(w.s.face))
	var axis:Vector2=w.iso(dir).normalized()
	var signum=1. if d.get("cut",0)==1 else -1.
	var stab=d.get("cut",0)==2 and not d.get("cut_full",false)
	var fade=1.-smoothstep(.5,1.,u)
	var tip:float=smoothstep(0.,.72,u)
	var c=Color("ffb333") if d.get("cut_full",false) else (Color("9beeff") if signum<0. else Color("ffe4a3"))
	if d.get("fired_phase",0)>0:c=preload("res://void_weapon.gd").TINT[d.fired_phase]
	var r=clampf(d.get("cut_range",122.)*.68,58.,147.)
	var hand=p+axis*31.
	if v.use_rig: hand=p+v.rig.knife_tip*v.rig.DISPLAY*w.art_scale
	p-=Vector2(0,56)*w.art_scale
	if stab:
		var end=p+w.iso(dir)*r*(.45+.69*tip)
		for side in [-1.,1.]:
			streak(v,hand+axis.orthogonal()*side*8.,end,4.*fade,Color(c,fade*.75))
		streak(v,hand,end+axis*6.,3.*fade,Color("fffee6",fade))
		return
	var span=TAU if d.get("cut_full",false) else 2.66
	var points=PackedVector2Array()
	var widths=PackedFloat32Array()
	var colors=PackedColorArray()
	for i in 25:
		var k=i/24.
		var fraction=lerpf(maxf(0.,u-.52)*1.4,.04+.96*tip,k)
		var vec=dir.rotated(signum*(fraction-.5)*span)
		var at=p+w.iso(vec)*r+Vector2(0,signum*(fraction-.5)*19.)
		points.append(at)
		widths.append(.6+sin(k*PI)*9.*fade)
		colors.append(Color(c,k*fade))
	for i in 24:
		var a=points[i]
		var b=points[i+1]
		v.draw_line(a,b,Color(c,colors[i].a*.29),widths[i]*1.9,true)
		v.draw_line(a,b,colors[i],widths[i]*.74,true)
	v.draw_polyline(points,Color("fffdf7",fade*.94),1.45,true)
	var end=points[-1]
	streak(v,hand,end,5.*fade,Color(c,fade*.68))
	streak(v,hand,end,1.85*fade,Color("fffdea",fade))
	streak(v,end-Vector2(0,10),end+Vector2(0,10),1.55,Color.WHITE*Color(1,1,1,fade))

static func muzzle(v,p:Vector2,axis:Vector2,i:int,age:float,hue:Color):
	var t=age/.134
	if t>=1. or axis.is_zero_approx(): return
	var alpha=(1.-t)*(1.-t)
	var side=axis.orthogonal()
	match i:
		0,1:
			for j in [-1.,1.]:
				var a=axis.rotated(j*(.45+t*.2))
				streak(v,p+a*(2.+t*19.),p+a*(13.+t*27.),1.45,Color(hue,alpha*.94))
		2:
			for j in range(-3,4):
				var a=axis.rotated(j*.163)
				streak(v,p+a*(6.+t*38.),p+a*(50.-abs(j)*7.+t*49.),2.95,Color(hue,alpha))
		3,5:
			for j in [-1.,1.]:
				streak(v,p+side*j*4.,p+(side*j+axis*.3)*(15.+t*15.),2.4,Color("ffda88",alpha))
		4:
			for j in 2:
				var center=p+axis*(11.+t*72.-j*14.)
				var hoop=PackedVector2Array()
				for k in 21:
					var angle=TAU*k/20.
					hoop.append(center+(axis*.26*cos(angle)+side*sin(angle))*(7.+16.*t-j*3.))
				v.draw_polyline(hoop,Color("d7faff",alpha*.9),1.7,true)
			streak(v,p,p+axis*(74.+80.*t),2.,Color("fffad8",alpha))

static func fracture(v,h,p:Vector2,t:float):
	var axis=Vector2.from_angle(h.a)
	var fade=1.-t
	if h.item==8:
		var edge=axis.rotated(.95)
		streak(v,p-edge*29.*fade,p+edge*32.,2.7*fade,Color("fffedd",fade))
		streak(v,p-edge.orthogonal()*14.,p+edge.orthogonal()*17.,1.7,Color("ffb347",fade))
	if h.kind=="rift" or h.get("finish",false):
		var c=Color("c57bff") if h.kind=="rift" else Color("ffae55")
		for i in 6:
			var ray=Vector2.from_angle(h.r+i*TAU/6.)
			var at=p+ray*(9.+(1.-fade*fade)*(22.+i%3*6.))
			streak(v,at-ray*16.*fade,at+ray*5.,2.3*fade,Color(c,fade))

