extends RefCounted
## Game time drives locomotion and hand actions. The last fall uses a separate
## presentation clock so death can be settled before any frames are displayed.
var upper:="ready"
var lower:="stance"
var gun:="idle"
var progress:=0.
var pickup:=0.
var eat:=0.
var heal:=0.
var board:=0.
var hit:=0.
var fall:=0.
var collapse:=0.
var roll:=0.
var arc:=0.
var direction:=Vector3.FORWARD
var melee:=0.
var toss:=0.
var release:=0.
var cut:=0
var sweep:=0.
var brace:=0.
var airborne:=0.
var plant:=0.
var props:={}
var visit:=Vector2.ZERO
var entering:=false
var seat_visible:=false
var handheld:=true
var bare:=false
var stow:=0.
var free_hands:=0.
var guard:=0.
var extension:=0.
var punch_side:=1
var coil:=0.

static func box(item:Node3D,at:Vector3,size:Vector3,hex:String,twist:=0.):
	var obj:=MeshInstance3D.new()
	var block:=BoxMesh.new()
	block.size=size
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(hex)
	block.material=mat
	obj.mesh=block
	obj.position=at
	obj.rotation.x=twist
	item.add_child(obj)
func setup(r):
	for label in ["blade","grenade","meal","kit"]:
		var prop:=Node3D.new()
		var slot:Node=r.mounts["primary" if label in ["blade","grenade"] else "support"]
		slot.add_child(prop)
		props[label]=prop
		prop.visible=false
	build_props(props)

static func build_props(props:Dictionary):
	var knife:Node3D=props.blade
	box(knife,Vector3.ZERO,Vector3(.041,.038,.184),"24263b")
	box(knife,Vector3(0,0,.081),Vector3(.075,.095,.017),"e3913a")
	box(knife,Vector3(0,0,.18),Vector3(.019,.052,.194),"829ab6")
	box(knife,Vector3(0,.004,.264),Vector3(.017,.038,.059),"b5cde3",-.18)
	box(knife,Vector3(0,-.022,.186),Vector3(.021,.01,.196),"effaff")
	var bomb:Node3D=props.grenade
	box(bomb,Vector3(0,.055,.03),Vector3(.082,.116,.082),"333644")
	for j in 3:box(bomb,Vector3(0,.016+j*.032,.03),Vector3(.088,.026,.088),"73864b")
	box(bomb,Vector3(.009,.128,.03),Vector3(.047,.035,.055),"efbc41")
	box(props.meal,Vector3(0,.035,.038),Vector3(.072,.143,.078),"178488")
	box(props.meal,Vector3(0,.037,.038),Vector3(.075,.046,.08),"d4f6ff")
	box(props.meal,Vector3(0,.117,.038),Vector3(.048,.028,.049),"324164")
	box(props.kit,Vector3(0,.037,.03),Vector3(.15,.112,.078),"b12642")
	box(props.kit,Vector3(0,.037,.071),Vector3(.075,.024,.009),"fff5ef")
	box(props.kit,Vector3(0,.037,.071),Vector3(.024,.075,.009),"fff5ef")

func sample(w,art:int):
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	for category in ["blade","grenade"]:
		var is_blade:bool=category=="blade"
		if is_blade and art!=8 and d.melee<=0:continue
		if not is_blade and art!=6 and s.time-d.cast_at>.5:continue
		var id:int=d.weapon if art==(8 if is_blade else 6) else (8 if is_blade else 6)
		var n:int=w.field.phase(id)
		var obj:Node3D=props[category]
		if obj.get_meta("phase",0)!=n:
			obj.set_meta("phase",n)
			preload("res://hero/void_form.gd").grow(obj,{"key":"melee" if is_blade else "grenade"},n)
	var cue:Dictionary=w.performance_cue
	var dead:bool=s.outcome=="dead"
	var elapsed:float=s.time-cue.get("at",-10.)
	progress=clampf(elapsed/cue.get("duration",1.),0.,1.)
	var tag:String=cue.action if progress<1. and elapsed>=0. else ""
	var t:=smoothstep(0.,.36,progress)*(1.-smoothstep(.61,1.,progress))
	var busy:bool=dead or d.dash>0. or s.air>0. or s.attack>0. or s["reload"]>0. or d.melee>0.
	if busy and tag not in ["enter","exit"]:tag=""
	if dead:tag=""
	entering=tag=="enter"
	seat_visible=entering or tag=="exit"
	visit=Vector2.ZERO
	if seat_visible:
		var delta:Vector2=w.screen(cue.source)-w.screen(s.player)
		visit=delta.limit_length(95.)*(1.-smoothstep(0.,1.,progress))
		var weight:=progress if entering else 1.-progress
		visit.y-=sin(progress*PI)*11.+weight*13.
	pickup=t if tag=="pickup" else 0.
	eat=t if tag=="eat" else 0.
	heal=t if tag=="treat" else 0.
	board=t if seat_visible else 0.
	hit=sin(PI*clampf((.54-s.hurt)/.32,0.,1.)) if s.hurt>0. and not dead else 0.
	collapse=smoothstep(.01,.51,w.presentation_time) if dead else 0.
	fall=smoothstep(.34,1.03,w.presentation_time) if dead else 0.
	var slide:=clampf(1.-d.dash/w.field.DASH_TIME,0.,1.)
	roll=smoothstep(.04,.96,slide) if not dead and d.dash>0. else 0.
	arc=sin(PI*slide) if not dead and d.dash>0. else 0.
	var dash:Vector2=w.iso(d.get("dash_dir",Vector2.RIGHT))*Vector2(1,2)
	if dash.length_squared()>.001:direction=Vector3(dash.x,0,dash.y).normalized()
	var swing:=clampf(1.-d.melee/.22,0.,1.)
	cut=d.get("cut",0)
	melee=smoothstep(0.,.24,swing)*(1.-smoothstep(.54,1.,swing)) if not dead else 0.
	sweep=(smoothstep(.03,.73,swing)*2.-1.)*(-1. if cut==1 else 1.) if cut!=2 else 0.
	var since:float=s.time-d.get("cast_at",-10.)
	release=smoothstep(.075,.24,since)
	toss=smoothstep(0.,.09,since)*(1.-smoothstep(.24,.48,since)) if since>=0. and not dead and roll<=0. and melee<=0. and s["reload"]<=0. else 0.
	brace=(1.-smoothstep(.05,.36,s.time-d.fired_at)) if d.fired_id==d.weapon and art<6 and not busy and s["reload"]<=0. else 0.
	if s.attack>0. and art<6 and d.melee<=0. and not dead: brace=1.
	airborne=clampf(1.-s.air/.72,0.,1.)
	plant=sin(PI*clampf(1.-s.land/.15,0.,1.)) if not dead else 0.
	lower="fallen" if dead else "roll" if arc>0. else "leap" if s.air>0. else s.motion
	upper="death" if dead else "hurt" if hit>.02 else tag if tag!="" else "melee" if melee>0. else "throw" if toss>0. else "ready"
	gun="reload" if s["reload"]>0 else "fire" if s.attack>0 else "idle"
	handheld=art not in [6,8] and d.melee<=0 and toss<.08 and (not entering or progress<.58)
	props.blade.visible=(art==8 or d.melee>0) and not dead
	props.grenade.visible=((art==6 and s.ammo>0 and toss==0.) or (toss>0. and since<.14)) and d.melee<=0 and not dead
	bare=d.get("unarmed",false)
	var transition:float=s.time-d.get("stow_at",-10.)
	stow=smoothstep(0.,.11,transition) if bare else 1.-smoothstep(0.,.16,transition)
	free_hands=smoothstep(.09,.22,transition) if bare else 0.
	if s.attack>0. and not bare: stow=0.
	var punch_age:float=s.time-d.get("fist_at",-10.)
	punch_side=d.get("fist_side",1)
	var lift:=1. if d.get("fist_combo",false) else smoothstep(0.,.065,punch_age)
	guard=lift*(1.-smoothstep(.53,1.38,punch_age)) if bare and not dead else 0.
	extension=guard*smoothstep(.028,.124,punch_age)*(1.-smoothstep(.153,.322,punch_age))
	coil=guard*sin(PI*clampf(punch_age/.086,0.,1.))
	if bare:
		brace=0.
		gun="empty"
		if upper=="ready": upper="punch" if extension>0. else "unarmed"
		handheld=handheld and transition<.1
		props.blade.visible=false
		if toss==0.: props.grenade.visible=false
	elif s.attack>0. or melee>0.: free_hands=0.
	props.meal.visible=eat>.21
	props.kit.visible=heal>.21

# Swing the arm opposite the advancing leg. Targets are relative to the
# shoulder so the same solve also works with a backpack and body armour.
func bare_palm(base:Basis,shoulder:Vector3,i:int,phase:float,weight:float,run:float,t:float)->Vector3:
	var swing:float=lerpf(cos(phase),-cos(phase-.63),run)*i*weight
	var arm:=Vector3(.081*i,-.534+.078*weight+.212*run,.065+.099*run)
	arm.z+=swing*(.231+.165*run)
	arm.y+=.01*sin(t*3.6)+maxf(0.,swing)*(.062+.193*run)
	arm.x-=i*maxf(0.,swing)*(.055+.105*run)
	var protect:=Vector3(.003*i,.11+.025*i,.265+.027*i)
	if i==punch_side:
		protect=protect.lerp(Vector3(.06*i,.042,.175),coil)
		protect=protect.lerp(Vector3(-.093*i,.058,.578),extension)
	else:
		protect.y+=.054*extension
		protect.z-=.08*extension
	arm=arm.lerp(protect,guard)
	return shoulder+base*arm.limit_length(.58)

func body_transform()->Transform3D:
	if roll<=0.:return Transform3D.IDENTITY
	var axis:=Vector3.UP.cross(direction)
	var pivot:=Vector3.UP*(.89-.27*arc)
	return Transform3D(Basis(axis,TAU*roll),pivot)*Transform3D(Basis.IDENTITY,-pivot)

func reach(base:Basis,belt:Vector3,shoulder:Vector3,i:int,palm:Vector3)->Vector3:
	var side:=float(i)
	if i>0:
		palm=palm.lerp(belt+base*Vector3(.13,-.175,.405),pickup)
		palm=palm.lerp(belt+base*Vector3(.06,.52,.269),eat)
		palm=palm.lerp(belt+base*Vector3(-.156,.3+.034*sin(progress*17.),.215),heal)
		palm=palm.lerp(belt+base*Vector3(.28,.31,.43),board)
		palm=palm.lerp(belt+base*Vector3(.244,.239,.234),melee+toss)
	elif melee>0.:
		var path=Vector3(.51*sweep,.37-.18*sweep,.615-.245*absf(sweep))
		if cut==2: path=Vector3(-.086,.32,.76)
		palm=palm.lerp(belt+base*path,melee)
	elif toss>0.:
		palm=palm.lerp(belt+base*Vector3(-.24+.32*release,.75-.56*release+.18*sin(PI*release),-.24+.79*release),toss)
	palm=palm.lerp(belt+base*Vector3(side*.145,.184,.435),arc)
	palm=palm.lerp(belt+base*Vector3(side*.367,.098,.226),collapse)
	palm=palm.lerp(belt+base*Vector3(side*.502,-.085,-.235+side*.17),fall)
	return shoulder+(palm-shoulder).limit_length(.584)

