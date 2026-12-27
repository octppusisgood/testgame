extends RefCounted
## Inked cutouts with the anchor always registered to a real ground point.
const L=preload("res://city/layout.gd")
const Damage=preload("res://city/damage.gd")
const BLOCKS=[preload("res://sprites/city/civic.png"),preload("res://sprites/city/services.png"),preload("res://sprites/city/homes.png"),preload("res://sprites/city/cultural.png"),preload("res://sprites/city/special.png"),preload("res://sprites/city/shore.png")]
const MOUNTAINS=preload("res://sprites/city/mountains.png")
const BEACH=preload("res://sprites/city/shore_props.png")
const WILD=[Rect2(10,63,598,531),Rect2(631,113,612,445),Rect2(21,699,572,483),Rect2(646,655,594,559),Rect2(97,7,453,609),Rect2(655,32,539,577),Rect2(13,702,591,493),Rect2(636,637,600,589)]
const PROPS=preload("res://sprites/city/street.png")
const TOWERS=preload("res://sprites/city/towers.png")
const SITE=Rect2(155,7,417,1246)
const REPEATER=Rect2(731,394,363,852)
const SOURCES=[
	[0,Rect2(637,653,593,597)], [1,Rect2(33,33,581,582)],
	[0,Rect2(15,53,595,579)], [0,Rect2(27,639,594,612)],
	[1,Rect2(620,75,612,559)], [0,Rect2(640,0,591,635)],
	[1,Rect2(15,643,601,561)], [1,Rect2(619,642,630,587)],
	[2,Rect2(47,7,544,622)], [2,Rect2(642,38,588,588)],
	[2,Rect2(31,631,579,621)], [2,Rect2(619,642,616,610)],
	[3,Rect2(32,52,588,576)], [3,Rect2(646,17,566,631)],
	[3,Rect2(10,630,620,617)], [3,Rect2(631,671,611,564)],
	[4,Rect2(15,26,614,585)], [4,Rect2(634,9,610,599)],
	[4,Rect2(28,611,596,636)], [4,Rect2(661,608,529,638)],
	[5,Rect2(88,1,468,624)],[5,Rect2(663,11,526,613)],[5,Rect2(4,685,612,552)],[5,Rect2(627,681,626,558)]]
const ITEMS=[
	Rect2(142,9,244,407),Rect2(502,32,250,382),Rect2(915,26,256,388),
	Rect2(6,416,405,412),Rect2(425,438,409,385),Rect2(921,417,252,403),
	Rect2(6,828,421,426),Rect2(440,842,373,401),Rect2(822,814,423,434)]
const SILL=[.25,.23,.22,.23,.23,.235,.233,.243,.22,.228,.207,.229,.228,.22,.221,.23,.23,.229,.218,.19,.158,.174,.18,.205]
const COOL=Color("c1fff6")
var v
var g
var props=[]
var bridges=[]
var lamps=[]
var clock=0.

func visible(p:Vector2,r=140.)->bool:
	return p.x>=-r and p.y>=-100 and p.x<1280+r and p.y<720+2.2*r

func init_for_frame(view):
	v=view
	g=view.game
	clock=g.s.time
	lamps.clear()
	props=g.city.visible_props(g.s.player+g.ground(g.look))
	bridges.clear()
	for i in L.BRIDGES.size():
		var data=L.BRIDGES[i]
		var center=g.screen(Vector2(L.MID,data[0]))
		if not visible(center,500): continue
		for n in [-1,1]:
			bridges.append({"p":Vector2(L.MID,data[0]+n*(data[1]-3)),"rail":i,"bank":n})

const Breakage=preload("res://city/breakage56.gd")
const Facade=preload("res://city/facade55.gd")
func building(e,p:Vector2):
	var h=e.house
	var w:float=e.width
	if p.x< -w*.75 or p.x>1280+w*.5 or p.y< -w*.26 or p.y>720+w*1.22: return
	var data=SOURCES[e.art]
	var stage=Damage.state(h)
	if stage==4:
		Damage.ruins(v,e,p,data[0])
		return
	var src:Rect2=Damage.FACE[data[0]][Damage.CELLS[e.art]] if stage==3 else data[1]
	var ht=w/src.size.aspect()
	var foot=p+Vector2(0,w*SILL[e.art]+3.)
	var fade=obscures(foot,w,ht) and g.s.field.inside!=h.id
	var tint=Color(1,1,1,.25) if fade else Color.WHITE
	if h.id in [20,21,22,23,24,25,26]:
		tint*= [Color(.94,1.,1.),Color(1.,.92,.9),Color(.88,.95,1.08),Color(1.,.94,.82),Color(1.,.96,.82),Color(.88,.95,1.),Color(.98,.93,1.1)][h.id-20]
	var r=e.bounds.size.x*.5
	var west=g.iso(Vector2(-r,r))
	var south=g.iso(Vector2(r,r))
	var sun:float=g.senses.lights.sun
	var d=Vector2(w*(.11+.115*absf(sun*2.-1.)),w*(.025+.068*sun))
	v.draw_colored_polygon(PackedVector2Array([p+west,p-south,p-west,p-west+d,p+south+d,p+south]),Color(.06,.10,.18,.28*tint.a))
	v.tile(p+Vector2(4,4),e.bounds.size*.51,Color(.08,.1,.14,.56*tint.a))
	Facade.draw(v,Damage.SHEETS[data[0]] if stage==3 else BLOCKS[data[0]],src,foot,w,ht,e.flip,tint,e.art,stage,fade)
	if stage in [1,2]: Breakage.show(v,e,p,stage,tint,clock)
	elif stage==3: Damage.embers(v,e.art,foot,w,ht,e.flip,tint.a)
	if e.art==20 and g.night() and stage<3:
		var lens=foot-Vector2(.139*w,.805*ht)
		v.ink.glow(v,lens,65.,Color(1.,.87,.43,tint.a))
	if h.claimed:
		Damage.claim(v,p,w,e.flip,tint.a)
		v.tag(p-Vector2(0,192),"据点  "+h.title+g.field.Resonance.tag(g.core())+(" · "+Damage.LABELS[stage] if stage else "")+"  %d / %d"%[ceili(h.hp),h.get("max",1000.)],v.MINT,h.hp/h.get("max",1000.))
	elif e.p.distance_to(g.s.player)<309 or clock-h.hit<=10:
		v.tag(p-Vector2(0,105),h.title+(" · "+Damage.LABELS[stage] if stage else "")+"   "+v.interact_key,Damage.COLORS[stage] if stage else v.GOLD,h.hp/h.get("max",1000.) if stage else -1.)
	elif v.field_page=="map" and not v.compact_hud:
		v.tag(p-Vector2(0,56),h.title,COOL)

func obscures(foot:Vector2,w:float,h:float)->bool:
	var player=g.screen(g.s.player)-Vector2(0,g.s.height*g.art_scale)
	var dx=absf(foot.x-player.x)
	if g.s.field.riding>=0:
		# Keep both ends of the player's vehicle visible behind tall props.
		var car=g.s.field.cars[g.s.field.riding]
		dx=maxf(0.,dx-g.Driving.size(car.model).x*.84)
		player.y-=104. if car.fly else 29.
	if dx>w*.46+19.: return false
	var dy=foot.y-player.y
	return dy>dx*.39-12 and dy<h-4-dx*.32

func terrain_prop(e,p:Vector2):
	var id:int=e.nature
	var w:float=e.width
	var src:Rect2=WILD[id]
	var ht=w/src.size.aspect()
	var boat=id>=6
	var base=p+Vector2(.126*w*(1 if not e.flip else -1) if id==4 else 0.,w*[.235,.24,.205,.081,.015,.114,.192,.241][id])
	if base.x< -w*.51 or base.x>1280+w*.51 or base.y<0 or base.y>720+ht: return
	var alpha=.31 if not boat and obscures(base,w,ht) else 1.
	if boat:
		base.y+=sin(clock*1.72+e.p.y*.03)*3.
		var ang=(.38 if e.flip else -.38)*(1 if id==6 else -1)
		v.draw_set_transform(p+v.kick,ang,Vector2(1.,.29))
		for i in 3:
			var u=fposmod(clock*.39+i*.333,1.)
			v.draw_arc(Vector2.ZERO,w*(.408+.147*u),-.05+i*2.,1.85+i*2.,28,Color(.72,1.,1.,(1.-u)*.65),3.6,true)
		v.draw_set_transform(v.kick)
		v.ellipse(p,w*.384,w*.101,Color("1232534c"))
	else: v.ellipse(p+Vector2(w*.087,3),w*.433,w*.149,Color(.045,.119,.136,.21*alpha))
	v.sprite(MOUNTAINS if id<4 else BEACH,src,base,ht,e.flip,Color(1.,1.,1.,alpha))

func street_prop(e,p:Vector2):
	var id:int=e.prop_id
	var src:Rect2=ITEMS[id]
	var w:float=e.width
	var tall=w/src.size.aspect()
	if p.x< -w*.9 or p.x>1280.+w*.9 or p.y< -w*.27 or p.y>726+tall: return
	var sign_f=-1 if e.flip else 1
	var origin=p+Vector2(w*.295*sign_f if id==L.LAMP else 0.,w*.14 if id in [L.STOP,L.SKIP,L.BENCH] else 2.)
	var fade=obscures(origin,w,tall) and not id in [L.BIN,L.HYDRANT,L.BENCH]
	var tint=Color(1.,1.,1.,.28) if fade else Color.WHITE
	if id in [L.LAMP,L.LIGHT] and g.s.field.riding>=0:
		# The slim pole is a solid obstacle. Keep its foot and silhouette
		# readable even when a vehicle passes immediately behind it.
		tint.a=.78 if fade else 1.
		v.ellipse(p,10.,5.,Color("192837ef"))
		v.ellipse(p-Vector2(0,2),8.,4.,Color("88939c"))
	var tree=id in [L.TREE,L.MAPLE]
	if tree:
		v.ellipse(p+Vector2(19,5),w*.43,w*.14,Color("1f37373c"))
	else:
		v.ellipse(p,w*(.22 if id in [L.LAMP,L.LIGHT] else .41),w*.11,Color("12142a60"))
	if id in [L.LAMP,L.LIGHT]:
		var tip=p+Vector2(tall*.55,tall*.148)
		v.draw_line(p,tip,Color("1d2a393b"),5.,true)
		v.draw_line(tip,tip+Vector2(27*sign_f,0),Color("1d2a3934"),8.,true)
	if id==L.LAMP:
		lamps.append([p,origin+Vector2(sign_f*w*.17,-tall*.901),tint.a])
	v.sprite(PROPS,src,origin,tall,e.flip,tint)
	if id==L.LIGHT and tint.a>.6:
		var stop=fposmod(clock,17.)<8.
		var inset=Vector2(-sign_f*w*.234,-tall)
		var pos=p+inset+Vector2(0,tall*.197)
		var other=p+Vector2(sign_f*w*.23,-tall*.609)
		v.draw_circle(pos,w*.076,Color("ed4143") if stop else Color("3e2937"),true,-1.,true)
		
		v.draw_circle(other,w*.071,Color("43e7a4") if stop else Color("2b3c46"),true,-1.,true)
		

func tower(e,p:Vector2,preview:=false,valid:=true):
	if not visible(p,165.): return
	if e.get("state",1)<0: return
	var fixed=e.has("station_id")
	var active=not preview and g.field.active_tower(e)
	var rect=SITE if fixed else REPEATER
	var width=116. if fixed else v.prop_width("tower")
	var height=width/rect.size.aspect() if fixed else 231.
	var base=p+Vector2(0,18)
	var fade=obscures(base,width,height)
	var col=(v.MINT if active else Color("f8ae58")) if not preview else (v.MINT if valid else v.RED)
	var tint=(Color.WHITE if active else Color(.61,.64,.69)) if not preview else Color(col,.69)
	if fade: tint.a*=.29
	var beacon=base+Vector2(width*.02,-height*.897 if fixed else -height*.865)
	if not fixed:
		var model=preload("res://camp/render.gd")
		beacon=p+model.iso(0,0,3.43)*model.PPM*model.Size.UNITS[4]
		model.draw(v,4,p,width,tint,{} if preview else e,active or preview)
	else:
		v.tile(p,Vector2(49,49) if fixed else Vector2(38,38),Color("374457bd"))
		v.tile(p-Vector2(0,3),Vector2(44,44) if fixed else Vector2(34,34),Color("adb6be"))
		v.ellipse(p,width*.61,width*.25,Color(col,.28))
		v.sprite(TOWERS,rect,base,height,false,tint)
		var terminal:Vector2=base+Vector2(-width*.33,-width*.16)
		v.draw_rect(Rect2(terminal,Vector2(14,17)),Color(.09,.15,.2,tint.a))
		for j in 3:
			var linked:bool=active and j<=int(fposmod(clock*3.,4.))
			v.draw_rect(Rect2(terminal+Vector2(2,3+j*4),Vector2(10,2)),Color(col,tint.a*(1. if linked else .34)))
	if active:
		v.ink.glow(v,beacon,27.,Color(col,tint.a*(.62+.3*cos(clock*5.))))
	if not fixed and not preview: Damage.camp(v,e,p,width,tint.a)
	if active or preview:
		var cycle=fposmod(clock*.68,1.)
		for j in [-1,1]:
			for r in [12.,19.]:
				var start=PI if j<0 else 0.
				v.draw_arc(beacon,r+cycle*6.,start-.68,start+.68,13,Color(col,tint.a*(1.-cycle)*.82),2.2,true)
		v.draw_circle(beacon,5.,Color(col,tint.a),true,-1,true)
	elif not preview:
		v.draw_circle(beacon,4.,Color("ffae68"),true,-1,true)
	if preview: return
	if e.p.distance_to(g.s.player)<253. or v.field_page in ["map","city","pad"] or (v.field_page=="build" and v.placing==4):
		var text=e.name if fixed else "自建信号塔"+g.field.Resonance.tag(e)
		text+="   %d%%"%roundi(e.factor*100.) if active else ("   %.0f 秒"%ceil(e.repair) if fixed and e.repair>0 else "   离线")
		if fixed and e.p.distance_to(g.s.player)<198.: text+="   F8"
		v.tag(p+Vector2(0,49),text,col,e.hp/e.max if not fixed else -1.)

func night_lights():
	var q:float=g.senses.lights.night_mix
	for source in lamps:
		var lamp:Vector2=source[1]
		var a:float=source[2]*q
		v.ink.glow(v,lamp,39.,Color(1.,.71,.32,.55*a))
		v.ink.glow(v,lamp,17.,Color(1.,.84,.42,.82*a))
		v.draw_line(lamp-Vector2(10,-2),lamp+Vector2(10,-2),Color(1.,.96,.79,a),4.8,true)
		v.draw_line(lamp-Vector2(8,-1.6),lamp+Vector2(8,-1.6),Color(1.,1.,1.,a),2.,true)

const Bridge=preload("res://city/bridge_mesh.gd")
var rails:Dictionary={}

func rail(e,p:Vector2):
	if p.x< -162. or p.x>1442. or p.y< -86. or p.y>932.:return
	var i:int=e.rail
	var half:Vector2=g.iso(Vector2(194.,0.))
	var actor:Vector2=g.screen(g.s.player)-p
	var arch:=i in [0,3]
	var fade:bool=e.bank>0 and absf(actor.x)<half.x+33. and absf(actor.y-actor.x*.5+21.)<(117. if arch else 24.)
	if not rails.has(i):rails[i]=Bridge.new().bake(i,half)
	var alpha:=.37 if fade else 1.
	v.draw_mesh(rails[i],null,Transform2D(0.,p),Color(1.,1.,1.,alpha))
	var lit:float=g.senses.lights.night_mix
	if lit>.01:
		for end:Vector2 in [p-half,p+half]:
			var head:=end-Vector2(0,107. if arch else 70.)
			v.draw_circle(head,16.,Color(1.,.83,.45,.21*alpha*lit),true,-1.,true)

func riverbank():
	# QuayRails caches the fixed rails. The fountain jets still move with the clock.
	for p in L.PARKS:
		var o=g.screen(p)
		if not visible(o): continue
		v.ellipse(o,16,8,Color("f9ebce"))
		for i in 9:
			var t=TAU*i/9.
			var ends=g.iso(Vector2.from_angle(t)*30)
			var arc=PackedVector2Array()
			for j in 7:
				var f=j/6.
				arc.append(o+ends*f-Vector2(0,8*(1.-f)+sin(f*PI)*(27.+sin(clock*4.+i*.4)*4.)))
			v.draw_polyline(arc,Color("c4fcffce"),1.7,true)
			v.ellipse(o+ends,3.9+sin(clock*4.+i),2.,Color("aff8ffde"))

func coverage():
	for z in g.field.grid:
		if not g.field.active_tower(z): continue
		var on_map=v.field_page in ["map","city","pad"] or not g.s.pad.is_empty()
		var planning=v.field_page=="build" and v.placing==4
		var p:Vector2=g.screen(z.p)
		if absf(p.x-640)>z.r+700 or absf(p.y-360)>z.r*.5+425: continue
		if z.p.x-z.r< -L.TOWN and (on_map or planning or not v.compact_hud):
			var pts=PackedVector2Array()
			for j in range(97): pts.append(g.screen(z.p+Vector2.from_angle(j*TAU/96.)*z.r))
			v.draw_polyline(pts,Color("71f6e6ad"),2.6,true)
		elif on_map or planning:
			v.ring(p,z.r,Color("66f3da99"))
		elif v.field_page in ["","play"] and not v.compact_hud:
			v.draw_set_transform(p+v.kick,0,Vector2(1,.5))
			v.draw_arc(Vector2.ZERO,z.r,0,TAU,100,Color("71f6e680"),2.7,true)
			v.draw_set_transform(v.kick)
