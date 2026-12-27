extends RefCounted
const HUES=[Color.WHITE,Color("b7ffe8"),Color("ffbe88")]
var sprites=[]
var regions=[]
var plates=[]
var player_point:=Vector2.ZERO
var player_world:=Vector2.ZERO
func label(v,u,i:int,t:int,pt:Vector2,h:float):
	var w=v.game
	var title="%d · %s"%[t+1,w.rift.book[i].name]
	if t>=2:
		if u.feeding>0: title+="  吞噬"
		elif u.cast>0: title+="  "+w.rift.book[i].skill
		elif t>=7 and u.open>0: title+="  破防 %ds"%ceili(u.open)
		elif t==8: title+="  "+("近身 O" if u.done==3 else "封印 %d/3"%u.done)
		elif t>=4 and u.growth>0: title+="  +%d"%u.growth
	v.tag(pt-Vector2(0,h+9),title,v.GOLD if t>=7 else v.RED,u.hp/u.max_hp)
func labels(v):
	# Keep the most useful nearby combat information readable while preserving
	# boss prompts. Draw it over the horde, never under an unrelated building.
	if plates.is_empty(): return
	plates.sort_custom(func(a,b):return a[0]<b[0])
	var shown=0
	for a in plates:
		var u=a[1]
		if shown>=4 and u.tier<7: break
		var n=v.field_labels.size()
		label(v,u,u.species,u.tier,a[2],a[3])
		if v.field_labels.size()>n or v.field_page=="": shown+=1
	plates.clear()

func prepare(w):
	for spec in w.rift.book:
		sprites.append(load("res://rift/art/"+spec.sheet+".png"))
		var frames=[]
		for a in spec.frames: frames.append(Rect2(a[0],a[1],a[2],a[3]))
		regions.append(frames)
const Cast=preload("res://rift/cast55.gd")
const Motion=preload("res://rift/kinetic55.gd")
const ATLAS=preload("res://rift/art/cast55.res")
func beast(v,u,pt:Vector2,dead:=false):
	var w=v.game
	var facing:Vector2=u.dir
	var projected:=Vector2((facing.x-facing.y)*.70710678,(facing.x+facing.y)*.35355339)
	var index:int=v.sector(projected.angle())
	var row:int=v.ROWS[index]
	var k:int=u.kind
	if u.get("burn",0)>0:
		for j in (2 if v.dense else 4):
			var dt=fposmod(j*.3+w.s.time*2.6,1.)
			var hot=pt+Vector2(sin(13.*j+w.s.time*6)*13.,-26.-dt*52)*w.art_scale
			v.draw_circle(hot,7.-dt*4.,Color("ff6615",.85-.76*dt))
			v.draw_circle(hot,3.,Color("fffca8",.85-.74*dt))
	var h:float=[274.,271.,250.,260.,309.][row]*v.BEAST_SCALE[k]*w.art_scale
	var tint:Color=v.BEAST_TINT[k]
	if u.get("tier",-1)>=0:
		h*=clampf(w.cfg.tiers[u.tier].scale*.85,.9,1.8)
		if u.tier>=6:tint=v.PINK
	draw_cast(v,u,pt,row+6,h,index<2 or index==7,dead,tint,projected)
	if dead:return
	if u.has("tier") and not v.dense and (u.flash>0 or w.s.field.freeze or u.tier>=6):
		v.tag(pt-Vector2(0,h+6),w.cfg.tiers[u.tier].name,v.RED,u.hp/w.cfg.tiers[u.tier].hp)
	if k==2:v.tag(pt-Vector2(0,h+12),"守门者  Lv.%d   %s"%[w.day(),u.mode],v.PINK,u.hp/u.max)

func draw_cast(v,u,pt:Vector2,row:int,h:float,flip:bool,dead:bool,tint:Color,dir:Vector2):
	var tick:float=v.game.crowd.pose_age(u)
	var frame:=Cast.frame(u,dead,tick)
	var trim:=Vector2(14,12) if row<6 else Vector2(28,24)
	var src:=Cast.cell(row,frame).grow_individual(-trim.x,-trim.y,-trim.x,-trim.y)
	var anchor:=pt+Vector2.DOWN*2.
	if dead:
		tint.a=minf(1.,u.left*3.)
		anchor.y+=h*[0.,.04,.14,.18][frame-12]
	else:
		if not v.dense:v.ellipse(pt,h*.39,h*.092,Color(.025,.02,.06,.52))
		if frame>=10:
			tint=Color(2.25,1.37,1.21) if frame==10 else Color(1.65,1.09,1.04)
			anchor-=dir*h*.1
		elif frame>=6:anchor+=dir*h*Cast.LUNGE[frame-6]
	var scale:float=h/Cast.BASE[row]
	var dst:=Rect2(anchor-(Cast.ORIGIN-trim)*scale,Vector2(-src.size.x if flip else src.size.x,src.size.y)*scale)
	v.draw_texture_rect_region(ATLAS,dst,src,tint)
	if not dead and v.reticle:v.reticle.remember(u,pt,ATLAS,dst,src)

func body(v,u,pt:Vector2,dead:=false):
	var w=v.game
	var i:int=u.species
	if i<0:
		beast(v,u,pt,dead)
		return
	if sprites.is_empty():prepare(w)
	var t=int(i/3)
	if i<6:
		var ref:Rect2=regions[i][0]
		var base:float=w.rift.HEIGHT[t]*minf(1.,ref.size.y/(ref.size.x*.59))
		draw_cast(v,u,pt,i,base,u.dir.x<u.dir.y,dead,Color.WHITE,w.iso(u.dir))
		if not dead and not v.dense and (u.flash>0 or w.s.field.freeze or w.s.field.get("rift_lab",false)):
			label(v,u,i,t,pt,base)
		return
	var pose=0
	var col=Color.WHITE
	var offset=Vector2.ZERO
	var h=w.rift.HEIGHT[t]
	var reflect=u.dir.x<u.dir.y
	if t in [4,5]: h*=1.+u.get("growth",0)*.055
	if i==20:col*=HUES[u.skin]
	if dead:
		var fall:=clampf((.78-u.left)*3.7,0.,1.)
		pose=4 if fall<.32 else 5
		col.a=minf(1.,u.left*3)
		offset=-w.iso(u.dir)*h*.09*fall+Vector2.UP*h*.07*sin(fall*PI)
	else:
		offset=Motion.move(u,w.iso(u.dir),h,w.crowd.pose_age(u))
		if u.attack>0:pose=3
		elif u.flash>0:pose=4
		elif u.cast>0 or u.feeding>0:pose=2
		else:pose=int(u.step)%2
		if t==8 and u.open<=0: col=Color(.82,.88,1.22)
		if u.flash>0: col=Color(2.15,1.35,1.1)
		if not v.dense: v.ellipse(pt,h*.42,h*.083,Color("0c122380"))

	var frames=regions[i]
	var ref:Rect2=frames[0]
	var src:Rect2=frames[pose if frames.size()>1 else 0]
	var scale=h/maxf(ref.size.y,ref.size.x*.59)
	var size=src.size*scale
	var at=pt+offset-Vector2(size.x*.5,size.y-2.)
	var dst:=Rect2(at,Vector2(-size.x if reflect else size.x,size.y))
	v.draw_texture_rect_region(sprites[i],dst,src,col)
	if dead: return
	if v.reticle:v.reticle.remember(u,pt,sprites[i],dst,src)
	if t>=2 and (u.cast>0 or u.feeding>0): v.invader_fx.charge(v,u,pt+offset,h)
	if not v.dense:
		if u.flash>0 or w.s.field.freeze or w.s.field.get("rift_lab",false) or t>=4:
			label(v,u,i,t,pt,h)
	elif t>=4:
		if u.hp<u.max_hp:
			var pos=pt-Vector2(15,h+5)
			v.draw_rect(Rect2(pos,Vector2(30,3)),v.INK)
			v.draw_rect(Rect2(pos,Vector2(30.*clampf(u.hp/u.max_hp,0.,1.),2)),v.GOLD if t>=7 else v.RED)
		var ds=pt.distance_squared_to(player_point)
		var priority=-4000000 if t>=7 else (-310000 if u.flash>0 else (-200000 if u.cast>0 else (-110000 if t>=6 else 0)))
		plates.append([priority+ds,u,pt,h])

func ground(v):
	var w=v.game
	player_world=w.s.player
	player_point=w.screen(player_world)
	plates.clear()
	var casting=0
	v.invader_fx.crowded=false
	for corpse in w.s.field.fallen: body(v,corpse,w.screen(corpse.p),true)
	for u in w.crowd.units:
		if u.get("tier",0)<2 or u.hp<=0: continue
		if v.dense and not u.zones.is_empty():
			casting+=u.zones.size()
			if casting>10: v.invader_fx.crowded=true
		if u.tier>=6:
			for j in u.marks.size():
				var loc=u.marks[j]
				if loc==null: continue
				var pt=w.screen(loc)
				if not Rect2(-45,-50,1370,855).has_point(pt): continue
				var active=u.tier==6 or j==w.rift.ORDER[u.species%3][u.done]
				var c=v.GOLD if active else Color("8bb6ca")
				v.ring(pt,35.,c)
				if v.dense and u.tier==6 and loc.distance_squared_to(player_world)>190.*190.:
					v.draw_rect(Rect2(pt-Vector2(3,8),Vector2(6,8)),c)
					continue
				v.draw_line(pt,pt-Vector2(0,27),c,2.)
				if active and u.tier==8:
					var label="校准" if u.done==0 else "%d 秒"%ceili(u.progress_clock)
					if u.species==25: label="等蓄力" if u.done==1 and u.cast<=0 else "定界"
					if u.species==26: label="移动" if u.done==1 else "静止"
					v.tag(pt-Vector2(0,55),label,c)
				v.draw_rect(Rect2(pt-Vector2(24,46),Vector2(48,22)),v.INK)
				v.txt(pt-Vector2(18,30),("%d  O"%(j+1)) if active else str(j+1),14,c)
		for z in u.zones:
			var a=w.screen(z.at)
			var b=a if z.at==z.end else w.screen(z.end)
			if not Rect2(-32,-32,1344,784).intersects(Rect2(a,b-a).abs().grow(z.r+1.)): continue
			var c=Color("ff6a46") if z.mode not in ["ice","echo","web"] else Color("79ceff")
			if z.mode=="fake": c=Color("baa9cbaa")
			var factor=1.-z.left/z.full
			c.a=.72
			v.invader_fx.approach(v,u,z,a,b)
			if a.distance_squared_to(b)<.01:
				v.ring(a,z.r,c)
				v.ring(a,z.r*factor,Color(c,.36))
				if z.mode=="rim": v.ring(a,z.r*.55,v.MINT)
				if z.mode=="wave": v.draw_line(a,a+w.iso(u.dir*z.r),v.MINT,4.)
				if z.mode in ["move","still"]: v.tag(a,"保持移动" if z.mode=="move" else "停止移动",v.GOLD)
			else:
				var side=w.iso(z.at.direction_to(z.end).orthogonal()*z.r)
				v.draw_colored_polygon(PackedVector2Array([a-side,b-side,b+side,a+side]),Color(c,.18))
				for signum in [-1,1]: v.draw_line(a+side*signum,b+side*signum,c,1.6)
				v.draw_line(a,a.lerp(b,factor),Color(c,.45),1.6)
				if z.mode=="fake": body(v,u,a)


