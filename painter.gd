extends Node2D
## Atlas coordinates per sprite; feet are always registered to ground position.
const Damage=preload("res://city/damage.gd")
const Kit55=preload("res://city/equipment55.gd")
const Loot55=preload("res://city/loot55.gd")
const Art=preload("res://armament.gd")
const Held=preload("res://held_item.gd")
const Reticle=preload("res://hero/reticle.gd")
var reticle:Reticle
const DutyInk=preload("res://hero/duty_ink.gd")
var invader_fx=preload("res://rift/attack_fx.gd").new()
var rift_ink=preload("res://rift/ink.gd").new()
const VehiclePose=preload("res://city/vehicle_pose.gd")
var driver_pose:VehiclePose
var fleet=preload("res://city/fleet.gd").new()
var district=preload("res://city/ink.gd").new()
var ground_layer
var lighting
var watch_ink
var figure_xform:=Transform2D.IDENTITY
func load_city(sim):
	sim.art_scale=sim.City.FIGURE
	if ground_layer!=null: return
	ground_layer=preload("res://city/ground.gd").new()
	ground_layer.setup(sim.city)
	add_child(ground_layer)
const PROPS=preload("res://sprites/props.png")
const ART=[Rect2(1,0,417,424),Rect2(423,0,400,433),Rect2(834,0,419,426),Rect2(4,474,408,293),Rect2(420,484,402,281),Rect2(851,430,354,381),Rect2(38,898,330,267),Rect2(415,825,393,400),Rect2(827,816,423,421)]
const PINK=Color("f7a3ff")
const RED=Color("ff8063")
const NAMES={"crate":"补给箱","rescue":"待救市民","cache":"物资","relay":"中继站","gun":"自动炮塔","core":"营地核心","wall":"围墙段","lab":"加工站"}
var sheets:Array=[]
var flat=preload("res://hero/flat_agent.gd").new()
var use_rig:=false
var rig
var dense:=false
var hero_front:=false
var circle_plates:Array[GradientTexture2D]=[]
func draw_plate(p:Vector2,r:float,col:Color):
	if r<=.4 or p.x+r< -14. or p.x-r>1294. or p.y+r*.5< -14. or p.y-r*.5>734.: return
	if circle_plates.is_empty():
		for edge in [.078,.037,.019]:
			var g:=GradientTexture2D.new()
			g.width=384
			g.height=192
			g.fill=GradientTexture2D.FILL_RADIAL
			g.fill_from=Vector2(.5,.5)
			g.fill_to=Vector2(1.,.5)
			g.gradient=Gradient.new()
			var inner:=Color(1.,1.,1.,.103)
			g.gradient.offsets=PackedFloat32Array([0.,1.-edge-.012,1.-edge,.989,1.])
			g.gradient.colors=PackedColorArray([inner,inner,Color.WHITE,Color.WHITE,Color(1.,1.,1.,0.)])
			circle_plates.append(g)
	var half:=Vector2(r,r*.5)
	draw_texture_rect(circle_plates[0 if r<55. else (1 if r<128. else 2)],Rect2(p-half,half*2.),false,col)
# Only enabled by the --field-perf profiling entry point.
var draw_stats:Dictionary={}
var profile_render:=false
var _marked:=0
func mark_draw(section:String):
	var t:=Time.get_ticks_usec()
	draw_stats[section]=t-_marked
	_marked=t
var motion_streaks:=true
var placing:=-1
var pointer_ui:=false
var field_page:=""
var interact_key:="I"
var compact_hud:=false
var field_labels:Array[Rect2]=[]
var tag_widths:Dictionary={}
var obscuring_camp:Dictionary={}
var placement_cursor:Variant=null
var placing_feedback:Dictionary={}
const BEAST=preload("res://sprites/beast.png")
# South, southeast, east, northeast, north. X reflection covers the west arc.
const ROWS=[2,1,0,1,2,3,4,3]
const Hero=preload("res://hero_frames.gd")
const BEAST_Y=[1,277,550,807,1069,1380]
const BEAST_X=[142,410,688,966]
const BEAST_BOTTOM=[800,794,804,795]
const BEAST_SCALE=[.285,.375,.64]
const BEAST_TINT=[Color.WHITE,Color(.65,1.03,1.55),Color(1.45,.74,1.8)]
var depth_keys:=PackedInt64Array()
var mob_points:=PackedVector2Array()
const INK = Color("0c171ce6")
const MINT = Color("6ef5dc")
const GOLD = Color("ffcb63")
var game
var ink=preload("res://combat_ink.gd").new()

var marks: Array=[]
var fragments: Array=[]
var rng=RandomNumberGenerator.new()
var recoil:=0.0
var font:=SystemFont.new()
var muted := false


var barrel:=Vector2.ZERO
var gun_axis:=Vector2.RIGHT
var eject:=Vector2.ZERO
var hit_timer:=0.0
var kick:=Vector2.ZERO

func _ready():
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","Arial"])
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

var allies=preload("res://coop/team_ink.gd").new()
func attach(sim):
	allies.reset()
	if game!=null and game.invader_strike.is_connected(invader_fx.emit):
		game.invader_strike.disconnect(invader_fx.emit)
	if game!=null and game.shell_burst.is_connected(on_shell_burst):
		game.shell_burst.disconnect(on_shell_burst)
	game=sim
	if DisplayServer.get_name()!="headless":
		if lighting==null:
			lighting=preload("res://senses/exposure.gd").new()
			lighting.setup(self)
			add_child(lighting)
			watch_ink=preload("res://senses/indicators.gd").new()
			watch_ink.view=self
			add_child(watch_ink)
		lighting.reset()
		watch_ink.tick=-1
	if not use_rig and not sim.s.is_empty():select_animation()
	if DisplayServer.get_name()!="headless":ink.Feedback.chip_texture(false)
	game.shell_burst.connect(on_shell_burst)
	if rig:rig.last_time=-1.
	if reticle:reticle.begin(transform)
	game.invader_strike.connect(invader_fx.emit)
	invader_fx.reset()
	game.fx.connect(on_fx)
	game.impact.connect(on_impact)
	ink.reset()
	marks.clear()
	fragments.clear()
	recoil=0.0
	hit_timer=0.0

func on_shell_burst(salvo:Dictionary):
	ink.explosion(game,salvo.p,salvo.r,-1,salvo)

func on_impact(p:Vector2,i:int,t:int,dir:Vector2):
	ink.hit(game,p,i,t,dir)

func on_fx(key: String,p: Vector2,d: Vector2):
	if key=="explosion":
		if d.y>=0.: ink.explosion(game,p,d.x,int(d.y)-1)
		return
	if game.party and game.active_player!=game.party.view_id and key in ["xp","shot","rocket","land","step","hurt","hit","kill"]:return
	if key=="xp": ink.pickup(game,p,int(d.x));return
	if key=="shot" or key=="rocket":
		ink.bang(game,key=="rocket")
		return
	if key=="defend":
		# The rotating top now owns the muzzle and tracer. Keep the core guards.
		for b in game.s.buildings:
			if b.p==p and b.kind in ["gun","hmg"]:return
		marks.append([game.screen(p)-Vector2(0,55),d,.09,MINT])
		return
	p=game.screen(p)
	if key=="slash":
		return
	elif key=="hurt":
		ink.wound(game)
	elif key in ["kill","hit"]:
		hit_timer=.095
	var count: int = {"land":15,"step":1}.get(key,0)
	for i in count:
		var dust:=key in ["land","step"]
		var col:Color=GOLD if key=="shot" else Color("ed5434")
		if dust: col=Color("d6dace91")
		var vel=Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(45,190)
		vel+=Vector2(0,-68) if dust else d.normalized()*70
		fragments.append([p,vel,rng.randf_range(.1,.38),col])

func prepare_vehicle():
	var field:Dictionary=game.s.field
	if field.riding<0: return
	if driver_pose==null:
		driver_pose=VehiclePose.new()
		add_child(driver_pose)
	var car:Dictionary=field.cars[field.riding]
	driver_pose.update_pose(car,fleet.Wear.level(car.hp/fleet.max_hp(car.model)),fleet.slope(car))

func animate(dt:float,redraw:=true):
	if game.s.field.riding>=0 and DisplayServer.get_name()!="headless": prepare_vehicle()
	if profile_render:game.SenseTiming.start("car_pose")
	if DisplayServer.get_name()!="headless": fleet.prepare_pilots(self,VehiclePose)
	if profile_render:
		game.SenseTiming.stop("car_pose")
		game.SenseTiming.start("hero_pose")
	update_rig()
	if profile_render:game.SenseTiming.stop("hero_pose")
	if game and game.party:allies.animate(self)
	if game!=null and game.s.has("field"):
		invader_fx.advance(dt,game.s.field.freeze,game.s.field.slow>0)
	recoil=maxf(0,recoil-dt*11)
	hit_timer=maxf(0,hit_timer-dt)
	kick=Vector2.ZERO
	for m in marks: m[2]-=dt
	for f in fragments:
		f[0]+=f[1]*dt
		f[1].y+=dt*390
		f[2]-=dt
	marks=marks.filter(func(m):return m[2]>0)
	fragments=fragments.filter(func(f):return f[2]>0)
	if redraw: queue_redraw()

# Reuse one antialiased radial quad for the many small projected shadows.
# In close-ups use the original vector ellipse for crisp large radii.
var spot_tex:GradientTexture2D
func ellipse(p:Vector2,w:float,h:float,col:Color):
	if dense and w<=80. and w>0 and h>0:
		if not spot_tex:
			spot_tex=GradientTexture2D.new()
			spot_tex.width=128
			spot_tex.height=128
			spot_tex.fill=GradientTexture2D.FILL_RADIAL
			spot_tex.fill_from=Vector2(.5,.5)
			spot_tex.fill_to=Vector2(1.,.5)
			spot_tex.gradient=Gradient.new()
			spot_tex.gradient.offsets=PackedFloat32Array([.95,1.])
			spot_tex.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
		var radii:=Vector2(w,h)*1.02
		draw_texture_rect(spot_tex,Rect2(p-radii,2.*radii),false,col)
		return
	draw_set_transform(p+kick,0,Vector2(1,h/w))
	draw_circle(Vector2.ZERO,w,col,true,-1,true)
	draw_set_transform(kick)

func sprite(tex:Texture2D,src:Rect2,p:Vector2,height:float,flip:bool=false,tint:Color=Color.WHITE,ground_y:float=-1.0):
	var w:=height*src.size.x/src.size.y
	if ground_y>0:
		var offset:=maxf(0,ground_y-p.y)
		var contact:=Vector2(p.x+offset*.72,ground_y+offset*.22)+kick
		var projection:=Transform2D(Vector2(-1 if flip else 1,0),Vector2(-.72,-.22),contact)
		draw_set_transform_matrix(projection)
		draw_texture_rect_region(tex,Rect2(-w*.5,-height,w,height),src,Color(.04,.05,.07,.39*tint.a))
		draw_set_transform(kick)
	draw_texture_rect_region(tex,Rect2(p.x-w*.5,p.y-height,-w if flip else w,height),src,tint)

func shadow(p:Vector2,size:float,alt:float=0.0):
	var a:=1.0-alt/155
	for j in 5:
		ellipse(p+Vector2(2+j*1.25,0.55*j),size*(.76+j*.09),size*(.19+j*.032),Color(.02,.022,.025,.17*a))


func update_rig():
	if not use_rig:
		select_animation()
		return
	if game==null or rig==null: return
	rig.update_character(game)

func mode(active:bool):
	use_rig=active
	if active and rig==null:
		rig=preload("res://hero/rig.gd").new()
		add_child(rig)
	if rig: rig.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED
	if active and game!=null and not game.s.is_empty(): update_rig()
	if active:
		if not flat.frames.is_empty():
			flat.release()
			sheets.clear()
	else:select_animation()

func select_animation():
	if flat.prepare(self):return
	if not flat.frames.is_empty():
		flat.release()
		sheets.clear()
	if sheets.is_empty():
		for key in Hero.NAMES:
			sheets.append(load("res://sprites/"+key+".png"))

func draw_hero(feet:=Vector2(640,390)):
	var seat:bool=use_rig and rig.actions.seat_visible
	var death:bool=use_rig and game.s.outcome=="dead"
	if (game.s.field.riding>=0 or game.s.field.inside>=0) and not seat and not death:return
	if seat:feet+=rig.actions.visit
	var k:float=game.art_scale
	figure_xform=Transform2D(Vector2.RIGHT*k,Vector2.DOWN*k,(feet+kick)*(1.-k))
	shadow(feet,31.*k,game.s.height*k)
	draw_set_transform_matrix(figure_xform*Transform2D(0.,kick))
	draw_figure(feet)
	draw_set_transform(kick)

func draw_figure(feet:Vector2):
	var s=game.s
	var item=game.field.model(s.field.weapon)
	recoil=Art.recoil(item,s.time-s.field.fired_at) if s.field.weapon==s.field.fired_id and not game.field.is_tool(s.field.weapon) else 0.
	var p:=feet-Vector2(0,s.height*(1.-rig.actions.collapse) if use_rig else s.height)
	var col:=Color(1.75,.55,.4) if s.hurt>.4 else Color.WHITE
	if not use_rig and not flat.frames.is_empty():
		flat.draw(self,p,col)
		return
	if s.field.dash>0 and not use_rig:
		preload("res://slide_pose.gd").draw(self,p,col)
		combat_overlay(p)
		return
	if use_rig:
		var scale_factor:float=rig.DISPLAY
		gun_axis=rig.bore
		eject=figure_xform*(p+rig.port*scale_factor+kick)-kick
		barrel=figure_xform*(p+rig.muzzle*scale_factor+kick)-kick
		if rig.actions.seat_visible:
			var fade:float=rig.actions.progress
			col.a=1.-smoothstep(.53,.96,fade) if rig.actions.entering else smoothstep(.03,.45,fade)
		draw_texture_rect(rig.get_texture(),Rect2(p-rig.foot*scale_factor,Vector2(rig.size)*scale_factor),false,col)
		draw_set_transform(kick)
		combat_overlay(p)
		return
	var i:=sector(game.iso(Vector2.from_angle(s.face)).angle())
	var row:int=ROWS[i]
	var flip:=i>=3 and i<=5
	var side:=-1.0 if flip else 1.0
	# Use the bent-knee cel as an intermediate between walking and stealth.
	if s.air+s.land>0 or (s.duck>=.25 and s.duck<.75):
		draw_jump(p,side,row,col)
		combat_overlay(p)
		return
	var pose:=Hero.pose(s,row,flip)
	var id:int=pose.motion
	var root:=Transform2D(Vector2(side,0),Vector2.DOWN,p)
	var hip:Vector2=pose.hip
	var legs:=root.translated_local(hip)
	legs.origin+=kick
	legs=legs.scaled_local(Vector2.ONE*pose.leg_scale)
	draw_set_transform_matrix(figure_xform*legs)
	var src:Rect2=pose.legs
	var xy:=Vector2(pose.x,src.position.y)
	# Remove the original lowered magazine beside the leading thigh.
	if id==Hero.WALK and row in [1,2,3]:
		var strip:=Rect2(src.position,Vector2(pose.x-src.position.x+[0,26,24,25][row],18))
		draw_texture_rect_region(sheets[id],Rect2(strip.position-xy,strip.size),strip,col)
		src.position.y+=18
		src.size.y-=18
	if id==Hero.SNEAK:
		var edge:=PackedVector2Array([Vector2(src.position.x-xy.x,32)])
		for knot in Hero.KNEES[row]:
			edge.append(Vector2(knot[0],knot[1]))
		edge.append(Vector2(src.end.x-xy.x,32))
		edge.append(src.end-xy)
		edge.append(Vector2(src.position.x-xy.x,src.size.y))
		paint_piece(sheets[id],edge,xy,col)
	else:
		draw_texture_rect_region(sheets[id],Rect2(src.position-xy,src.size),src,col)
	# Keep one torso size and pivot. Rotate it locally rather than changing its width.
	var lean:float=Hero.LEAN[id]+.012*sin(s.phase*2) if id!=Hero.STAND else 0.0
	if s.aiming: lean=lean*.4+clampf(s.pitch,-.12,.12)*.65
	lean+=-Art.KICK[item]*recoil*.46+.16*sin(s["reload"]*PI/game.field.reload_time())
	if row in [0,4]: lean=0
	var breath:float=.72*sin(s.time*3.6) if s.motion=="idle" else .6*cos(s.phase*2)
	var torso:=root.translated_local(hip+Vector2(-.35*Art.PULL[item]*recoil,breath-1.1*recoil+(.75 if row==2 and id!=Hero.STAND else .0)))
	torso=torso.rotated_local(lean).scaled_local(Vector2.ONE*Hero.SCALE)
	var pivot:=Vector2(Hero.BELT_X[row],Hero.BELT_Y[row])
	var upper:=Rect2(32,Hero.UPPER_TOP[row],258,Hero.BELT_Y[row]-Hero.UPPER_TOP[row]+7)
	var tip:Vector2=Hero.MUZZLE[row]
	var grip:Vector2=torso*(tip+Held.OFFSET[row]-pivot)
	if row>=3: Held.weapon(self,grip,p,side,row,col)
	torso.origin+=kick
	draw_set_transform_matrix(figure_xform*torso)
	Held.body(self,upper,pivot,tip,row,col,row==2 and id!=Hero.STAND)
	if row<3: Held.weapon(self,grip,p,side,row,col)
	if row in [1,2]: face_foreground(torso,upper,pivot,tip,row,col)
	draw_set_transform(kick)
	combat_overlay(p)

func face_foreground(xform:Transform2D,cell:Rect2,pivot:Vector2,tip:Vector2,row:int,col:Color):
	# Keep the cheek and fringe in front of the buttstock on a steep diagonal.
	var x=tip.x-(67. if row==1 else 72.)
	var cap=Rect2(x-35.,cell.position.y,62.,tip.y-cell.position.y-13.)
	draw_set_transform_matrix(figure_xform*xform)
	draw_texture_rect_region(sheets[Hero.STAND],Rect2(cap.position-pivot,cap.size),cap,col)

func paint_piece(sheet:Texture2D,points:PackedVector2Array,pivot:Vector2,col:Color):
	var uv:=PackedVector2Array()
	for pt in points: uv.append((pivot+pt)/sheet.get_size())
	draw_polygon(points,PackedColorArray([col]),uv,sheet)

func draw_jump(p:Vector2,side:float,row:int,col:Color):
	var s=game.s
	var pose:int=2 if s.land>0 else (1 if s.height>30 else 0)
	var top:int=Hero.AIR_TOP[pose][row]
	var h:int=Hero.AIR_BOTTOM[pose][row]-top
	var src:=Rect2(Hero.AIR_X[pose]-129,top,258,h)
	p+=Vector2(-side,-.5)*recoil
	var local:Vector2=Hero.AIR_TIP[pose][row]
	var pivot=Vector2(Hero.AIR_X[pose],top+h)
	var tip=Vector2(Hero.AIR_X[pose],top)+local
	var mat=Transform2D(Vector2(side,0),Vector2.DOWN,p).scaled_local(Vector2.ONE*Hero.SCALE)
	var grip:Vector2=mat*(tip+Held.OFFSET[row]-pivot)
	if row>=3: Held.weapon(self,grip,p,side,row,col)
	mat.origin+=kick
	draw_set_transform_matrix(figure_xform*mat)
	Held.body(self,src,pivot,tip,row,col)
	if row<3: Held.weapon(self,grip,p,side,row,col)
	if row in [1,2]: face_foreground(mat,src,pivot,tip,row,col)
	draw_set_transform(kick)

func draw_enemy(e,body:Vector2):
	if e.has("species"):
		rift_ink.body(self,e,body)
		return
	rift_ink.beast(self,e,body)

func tag(p:Vector2,msg:String,color:Color,ratio:float=-1,important:=false):
	var w:float=tag_widths.get(msg,0.)
	if w==0.:
		if tag_widths.size()>=512:tag_widths.clear()
		w=font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+16
		tag_widths[msg]=w
	var corner:=p-Vector2(w*.5,21)
	if field_page!="":
		if p.y<20. or (p.y<119 and corner.x<299.): return
		if field_page in ["build","camp"] and p.y>=539: return
		if p.x< -w*.5 or p.x>1280+w*.5 or p.y>748.: return
		var feet=game.screen(game.s.player)
		var hero=Rect2(feet-Vector2(55.,135.+game.s.height)*game.art_scale,Vector2(110.,145.+game.s.height)*game.art_scale)
		if dense: hero=hero.grow_individual(17.,26.,17.,13.)
		var badge=Rect2(corner,Vector2(w,28))
		if badge.intersects(hero):
			corner.x=hero.position.x-w-6 if p.x<feet.x else hero.end.x+6
			badge.position=corner
		if not important:
			if badge.position.y<57. and (game.note_time>0. or placing>=0) and badge.end.x>337 and badge.position.x<938: return
			for other in field_labels:
				if other.intersects(badge): return
			field_labels.append(badge.grow(2.))
	draw_rect(Rect2(corner,Vector2(w,24)),INK)
	txt(corner+Vector2(8,17),msg,14,color)
	if ratio>=0:
		draw_rect(Rect2(corner+Vector2(0,23),Vector2(w,4)),INK)
		draw_rect(Rect2(corner+Vector2(0,23),Vector2(w*clampf(ratio,0,1),4)),color)

func tile(p:Vector2,half:Vector2,col:Color):
	var a:Vector2=game.iso(Vector2(half.x,0))
	var b:Vector2=game.iso(Vector2(0,half.y))
	draw_colored_polygon(PackedVector2Array([p-a-b,p+a-b,p+a+b,p-a+b]),col)

func ring(p:Vector2,r:float,col:Color):
	# Use the exact same world radius and projection. The edge and translucent
	# fill share one reusable quad instead of two tessellated shapes per cast.
	if dense and r<=330.:
		draw_plate(p,r,col)
		return
	draw_set_transform(p+kick,0,Vector2(1,.5))
	draw_circle(Vector2.ZERO,r,Color(col,.09))
	draw_arc(Vector2.ZERO,r,0,TAU,72,col,2,true)
	draw_set_transform(kick)

func floor_art():
	if ground_layer!=null:
		ground_layer.position=game.screen(Vector2.ZERO)+kick
		ground_layer.water_material.set_shader_parameter("clock",game.s.time)
		ground_layer.surf.set_shader_parameter("clock",game.s.time)
	district.init_for_frame(self)
	district.riverbank()
	district.coverage()
	var s=game.s
	if not s.pad.is_empty(): ring(game.screen(s.pad.p),128,MINT)
	if s.boss.warn>0: ring(game.screen(s.boss.mark),137,RED)
	if profile_render: mark_draw("terrain")
	rift_ink.ground(self)
	if profile_render: mark_draw("skill_zones")
	ground_fx()
	if not game.core().is_empty() and field_page in ["","build","camp","garage"]: ring(game.screen(game.core().p),s.field.radius,Color("f4c97166"))

const ORB_TEX=preload("res://ui/void_energy.png")
const ORB_FRAME=Vector2(96,96)

func energy_pose(drop:Dictionary,at:Vector2,now:float,airborne:bool)->Vector4:
	var phase:int=drop.get("phase",drop.get("slot",0))
	var age:float=now-drop.get("born",-1.)
	var angle=phase*2.399963
	var pulse=sin(now*4.6+angle)
	var bloom=smoothstep(0.,.23,age)
	var spread=Vector2.from_angle(angle)*Vector2(1.,.58)*(6.+phase%17)*bloom
	var lift=10.+2.4*pulse+sin(PI*clampf(age/.32,0.,1.))*20.
	var size=(22.+minf(6.,drop.xp*.38)+pulse*1.1)*(.45+.55*bloom)
	var frame=(int(now*17.)+phase)%16
	if airborne:
		var t:float=now-drop.magnet
		var pull=smoothstep(0.,.32,t)
		var bend=sin(PI*pull)
		spread=spread.rotated(1.9*pull)*(1.-pull)
		spread.x+=bend*(16. if phase%2 else -16.)
		lift=lerpf(lift,(51.+game.s.height)*game.art_scale,pull)+bend*22.
		size*=1.+.16*bend-.45*pull
		frame=(frame+int(t*24.))%16
	var pos=at+spread-Vector2(0,lift)
	return Vector4(pos.x,pos.y,size,frame)

func draw_energy(drop:Dictionary,at:Vector2,now:float,airborne:bool):
	var pose:=energy_pose(drop,at,now,airborne)
	var pos:=Vector2(pose.x,pose.y)
	var size:=pose.z
	var frame:=int(pose.w)
	var source=Rect2(Vector2(frame%4,frame/4)*96.,ORB_FRAME)
	draw_texture_rect_region(ORB_TEX,Rect2(pos-Vector2.ONE*size*.5,Vector2.ONE*size),source)

# Draw behind buildings and actors. Follow the animated orb, including its spiral.
const MAX_WISPS:=preload("res://energy.gd").MAX_WISPS
const WISP_STEPS:=20
var wisp_points:=PackedVector2Array()
var wisp_colors:=PackedColorArray()
var wisp_mist:=PackedColorArray()
var wisp_count:=0

func draw_currents():
	wisp_count=0
	var s:Dictionary=game.s
	var left:int=game.energy.pull_left(s)
	var sense:int=game.energy.sense_left(s)
	if s.outcome!="" or (sense<=0 and (left<=0 or game.energy.flight.is_empty())): return
	var gain:=smoothstep(0.,7.,game.energy.PULL_TICKS-left)*smoothstep(0.,15.,left)
	if gain<=0. and sense<=0: return
	if wisp_points.is_empty():
		wisp_points.resize(WISP_STEPS+1)
		wisp_colors.resize(WISP_STEPS+1)
		wisp_mist.resize(WISP_STEPS+1)
	var now:float=s.time+game.presentation_time
	var hand:Vector2=game.screen(s.player)-Vector2(0,(51.+s.height)*game.art_scale)
	# A scan streams out from the player. Actual collection streams in.
	if sense>0:
		var age:float=game.energy.SENSE_TICKS-sense
		var fade:=smoothstep(0.,8.,age)*smoothstep(0.,18.,sense)
		var extent:=smoothstep(0.,19.,age)
		for drop in game.energy.sensed:
			if drop.has("magnet") or not drop.has("slot"): continue
			var end:Vector2=game.screen(drop.p)-Vector2(0,10)
			var ray:Vector2=end-hand
			if ray.length_squared()<32.*32.: continue
			var length:=minf(304.,ray.length())*extent
			if length<20.: continue
			draw_wisp(hand,ray.normalized()*length,now,drop.get("phase",drop.slot)*2.39996,fade*1.3,true)
	if left<=0 or gain<=0.: return
	var checked:=0
	for drop in game.energy.flight:
		if game.party and drop.get("owner",1)!=game.active_player:continue
		if wisp_count>=MAX_WISPS or checked>=16: break
		var pose:=energy_pose(drop,game.screen(drop.p),now,true)
		var start:=Vector2(pose.x,pose.y)
		var delta:=hand-start
		var length:=delta.length()
		if length<32.: continue
		checked+=1
		if game.energy.crosses_wall(game,drop.p,s.player): continue
		var phase:float=drop.get("phase",drop.slot)*2.39996
		var strength:=gain*smoothstep(32.,128.,length)*smoothstep(0.,.08,now-drop.magnet)
		draw_wisp(start,delta,now,phase,strength,false)

func draw_wisp(start:Vector2,delta:Vector2,now:float,phase:float,strength:float,outward:bool):
	var length:=delta.length()
	var normal:=delta.orthogonal()/length
	var scale:=minf(1.,length/210.)
	var wind:=phase-now*6.
	for j in WISP_STEPS+1:
		var u:=float(j)/WISP_STEPS
		var taper:=sin(PI*u)
		var wave:=sin(u*6.+wind)+.36*sin(u*12.+wind*1.32)
		var curl:=scale*taper*(sin(phase)*13.+wave*7.)
		wisp_points[j]=start+delta*u+normal*curl
		var pulse:=pow(.5+.5*cos(9.*u+phase-now*13.),4.)
		var opacity:=strength*taper*(.17+.16*pulse)
		var tint:=Color("b69bff").lerp(Color("85fff8"),.5+.5*sin(u*4.+wind*.5))
		wisp_colors[j]=Color(tint,opacity)
		wisp_mist[j]=Color(tint,opacity*.18)
	draw_polyline_colors(wisp_points,wisp_mist,4.,true)
	draw_polyline_colors(wisp_points,wisp_colors,1.15,true)
	if outward:
		var progress:=fposmod(now*1.75+phase,1.)
		var point:=progress*WISP_STEPS
		var head:=wisp_points[int(point)].lerp(wisp_points[int(point)+1],point-int(point))
		var alpha:=sin(PI*progress)*strength
		draw_circle(head,3.1,Color("70edff",alpha*.12),true,-1.,true)
		draw_circle(head,1.15,Color("c6fffa",alpha*.56),true,-1.,true)
	wisp_count+=1

# Sort only visible pickups by ground contact, independent of bobbing and flight height.
# Use the same building draw calls as actors so cutouts, damage and fading stay intact.
var pickup_keys:=PackedInt64Array()
var pickup_points:=PackedVector2Array()
var pickup_cursor:=0
var pickup_labels:=0
var pickup_labels_at:Array[Rect2]=[]
var pickup_body:=Vector2.ZERO

var pickup_origin:=Vector2.ZERO
var pickup_player:=Vector2.ZERO
var pickup_elevated:=false
func queue_pickup(drop:Dictionary):
	var ground:Vector2=drop.p
	var delta:=ground-pickup_player
	var foot:Vector2=game.screen(ground) if pickup_elevated or ground.x< -game.City.TOWN else pickup_origin+Vector2((delta.x-delta.y)*.70710678,(delta.x+delta.y)*.35355339)
	if foot.x< -62 or foot.x>1342 or foot.y< -40 or foot.y>815: return
	var slot:int=drop.slot
	pickup_points[slot]=foot
	pickup_keys.append((roundi(foot.y*16.)<<32)|slot)

func prepare_pickups():
	pickup_keys.clear()
	pickup_cursor=0
	var s=game.s
	if s.drops.is_empty(): return
	pickup_player=s.player
	pickup_origin=Vector2(640,390)-game.look
	pickup_elevated=pickup_player.x< -game.City.TOWN
	pickup_body=pickup_origin-Vector2(0,s.height*game.art_scale)
	if resting_offset.is_empty():prepare_orb_table()
	pickup_labels_at.clear()
	pickup_labels_at.append(Rect2(pickup_body-Vector2(94,142),Vector2(188,154)))
	pickup_labels=0
	var energy=game.energy
	energy.sync(s)
	if pickup_points.size()<s.drops.size(): pickup_points.resize(s.drops.size())
	for key in energy.cells:
		var center=game.screen((Vector2(key)+Vector2(.5,.5))*energy.CELL)
		if absf(center.x-640.)>960. or absf(center.y-390.)>670.: continue
		for drop in energy.cells[key]: queue_pickup(drop)
	for drop in energy.flight: queue_pickup(drop)
	pickup_keys.sort()

# All long-lived drops use the same 256 seeds. Cache their stable spread
# separately from the transient spawn, wall checks and airborne trajectory.
var resting_offset:=PackedVector2Array()
var resting_src:Array[Rect2]=[]
func prepare_orb_table():
	for i in 256: resting_offset.append(Vector2.from_angle(i*2.399963)*Vector2(1.,.58)*(6.+i%17))
	for i in 16: resting_src.append(Rect2(Vector2(i%4,i/4)*96.,ORB_FRAME))

func draw_pickups_to(y:float):
	var limit:=roundi(y*16.)
	var now:float=game.s.time+game.presentation_time
	var t:=now*4.6
	var offset:=int(now*17.)
	var drops:Array=game.s.drops
	while pickup_cursor<pickup_keys.size():
		var key:=pickup_keys[pickup_cursor]
		if (key>>32)>limit: break
		pickup_cursor+=1
		var slot:=key&0xffffffff
		var drop:Dictionary=drops[slot]
		var foot:=pickup_points[slot]
		var xp:int=drop.xp
		if xp>0:
			var flying:=drop.has("magnet")
			var phase:int=drop.get("phase",-1)
			if not flying and phase>=0 and phase<256 and drop.get("born",-1.)<=now-.32:
				var pulse:=sin(t+phase*2.399963)
				var side:=22.+minf(6.,xp*.38)+pulse*1.1
				var center:=foot+resting_offset[phase]-Vector2(0,10.+2.4*pulse)
				var width:=Vector2(side,side)
				draw_texture_rect_region(ORB_TEX,Rect2(center-width*.5,width),resting_src[(offset+phase)&15])
			else:draw_energy(drop,foot,now,flying)
			if not drop.has("gun") or flying: continue
		draw_equipment(drop,foot)

func draw_equipment(drop:Dictionary,floor_at:Vector2):
	var s=game.s
	var body=pickup_body
	var age:float=s.time-drop.get("born",-1.)
	var pulse=sin(age*4.8+drop.p.x*.009)
	var rise=sin(clampf(age/.42,.0,1.)*PI)*27.
	var p=floor_at-Vector2(0,23.+3.8*pulse+rise)
	# Keep the entire grip and firing line legible during a close pickup.
	if absf(p.x-body.x)<76 and p.y<body.y-39 and p.y>body.y-148:
		var off=p.x-body.x
		var sign_x=1. if off>=0. else -1.
		p.x+=sign_x*(79.-absf(off))*smoothstep(39.,60.,body.y-p.y)*(1.-smoothstep(120.,148.,body.y-p.y))
	var hue=GOLD if drop.has("gun") or drop.xp<=0 else MINT
	var radius=8.+minf(4.,drop.xp*.11)
	ellipse(floor_at,radius*1.3,4.,Color("0615209b"))
	if drop.has("gun"): p.y-=23.
	ink.glow(self,p,26.+pulse*3.,Color(hue,.85))
	var weapon_id:int=drop.get("gun",drop.get("handoff",-1))
	if weapon_id>=0 and weapon_id<game.cfg.guns.size():
		draw_rect(Rect2(p-Vector2(32,12),Vector2(64,24)),Color("0a192ade"))
		Art.icon(self,game.field.model(weapon_id),Rect2(p-Vector2(31,11),Vector2(62,22)),Color.WHITE,9.,0.,game.field.skin(weapon_id))
	elif drop.get("armor",0)>0 and game.cfg.index.items.has("heavy_vest"):
		var armor_id:int=game.cfg.index.items["heavy_vest"]
		Loot55.chip(self,game.cfg.goods[armor_id],armor_id,Rect2(p-Vector2(16,16),Vector2(32,32)))
	else:
		draw_circle(p,radius+1.5,INK,true,-1,true)
		draw_circle(p,radius,hue,true,-1,true)
		draw_circle(p,radius-2,Color("037669") if hue==MINT else Color("9c5b23"),true,-1,true)
		var corners=PackedVector2Array([p+Vector2(0,-6),p+Vector2(4,0),p+Vector2(0,6),p-Vector2(4,0)])
		draw_colored_polygon(corners,Color("effffe"))
		draw_circle(p-Vector2(4,5),1.9,Color.WHITE,true,-1,true)
	if pickup_labels<6 and (not dense or floor_at.distance_to(body)<180):
		var title="装备"
		if drop.has("gun"): title+=" · "+game.cfg.guns[drop.gun].name
		var span=font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+20
		var rect=Rect2(p-Vector2(span*.5,51.),Vector2(span,28))
		if pickup_labels_at.any(func(r): return r.intersects(rect)): return
		pickup_labels_at.append(rect)
		tag(p-Vector2(0,28),title,hue)
		pickup_labels+=1

static func prop_width(kind:String)->float:
	var idx=Kit55.IDS.find(kind)
	return Kit55.Model.width(idx) if idx>=0 else 161.

func behind(p:Vector2,width:float)->bool:
	var who:Vector2=Vector2(640,390)-game.look
	return p.y>who.y-8 and p.y<who.y+width*.91 and absf(p.x-who.x)<width*.49

func covers_player(p:Vector2,kind:String,level:=0)->bool:
	var id:int=Kit55.IDS.find(kind)
	if id<0:return false
	var width:float=Kit55.Model.width(id)
	var body:Vector2=Vector2(640,390)-game.look
	if absf(p.x-body.x)>width*.48+9. or p.y<body.y-8.:return false
	var height:float=Kit55.Model.height(id,level)*Kit55.Model.Size.UNITS[id]*Kit55.Model.PPM*.8660254
	var delta:=p-body
	if delta.y< -8. or delta.y>height+.11*width:return false
	if id in [4,10,13] and delta.y>width*.23:width*=.68
	return absf(delta.x)<width*.48+9.

func claim_flag(p:Vector2):
	var start=p-Vector2(148,25)
	var top=start-Vector2(0,136)
	var wind=sin(game.s.time*4.)*4.
	draw_line(start,top,INK,6.,true)
	draw_line(start,top,Color("b7c8c6"),2.5,true)
	draw_circle(top,4,GOLD,true,-1,true)
	var flag=PackedVector2Array([top+Vector2(1,5),top+Vector2(63,7+wind),top+Vector2(50,21+wind),top+Vector2(65,35+wind),top+Vector2(1,35)])
	draw_colored_polygon(flag,Color("14655f"))
	draw_polyline(flag,MINT,2.,true)
	draw_line(top+Vector2(13,21),top+Vector2(33,21),MINT,5.,true)
	draw_line(top+Vector2(23,11),top+Vector2(23,31),MINT,5.,true)

func prop(n:int,p:Vector2,w:float,tint:=Color.WHITE):
	var rect:Rect2=ART[n]
	var h:=w/rect.size.aspect()
	ellipse(p,w*.47,w*.156,Color(.03,.035,.065,.44*tint.a))
	sprite(PROPS,rect,p+Vector2(0,w*.166),h,false,tint)

func object(e,p:Vector2):
	if pickup_cursor<pickup_keys.size() and (e.has("art") or e.has("cost") or e.has("station_id")):
		draw_pickups_to(p.y)
	var s=game.s
	if e.has("partner"):allies.draw(self,e.partner,p)
	elif e.has("citizen") or e.has("job"): game.civilians.draw(self,e,p)
	elif e.has("model"):
		vehicle(e,p)
	elif e.has("art"): district.building(e,p)
	elif e.has("nature"): district.terrain_prop(e,p)
	elif e.has("prop_id"): district.street_prop(e,p)
	elif e.has("rail"): district.rail(e,p)
	elif e.has("station_id") or (e.has("cost") and e.kind=="tower"): district.tower(e,p)
	elif e.has("dir"): draw_enemy(e,p)
	elif e.has("regen"):
		prop(8,p,212)
		tag(p-Vector2(0,183),"传送门   %d / %d  %s"%[ceili(e.hp),game.cfg.gate_hp,"恢复中" if e.regen else ""],PINK,e.hp/game.cfg.gate_hp)
		if s.boss.hp<=0: tag(p+Vector2(0,62),"重生 %ds · 恢复暂停"%ceili(s.boss.revive),GOLD)
	elif e.has("next"):
		prop(7,p,115,Color.WHITE if e.kind==0 else Color(.56,1.05,2))
		tag(p-Vector2(0,105),e.get("title",e.get("zone","虚空"))+"裂隙",RED,e.hp/170)
	elif e.has("used"):
		var rescue:bool=e.kind=="rescue"
		if rescue:
			sprite(preload("res://sprites/jump.png"),Rect2(310,50,220,237),p,99*game.art_scale,false,Color(.4,1.18,1.2))
		elif e.kind=="cache": Loot55.pile(self,e,p)
		else: prop(5 if e.kind=="relay" else 6,p,76 if e.kind=="relay" else 58)
		if e.kind not in ["crate","cache"] or (field_page not in ["camp","build"] and not (dense or compact_hud) and p.distance_to(game.screen(game.s.player))<210 and e!=game.nearest()): tag(p-Vector2(0,66 if rescue else 57),NAMES[e.kind],MINT if rescue else GOLD)
	elif e.has("max"):
		var w=prop_width(e.kind)
		var tint=Color(1.,1.,1.,.37) if obscuring_camp.has(e.id) else Color.WHITE
		Kit55.draw(self,e.kind,p,w,tint,e)
		Damage.camp(self,e,p,w,tint.a)
		if e.hp<e.max or (e.kind=="core" and not dense) or (field_page in ["","build","camp"] and (placing<0 or game.cfg.builds[placing][0]!=e.kind)):
			var index=Kit55.IDS.find(e.kind)
			var top:float=Kit55.Model.height(index,Kit55.Model.Awaken.level(e))*Kit55.Model.Size.UNITS[index]*Kit55.Model.PPM*.8660254 if index>=0 else 0.
			tag(p-Vector2(0,maxf(w*.88,top+14.)),label(e.kind)+game.field.Resonance.tag(e)+(" · "+Damage.describe(e) if e.hp<e.max else ""),Damage.COLORS[Damage.state(e)],e.hp/e.max)
	elif not hero_front: draw_hero(p)

# High bits are the original 1px depth bin. Low bits are insertion order,
# so props still precede creatures sharing a baseline, even for equal y.
# Reuse two packed buffers instead of a nested array per creature and row.
const Cast55=preload("res://rift/cast55.gd")
const MOB_TEXTURE=preload("res://rift/art/cast55.res")
var low_regions:Array[Rect2]=[]
var low_sizes:Array[Vector2]=[]
var low_shift:Array[Vector2]=[]
var low_height:=PackedFloat32Array()
func prepare_crowd():
	if rift_ink.sprites.is_empty():rift_ink.prepare(game)
	for row in 6:
		var ref:Rect2=rift_ink.regions[row][0]
		var height:float=game.rift.HEIGHT[int(row/3)]*minf(1.,ref.size.y/(ref.size.x*.59))
		var scale:float=height/Cast55.BASE[row]
		low_height.append(height)
		low_shift.append(Vector2(0,2)-(Cast55.ORIGIN-Vector2(14,12))*scale)
		low_sizes.append(Vector2(196,184)*scale)
		for i in 16:low_regions.append(Cast55.cell(row,i).grow_individual(-14,-12,-14,-12))

func _draw_dense(props:Array):
	var units:Array=game.crowd.units
	var base:=props.size()
	var capacity:=base+units.size()
	if capacity>depth_keys.size(): depth_keys.resize(capacity)
	if units.size()>mob_points.size(): mob_points.resize(units.size())
	for i in base:
		depth_keys[i]=(clampi(roundi(props[i][0])+165,0,1509)<<32)|i
	var n:=base
	var player:Vector2=game.s.player
	var look:Vector2=game.look
	var edge:float= -game.City.TOWN
	var elevated:=player.x<edge
	var feet:=Vector2(640,390)-look
	var clearance:=Rect2(feet-Vector2(52,1),Vector2(104,123))
	for i in units.size():
		var mob:Dictionary=units[i]
		if mob.hp<=0: continue
		var pos:Vector2=mob.p
		var pt:Vector2
		if elevated or pos.x<edge:
			pt=game.screen(pos)
		else:
			var d:=pos-player
			pt=Vector2(640,390)+Vector2((d.x-d.y)*.70710678,(d.x+d.y)*.35355339)-look
		if pt.x< -104 or pt.x>1384 or pt.y< -32 or pt.y>892: continue
		if not hero_front and clearance.has_point(pt): hero_front=true
		mob_points[i]=pt
		depth_keys[n]=((roundi(pt.y)+165)<<32)|(base+i)
		n+=1
	depth_keys.resize(n)
	depth_keys.sort()
	if low_sizes.is_empty():prepare_crowd()
	var tick:float=game.crowd._timer
	var costs:=[0,0,0,0,0,0,0,0,0,0] if profile_render else []
	var batch:int=game.crowd.batch_phase
	for key in depth_keys:
		var id:int=key&0xffffffff
		if id<base:
			if profile_render:
				var entry:Dictionary=props[id][1]
				var tag:=0 if entry.has("job") or entry.has("citizen") else (1 if entry.has("cost") else 2)
				var now:=Time.get_ticks_usec()
				object(entry,props[id][2])
				var elapsed:=Time.get_ticks_usec()-now
				costs[tag]+=elapsed
				if tag==2:
					if entry.has("model"):costs[4]+=elapsed
					elif entry.has("art"):costs[5]+=elapsed
					elif entry.has("prop_id") or entry.has("nature"):costs[6]+=elapsed
					elif entry.has("used"):costs[7]+=elapsed
					elif entry.has("partner"):costs[8]+=elapsed
					else:costs[9]+=elapsed
			else:object(props[id][1],props[id][2])
			continue
		var u:Dictionary=units[id-base]
		var pt:=mob_points[id-base]
		var kind:int=u.get("species",-1)
		if kind<0 or kind>=6:
			var sample:=Time.get_ticks_usec() if profile_render else 0
			draw_enemy(u,pt)
			if profile_render:costs[3]+=Time.get_ticks_usec()-sample
			continue
		# Keep source cells, animation time and pixel picking identical to draw_cast.
		var frame:int
		if u.flash<=0. and u.attack<=0.:
			frame=posmod(int(u.step*1.5),6)
		else:
			frame=Cast55.frame(u,false,tick if batch<0 else posmod(batch-int(u.uid),3)/60.)
		var dir:Vector2=u.dir
		var size:=low_sizes[kind]
		if dir.x<dir.y:size.x= -size.x
		var anchor:=pt+low_shift[kind]
		var tint:=Color.WHITE
		if frame>=6:
			var delta:= -.1 if frame>=10 else float(Cast55.LUNGE[frame-6])
			anchor+=Vector2((dir.x-dir.y)*.70710678,(dir.x+dir.y)*.35355339)*(low_height[kind]*delta)
			if frame>=10:tint=Color(2.25,1.37,1.21) if frame==10 else Color(1.65,1.09,1.04)
		var dst:=Rect2(anchor,size)
		var src:=low_regions[kind*16+frame]
		draw_texture_rect_region(MOB_TEXTURE,dst,src,tint)
		if reticle:reticle.remember(u,pt,MOB_TEXTURE,dst,src)
	if profile_render and game.SenseTiming.active:
		for i in 10:game.SenseTiming.sample(["people","camp","town","elites","cars","facade","street","loot","partners","other"][i],costs[i])

func _draw():
	field_labels.clear()
	if game==null or not visible: return
	if profile_render: _marked=Time.get_ticks_usec()
	dense=game.crowd.units.size()>100
	hero_front=false
	draw_set_transform(kick)
	if reticle:reticle.begin(transform)
	floor_art()
	ink.draw_floor(self)
	DutyInk.ground(self)
	if game.s.field.get("perception_trial",false) and get_parent().exercise:get_parent().exercise.on_ground(self)
	var acting:bool=use_rig and (rig.actions.seat_visible or game.s.outcome=="dead")
	hero_front=acting or (dense and invader_fx.crowded)
	var s=game.s
	fleet.wear.trim()
	var list:Array=[]
	# One scratch list in the same draw order. Repeated Array + copied the
	# whole previously assembled district for every additional actor group.
	var entities:Array=[]
	for group in [game.civilians.visible_people(game),district.props,district.bridges,s.field.stations,s.field.members,s.field.cars,game.scenery,s.boxes,s.buildings,s.nests]:
		entities.append_array(group)
	entities.append(s.portal)
	entities.append(s.boss)
	entities.append({"p":s.player})
	if game.party:entities.append_array(allies.onscreen)
	obscuring_camp.clear()
	var player:Vector2=s.player
	var origin:Vector2=Vector2(640,390)-game.look
	var edge:float= -game.City.TOWN
	var highland:=player.x<edge
	var parked:Array=[]
	for car:Dictionary in s.field.cars:
		if car.hp<=0.:continue
		var car_at:Vector2=game.screen(car.p)
		# All screened loot, enlarged by the 202 px obstruction envelope.
		if car_at.x>=-528. and car_at.x<=1808. and car_at.y>=-400. and car_at.y<=1577.:parked.append(car)
	for e:Dictionary in entities:
		if e.get("used",false) or e.has("source_house") or e.get("state",1)<0: continue
		if e.get("hp",1)<=0 and not (e.has("citizen") or e.has("job") or e.has("model")):
			if e.has("cost") and not e.get("dismantled",false):
				var rubble=game.screen(e.p)
				if district.visible(rubble): Damage.camp(self,e,rubble,prop_width(e.kind))
			continue
		var pos:Vector2=e.p
		var p:Vector2
		if highland or pos.x<edge:p=game.screen(pos)
		else:
			var delta:=pos-player
			p=origin+Vector2((delta.x-delta.y)*.70710678,(delta.x+delta.y)*.35355339)
		if p.x< -322 or p.x>1602 or p.y< -163 or p.y>1340: continue
		var order:float=p.y
		# A low wreck sits below walkers and intact vehicles.
		if e.has("model") and e.hp<=0.: order-=minf(146.,maxf(0.,order+163.))
		# Low loot boxes remain collectible under a car. Never sort them
		# over the hood simply because their center is closer to the camera.
		if e.get("kind","") in ["crate","cache"] and game.Driving.obstructs_in(game,parked,pos,22.):
			order-=125.
		if e.has("art") and e.house.hp<=0:
			district.building(e,p)
			continue
		if e.has("art") and behind(p,e.width): order=389-game.look.y
		elif e.has("cost") and covers_player(p,e.kind,Kit55.Model.Awaken.level(e)):
			obscuring_camp[e.id]=true
			order=389-game.look.y
		if e.has("model") and e.fly and s.field.riding>=0 and e==s.field.cars[s.field.riding]: order+=450.
		list.append([order,e,p])
	prepare_pickups()
	draw_currents()
	if profile_render: mark_draw("scenery")
	if dense:
		_draw_dense(list)
	else:
		for mob:Dictionary in game.crowd.units:
			if mob.hp<=0: continue
			var pt:Vector2=game.screen(mob.p)
			if pt.x< -104 or pt.x>1384 or pt.y< -32 or pt.y>892: continue
			list.append([pt.y,mob,pt])
		list.sort_custom(func(a,b):return a[0]<b[0])
		for item in list: object(item[1],item[2])
	if pickup_cursor<pickup_keys.size(): draw_pickups_to(816.)
	if profile_render: mark_draw("actors")
	if s.field.weather==2:
		for i in 114:
			var start=Vector2(fposmod(i*317-s.time*126,1296),fposmod(i*123+s.time*520,748)-28)
			draw_line(start,start+Vector2(-4,18),Color("bcdaf86a"),1.3,true)
	if game.senses.lights.night_mix>.01:district.night_lights()
	invader_fx.render(self)
	if dense: rift_ink.labels(self)
	if acting:draw_hero(game.screen(s.player))
	elif hero_front and s.field.riding<0 and s.field.inside<0:
		var feet:Vector2=game.screen(s.player)
		draw_hero(feet)
		var pin=feet-Vector2(0,(142.+s.height)*game.art_scale+7.)
		var cue=PackedVector2Array([pin+Vector2(-7,-4),pin+Vector2(0,1),pin+Vector2(7,-4)])
		draw_polyline(cue,INK,5.,true)
		draw_polyline(cue,GOLD,2.4,true)
	if profile_render: mark_draw("skill_effects")
	if s.field.blind>0:
		for j in 9:
			draw_rect(Rect2(j*10,j*7,1280-j*20,720-j*14),Color(.04,.01,.1,.095),false,17.)
	placing_feedback={}
	if placing>=0:
		var player_screen:Vector2=game.screen(s.player)
		ring(player_screen,235,Color("ffd47fc4"))
		if not pointer_ui:
			var cursor:Vector2=get_global_mouse_position() if placement_cursor==null else placement_cursor
			placing_feedback=game.placement(placing,s.player+game.ground_at(cursor-player_screen))
			var p:Vector2=game.screen(placing_feedback.at)
			var valid=placing_feedback.why.is_empty()
			var accent=MINT if valid else RED
			var kind=game.cfg.builds[placing][0]
			var width=prop_width(kind)
			var corners=PackedVector2Array()
			var metrics=Kit55.Model.Size.METRES[placing]
			var half=Vector2(metrics[0],metrics[1])*Kit55.Model.PPM*.5
			for dir in [Vector2(1,-1),Vector2.ONE,Vector2(-1,1),-Vector2.ONE,Vector2(1,-1)]:corners.append(p+game.iso(half*dir))
			draw_colored_polygon(corners.slice(0,4),Color(accent,.21))
			draw_polyline(corners,accent,2.5,true)
			var overlaps=covers_player(p,kind)
			var alpha=.28 if overlaps else .64
			if kind=="tower": district.tower({"p":placing_feedback.at},p,true,valid)
			else: Kit55.draw(self,kind,p,width,Color(.64,1.19,1.10,alpha) if valid else Color(1.18,.47,.42,alpha*.88))
			for j in 4:
				var pt=corners[j]
				draw_polyline(PackedVector2Array([pt.lerp(corners[(j+3)%4],.23),pt,pt.lerp(corners[j+1],.23)]),accent,3.,true)
			var title=label(kind)+"  ·  "+(("已吸附" if placing_feedback.snapped else "可放置") if valid else placing_feedback.why)
			var label_at=p+Vector2(0,64)
			if label_at.y>528:
				label_at=p+Vector2(118 if p.x<player_screen.x else -118,25)
			label_at.x=clampf(label_at.x,137,1143)
			label_at.y=clampf(label_at.y,35,526)
			tag(label_at,title,accent,-1.,true)
	for m in marks:
		var p:Vector2=barrel if m[3]==GOLD else m[0]
		var end:Vector2=m[0]+m[1]
		var dir:Vector2=p.direction_to(end)
		draw_line(p,end,Color(m[3],m[2]*8),2,true)
		var flash:=PackedVector2Array()
		for i in 14:
			flash.append(p+dir.rotated(i*PI/7)*(40 if i==0 else (16 if i%2==0 else 4)))
		draw_colored_polygon(flash,Color("ffad29"))
		draw_line(p,p+dir*24,Color("ffffcc"),4,true)
		for j in 4: draw_circle(p,17-j*3,Color(m[3],.12))
		draw_circle(p,6,Color("fffdc9"))
	for f in fragments: draw_line(f[0],f[0]+f[1]*.03,f[3],2,true)
	draw_set_transform(Vector2.ZERO)
	ink.draw_ink(self)
	DutyInk.overlay(self)
	if game.party:allies.effects(self)
	draw_set_transform(Vector2.ZERO)
	fleet.draw_bars(self)
	if game.s.hurt>.39: draw_rect(Rect2(0,0,1280,720),Color(1,.04,.02,(game.s.hurt-.39)*.6))
	if profile_render: mark_draw("weapons_ui")
	

func txt(pos:Vector2,message:String,size:int,color:=Color.WHITE):
	draw_string(font,pos,message,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

static func sector(a:float)->int:
	return posmod(roundi(a/(PI*.25)),8)


func label(key:String)->String:
	if NAMES.has(key): return NAMES[key]
	for spec in game.cfg.builds:
		if spec[0]==key: return spec[1]
	return key

func art_id(key:String)->int:
	if key in ["lab","storage","fabricator","food_synth","med_station","potion_brewer"]: return 0
	if key in ["wall","barricade","spikes","solar"]: return 4
	if key in ["tower","gun","hmg","radar","mortar","cannon","lamp","windmill"]: return 5
	return 2

func vehicle(e,p:Vector2):
	fleet.draw(self,e,p,driver_pose)


func combat_overlay(p:Vector2):
	var s=game.s
	var d=s.field
	var dir:Vector2=game.iso(Vector2.from_angle(s.face)).normalized()
	p=figure_xform*(p+kick)-kick
	if d.inv>0:
		draw_set_transform(kick)
		ring(p,44*game.art_scale,MINT)
	if d.melee>0:
		draw_set_transform(kick)
		ink.Attack.cut(self,game,p)
	if d.get("unarmed",false) and s.time-d.get("fist_hit_at",-10.)<.133:
		draw_set_transform(kick)
		var u:float=clampf((s.time-d.fist_hit_at)/.133,0.,1.)
		var hit:Vector2=game.screen(d.fist_hit)-game.aim_offset
		for j in 6:
			var ray:=Vector2.from_angle(dir.angle()+j*TAU/6.)
			draw_line(hit+ray*(2.+11.*u),hit+ray*(12.+5.*u),Color("ffde97",1.-u),2.,true)
	if d.armor>0: draw_arc(p,24*game.art_scale,.35,2.78,18,Color("77c8efad"),2,true)

func ground_fx():
	var d=game.s.field
	for b in d.blasts:
		var p=game.screen(b.p)
		ring(p,b.r,RED if b.hostile else GOLD)
		if b.get("style","")!="rocket": tag(p+Vector2(0,b.r*.47+28),"%.1f 秒"%b.left,RED if b.hostile else GOLD)
	if d.mark!=null:
		var p=game.screen(d.mark)
		ring(p,56,GOLD)
		draw_line(p,p-Vector2(0,65),GOLD,3)
		draw_colored_polygon(PackedVector2Array([p-Vector2(0,65),p+Vector2(34,-54),p-Vector2(0,43)]),GOLD)

