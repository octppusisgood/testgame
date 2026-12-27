extends SubViewport
## Single articulated character, in metres. The camera is matched to the city.
const Art=preload("res://armament.gd")
const Rack=preload("res://hero/armory.gd")
var attachments=preload("res://hero/attachments.gd").new()
var outfit=preload("res://hero/outfit.gd").new()
var actions=preload("res://hero/actions.gd").new()
var tumble:=Transform3D.IDENTITY
var weapon:Dictionary={}
var age:=10.
var alt_age:=10.
var loaded:=true
var swap:=0.
const S:=3.12
const PIX:=768
const Budget=preload("res://city/visual_budget.gd")
const INK=preload("res://hero/edge.gdshader")
const FIBER=preload("res://hero/fiber.gdshader")
var camera:=Camera3D.new()
var bones:=Skeleton3D.new()
var ids:={}
var poses:={}
var pieces:={}
var muzzle:=Vector2.ZERO
var port:=Vector2.ZERO
var knife_tip:=Vector2.ZERO
var bore:=Vector2.RIGHT
var foot:=Vector2.ZERO
var lean:=0.
var last_yaw:=0.
var spring:=0.
var last_time:=-1.
var weight:=0.
var carry:=0.
var sprint:=0.
var gait_scale:=1.
var run_heading:=0.
var bound:=0.
var flank:=0.
var retreat:=0.
var stride:=Vector2.ZERO
var frames:=0
var mounts:Dictionary={}
var blink:=0.
var low_cost:=false
var silhouette:ShaderMaterial
const DISPLAY:=76.*S/PIX

# Avatar rigs have independent poses, blink, outfit and weapons. All copies
# can share the original immutable body surfaces and GPU vertex buffers.
const Operators=preload("res://hero/roster.gd")
static var body_meshes:={}
static var models:={}
var operator_id:="sparrow"
var uniform:=false
var stature:=1.
static var warmed:=false

static func prepare_body():
	body_meshes=load_surface("res://hero/sparrow.meshbin")
	models["sparrow"]=body_meshes

static func load_surface(path:String)->Dictionary:
	var dest:={}
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file:
		push_error("Missing player model "+path)
		return dest
	for n in file.get_32():
		var size_name:=file.get_32()
		var nv:=file.get_32()
		var ni:=file.get_32()
		var key:=file.get_buffer(size_name).get_string_from_utf8()
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		var v:=PackedVector3Array()
		v.resize(nv)
		var normal:=v.duplicate()
		var color:=PackedColorArray()
		color.resize(nv)
		var pos:=file.get_buffer(nv*12).to_float32_array()
		var nor:=file.get_buffer(nv*12).to_float32_array()
		var col:=file.get_buffer(nv*4)
		for i in nv:
			var j:=i*3
			v[i]=Vector3(pos[j],pos[j+1],pos[j+2])
			normal[i]=Vector3(nor[j],nor[j+1],nor[j+2])
			j=i*4
			color[i]=Color8(col[j],col[j+1],col[j+2],col[j+3])
		data[Mesh.ARRAY_VERTEX]=v
		data[Mesh.ARRAY_NORMAL]=normal
		data[Mesh.ARRAY_COLOR]=color
		data[Mesh.ARRAY_INDEX]=file.get_buffer(ni*4).to_int32_array()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		dest[key]=mesh
	file.close()
	return dest

static func costume(key:String)->Dictionary:
	if not models.has(key):models[key]=load_surface("res://hero/agents/"+key+".meshbin")
	return models[key]

func dress(id:String,suit:bool):
	if operator_id==id and uniform==suit:return
	if not Operators.IDS.has(id):id="sparrow"
	operator_id=id
	uniform=suit
	var model:Dictionary=costume(id)
	var clothes:Dictionary=costume(id+"_ops") if suit else model
	for key:String in body_meshes:
		pieces[key].mesh=model.get(key) if key in ["head","tail","ribbon"] else clothes.get(key)
	pieces.fieldpack.mesh=clothes.get("fieldpack")
	pieces.ribbon.visible=pieces.ribbon.mesh!=null
	pieces.tail.visible=pieces.tail.mesh!=null
	# The three headsets are rigid relative to the skull, unlike the bow.
	pieces.ribbon.position=Vector3.ZERO if id=="sparrow" else Vector3(0,-.183,.142)
	stature=Operators.HEIGHT[Operators.IDS.find(id)]
	bones.scale=Vector3.ONE*stature
	outfit.replace_skin(self)

func prepare_mutation():
	if warmed or DisplayServer.get_name()=="headless":return
	warmed=true
	# Register both shader variants with the same viewport / vertex formats
	# during initial setup, before the first pickup changes a weapon in play.
	var form:=preload("res://hero/void_form.gd")
	var primer:=MeshInstance3D.new()
	primer.name="MaterialPrimer"
	primer.position=Vector3(0.,-120.,0.)
	primer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	primer.mesh=pieces.weapon.mesh
	primer.material_override=form.skin(1)
	form.grow(primer,weapon,1)
	add_child(primer)
	RenderingServer.frame_post_draw.connect(primer.queue_free,CONNECT_ONE_SHOT)

func _ready():
	size=Vector2i(PIX,PIX)
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=S
	add_child(camera)
	camera.position=Vector3(0,4.84,6.928203)
	camera.look_at(Vector3(0,.84,0))
	camera.current=true
	foot=camera.unproject_position(Vector3.ZERO)
	add_child(bones)
	var mat:=ShaderMaterial.new()
	mat.shader=FIBER
	var outline:=ShaderMaterial.new()
	outline.shader=INK
	mat.next_pass=outline
	silhouette=outline
	if body_meshes.is_empty():prepare_body()
	for key:String in body_meshes:
		var part:=MeshInstance3D.new()
		part.mesh=body_meshes[key]
		part.material_override=mat
		part.name=key
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pieces[key]=part
	var pack:=MeshInstance3D.new()
	pack.name="fieldpack"
	pack.material_override=mat
	pack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pieces.chest.add_child(pack)
	pieces["fieldpack"]=pack
	joint("hip")
	joint("chest","hip")
	joint("head","chest")
	joint("tail","head")
	joint("ribbon","head")
	for id in Rack.PARTS.values():
		var node:=MeshInstance3D.new()
		node.name=id
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pieces[id]=node
	weapon=Rack.bind_meshes(pieces,"smg")
	joint("weapon","chest")
	joint("bolt","weapon")
	joint("magazine","weapon")
	for side in ["-1","1"]:
		joint("thigh"+side,"hip")
		joint("leg"+side,"thigh"+side)
		joint("boot"+side,"leg"+side)
		joint("arm"+side,"chest")
		joint("sleeve"+side,"arm"+side)
		joint("hand"+side,"sleeve"+side)
	for pair in [["primary","hand-1"],["support","hand1"],["utility","hip"],["harness","chest"],["wrist","sleeve1"],["helmet","head"]]:
		var marker:=Marker3D.new()
		marker.name="mount_"+pair[0]
		pieces[pair[1]].get_parent().add_child(marker)
		mounts[pair[0]]=marker
	attachments.setup(self)
	outfit.setup(self)
	actions.setup(self)
	prepare_mutation()

func joint(key:String,parent:=""):
	var index:=bones.get_bone_count()
	ids[key]=index
	bones.add_bone(key)
	if parent!="": bones.set_bone_parent(index,ids[parent])
	var slot:=BoneAttachment3D.new()
	slot.name="socket_"+key
	bones.add_child(slot)
	slot.bone_idx=index
	slot.add_child(pieces[key])

func pose(key:String,rot:Basis,p:Vector3):
	var id:int=ids[key]
	var parent:=bones.get_bone_parent(id)
	var tr:=tumble*Transform3D(rot,p)
	poses[id]=tr
	if parent>=0: tr=poses[parent].affine_inverse()*tr
	bones.set_bone_pose(id,tr)

func limb(a:Vector3,b:Vector3,pole:Vector3,r:float,one:String,two:String,frame:Basis):
	var dir:=a.direction_to(b)
	var mid:Vector3=(a+b)*.5+pole.slide(dir).normalized()*sqrt(maxf(.00001,r*r-a.distance_squared_to(b)*.25))
	pose(one,Basis(Quaternion(frame*Vector3.DOWN,a.direction_to(mid)))*frame,a)
	pose(two,Basis(Quaternion(frame*Vector3.DOWN,mid.direction_to(b)))*frame,mid)

func update_character(w):
	# The city already downsamples the 768 px character to under 90 px.
	# Use a single ink pass under heavy load, with hysteresis at the boundary.
	var amount:int=w.crowd.units.size()
	var light:bool=amount>=(Budget.CLEAR if low_cost else Budget.MANY)
	if light!=low_cost:
		low_cost=light
		var fabric:ShaderMaterial=pieces.head.material_override
		fabric.next_pass=null if low_cost else silhouette
		fabric.set_shader_parameter("rim_ink",low_cost)
		msaa_3d=Viewport.MSAA_DISABLED if low_cost else Viewport.MSAA_2X
	var agent:Dictionary=w.actor()
	dress(agent.get("agent_id","sparrow"),agent.get("agent_suit",false))
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var v:Vector2=w.iso(w.stride_velocity if w.stride_tick==s.tick else s.vel)*Vector2(1,2)
	gait_scale=clampf(90./(76.*w.art_scale),1.45,2.15)
	var ray:Vector2=w.iso(Vector2.from_angle(s.face))*Vector2(1,2)
	if d.melee>0. and d.has("cut_dir"): ray=w.iso(d.cut_dir)*Vector2(1,2)
	elif s.time-d.cast_at<.33 and d.fire_vec.length_squared()>.01: ray=d.fire_vec*Vector2(1,2)
	var spec:Dictionary=w.cfg.guns[d.weapon]
	var id:String=spec.key
	if not Rack.catalog().has(id):id=Rack.CLASSES[spec.art] if spec.art<6 else ("rpg" if spec.art==7 else "smg")
	if id!=weapon.key:weapon=Rack.bind_meshes(pieces,id)
	attachments.sync(self,w)
	outfit.sync(self,w)
	actions.sample(w,spec.art)
	for node in ["weapon","magazine","bolt"]:
		pieces[node].get_parent().visible=actions.handheld
	tumble=actions.body_transform()
	loaded=s.ammo>0
	age=s.time-d.fired_at if d.fired_id==d.weapon else 30.
	alt_age=s.time-agent.get("instrument",{}).get("special_at",-60.) if spec.kind=="tool" else 30.
	swap=1.-smoothstep(0.,.19,s.time-d.swap_at)
	var kick:float=Art.recoil(spec.art,age)*float(spec.get("kick",1.))
	var reload_phase:=1.-clampf(s["reload"]/w.field.reload_time(),0.,1.)
	animate(atan2(ray.x,ray.y),v,s.phase,s.time,maxf(s.duck,s.land*3.8),s.height/94.,kick,reload_phase,s.pitch)

func animate(face:float,movement:Vector2,phase:float,t:float,duck:float,leap:float,kick:float,reload_phase:float,pitch:float):
	var eyelid:=maxf(1.-smoothstep(.018,.104,absf(fposmod(t,7.41)-2.84)),1.-smoothstep(.01,.086,absf(fposmod(t,7.41)-6.13)))
	var close:=maxf(eyelid,maxf(smoothstep(.56,.97,actions.hit),smoothstep(.24,.92,actions.fall)))
	if close!=blink:
		blink=close
		pieces.head.material_override.set_shader_parameter("blink",blink)
	var dt:=clampf(t-last_time,0.,.05)
	if last_time<0.: last_yaw=face
	var change:=angle_difference(last_yaw,face)
	spring=clampf(spring*exp(-dt*8.)-change*.49,-.77,.77)
	last_yaw=face
	last_time=t
	frames+=1
	var speed:=movement.length()
	var running:=smoothstep(205.,348.,speed) if actions.lower=="run" else 0.
	sprint=lerpf(sprint,running,1.-exp(-dt*(25. if running>sprint else 16.)))
	var run:=sprint*(1.-maxf(actions.arc,actions.collapse))
	var moving:=smoothstep(4.,81.,speed)
	weight=lerpf(weight,moving,1.-exp(-dt*26.))
	if speed>5.:
		var heading:=atan2(movement.x,movement.y)
		if weight<.16 or frames<=1: run_heading=heading
		run_heading=lerp_angle(run_heading,heading,1.-exp(-dt*34.))
		stride=Vector2(sin(run_heading),cos(run_heading)) if run>.01 else movement.normalized()
	# Sprint with the hips facing the route. Keep aimed attacks and
	# weapon sockets exactly on the live cursor when the player fires.
	var align:float=run*(1.-maxf(actions.brace,maxf(actions.toss,actions.melee)))*(1.-actions.guard)
	if kick>0. or actions.gun=="fire": align=0.
	face=lerp_angle(face,run_heading,smoothstep(.04,.8,align))
	var walk:=Vector3(stride.x,0,stride.y)
	var base:=Basis(Vector3.UP,face)
	var f:=base.z
	var x:=base.x
	var dodge:float=actions.arc
	var free:=1.-maxf(actions.melee,maxf(actions.toss,maxf(dodge,actions.fall)))
	var ready:float=free*(1.-actions.brace)*(1.-leap)*(1.-sin(PI*reload_phase))
	carry=lerpf(carry,run*ready,1.-exp(-dt*17.))
	if actions.brace>0.: carry=0.
	flank=walk.dot(x)*weight*free
	retreat=maxf(0.,-walk.dot(f))*weight*free
	var drive:=run*weight*(1.-leap)
	var twist:=cos(phase-.23)*drive
	var lower:=base*Basis(Vector3.UP,walk.dot(x)*.37*weight+(.071*sin(phase)*weight-.09)*(1.-drive)-.15*twist)
	# The hips compress over the planted foot and rise into flight.
	bound=-cos(2.*(phase-.52))*drive
	var breath:=sin(t*3.6)*.004
	var belt:=Vector3(0,.974+breath-.235*duck-.044*absf(cos(phase))*weight-.115*leap-.42*dodge-.38*actions.pickup-.22*actions.board-.045*actions.hit,0)+x*.018*sin(phase)*weight
	belt.y+=(.044*absf(cos(phase))-.039)*drive+.054*bound
	belt+=x*.031*cos(phase-.59)*drive
	belt-=Vector3.UP*(.065*actions.melee+.038*actions.brace+.052*actions.plant)
	belt+=f*(actions.melee*(.14 if actions.cut==2 else .074)+.049*actions.brace-.044*retreat)+x*(.053*flank)
	belt.y=lerpf(belt.y,.57,actions.collapse)
	belt.y=lerpf(belt.y,.185,actions.fall)
	var slope:float=.145+.152*weight+.065*run+.24*duck+.08*leap+.72*dodge+.82*actions.pickup+.29*actions.board+.18*actions.heal-.27*actions.hit
	slope+=.095*actions.brace+.2*actions.melee+.17*actions.plant-.14*retreat+.31*actions.toss*(actions.release-.5)
	var strike:float=actions.extension-.25*actions.coil
	belt+=f*.098*strike
	belt.y-=.048*actions.guard
	slope+=.126*strike-.058*actions.free_hands*(1.-weight)
	slope=lerpf(slope,.34,actions.collapse)
	slope=lerpf(slope,-1.60,actions.fall)
	var chest:=base*Basis(Vector3.UP,.182*(1.-actions.free_hands)+.04*sin(phase)*weight+.128*twist-.49*actions.punch_side*strike+.21*actions.hit+.65*actions.sweep*actions.melee+.64*actions.toss*(actions.release-.5))*Basis(Vector3.RIGHT,slope-kick*.047)*Basis(Vector3.BACK,-.115*flank+.09*spring+.066*sin(phase+.45)*drive)
	upper_body(base,lower,chest,belt,pitch,phase,t,run,dodge,leap)
	lower_body(lower,belt,f,x,walk,phase,run,duck,leap,dodge)
	weapon_pose(base,chest,belt,pitch,kick,reload_phase,slope,run,dodge,phase)

func upper_body(base:Basis,lower:Basis,chest:Basis,belt:Vector3,pitch:float,phase:float,t:float,run:float,dodge:float,leap:float):
	var skull:=belt+chest*Vector3(0,.681,.042)-Vector3.UP*.019*bound
	var tilt:=base*Basis(Vector3.RIGHT,-.267+pitch*.5+.074*run+.85*dodge+.64*actions.pickup+.22*actions.heal-.17*actions.hit-1.26*actions.fall)*Basis(Vector3.BACK,.036*sin(phase)*weight+.19*actions.hit+.25*actions.fall)
	var tassel:=tilt*Basis(Vector3.UP,spring+.159*sin(phase)*weight+.138*sin(t*2.15))*Basis(Vector3.RIGHT,.105*sin(phase*2.)*weight-.14*run*cos(phase*2.-1.2)-.237*(1.-weight)+.31*leap+.042*cos(t*4))
	pose("hip",lower,belt)
	pose("chest",chest,belt)
	pose("head",tilt,skull)
	pose("tail",tassel,skull+tilt*Vector3(0,.15,-.154))
	var sway:=.34*spring+.09*weight*sin(phase-.5)+.055*sin(3.5*t) if operator_id=="sparrow" else 0.
	pose("ribbon",tilt*Basis(Vector3.BACK,sway),skull+tilt*Vector3(0,.183,-.142))

# One stride has one stance and one recovery per leg. X is fore/aft
# displacement in metres, Y is ankle height and Z is the toe pitch.
func runner(a:float)->Vector3:
	var t:=fposmod(a/TAU,1.)
	var plant:=.40/gait_scale
	if t<plant:
		return Vector3(.344-2.*gait_scale*t,.122+.083*smoothstep(.63,1.,t/plant),-.045*(1.-smoothstep(0.,.19,t/plant))+.44*smoothstep(.62,1.,t/plant))
	var swing:=(t-plant)/(1.-plant)
	if swing<.23:
		var u:=swing/.23
		return Vector3(-.456-.212*(1.-pow(1.-u,3)),lerpf(.205,.592,sin(u*PI*.5)),lerpf(.44,1.14,smoothstep(0.,1.,u)))
	if swing<.82:
		var u:=(swing-.23)/.59
		return Vector3(lerpf(-.668,.501,smoothstep(0.,1.,u)),.592-.349*smoothstep(.04,1.,u),lerpf(1.14,-.17,smoothstep(.08,.96,u)))
	var u:=(swing-.82)/.18
	return Vector3(.501-.157*u*u,.243-.121*smoothstep(0.,1.,u),lerpf(-.17,-.045,smoothstep(0.,1.,u)))

func lower_body(lower:Basis,belt:Vector3,f:Vector3,x:Vector3,walk:Vector3,phase:float,run:float,duck:float,leap:float,dodge:float):
	for i in [-1,1]:
		var key:=str(i)
		var a:float=phase+(PI if i<0 else 0.)
		var upstroke:=maxf(0.,sin(a))
		var length:=lerpf(.252,.355,run)*(1.-duck*.44)
		var ankle:=Vector3(0,.12,0)+lower*Vector3(i*(.222-.113*weight),0,.127*i*(1.-weight))
		ankle+=weight*(walk*(-cos(a)*length)+Vector3.UP*upstroke*(.117+.169*run))
		# Open the stance on side steps so the planted foot never crosses its partner.
		ankle+=x*i*(.138*absf(flank)+.055*actions.brace)+f*(.091*i*absf(flank)+.16*i*actions.melee)
		var blend:=weight*run*(1.-leap)
		var sample:=runner(a) if blend>.0001 else Vector3.ZERO
		var narrow:Vector3=Vector3(walk.z,0.,-walk.x)*(.092*i)
		ankle=ankle.lerp(walk*sample.x+narrow+Vector3.UP*sample.y,blend)
		ankle+=leap*(f*i*.255*cos(PI*actions.airborne)+Vector3.UP*(.095*i*cos(PI*actions.airborne)))
		ankle+=leap*(f*(i*.193-.079)+Vector3.UP*(.222+.069*i))
		ankle=ankle.lerp(belt+lower*Vector3(.13*i,-.254,-.19+.08*i),dodge)
		ankle.y+=.24*actions.board if i==1 else 0.
		ankle=ankle.lerp(lower*Vector3(.192*i,.1,.268*i),actions.collapse)
		ankle=ankle.lerp(lower*Vector3(.236*i,.113,.83+.039*i),actions.fall)
		var socket:=belt+lower*Vector3(.084*i,0.,0.)
		if blend>.01: ankle=socket+(ankle-socket).limit_length(.913)
		limb(socket,ankle,f+x*(.388-.296*blend)*i,.457,"thigh"+key,"leg"+key,lower)
		pose("boot"+key,lower*Basis(Vector3.UP,i*(.18-.13*blend))*Basis(Vector3.RIGHT,lerpf((.36*upstroke-.16*sin(2.*a)*upstroke)*weight,sample.z,blend)+.29*leap+.65*dodge-1.22*actions.fall),ankle)

func weapon_pose(base:Basis,chest:Basis,belt:Vector3,pitch:float,kick:float,reload_phase:float,slope:float,run:float,dodge:float,phase:float):
	if weapon.kind=="instrument":
		instrument_pose(base,chest,belt,run,dodge,phase)
		return
	var x:=base.x
	var f:=base.z
	var reload_curve:=sin(PI*reload_phase)
	var release:=smoothstep(.18,.44,reload_phase)*(1.-smoothstep(.52,.78,reload_phase))
	var family:int=7 if weapon.kind=="rpg" else weapon.family
	var forward:float=[.429,.299,.244,.255,.254,.246,0.,.245][family]
	var shoulder:float=[.026,.065,.093,.092,.1,.111,0.,.197][family]
	var level:float=[.405,.364,.367,.373,.378,.349,0.,.407][family]
	var pitch_gun:float=clampf(pitch,-.16,.13)-Art.KICK[family]*kick*.76
	pitch_gun+=.54*dodge+swap*.37-reload_curve*(.22 if family==7 else .38)
	var gun:=base*Basis(Vector3.RIGHT,pitch_gun)*Basis(Vector3.BACK,-(.23 if family==7 else .61)*reload_curve)
	var grip:Vector3=belt+f*(forward+.22*slope-kick*Art.PULL[family]*.009-.038*reload_curve)+Vector3.UP*(level-.072*reload_curve-.034*run-swap*.07)-x*shoulder
	var lower:float=maxf(actions.pickup,maxf(actions.heal,actions.eat))
	grip=grip.lerp(belt+base*Vector3(-.27,.21,.167),lower)
	var tuck:float=carry*(1.-actions.melee)*(1.-actions.toss)
	grip+=Vector3.UP*(.047*actions.brace-.115*tuck+.021*sin(phase*2.-.57)*tuck)-f*(.068*tuck+.029*actions.brace)
	grip+=x*(.044*sin(phase+.24)*tuck)+f*.032*cos(phase)*tuck
	gun=gun*Basis(Vector3.UP,(.51+.095*sin(phase-.18))*tuck)*Basis(Vector3.RIGHT,(.43+.061*sin(phase*2.-.59))*tuck)
	gun=gun*Basis(Vector3.RIGHT,lower*.91+actions.hit*.31+actions.collapse*.29-actions.toss*(1.5-2.1*actions.release))*Basis(Vector3.UP,actions.melee*actions.sweep*1.48-actions.collapse*1.28)
	if actions.stow>0. and actions.toss<=0.:
		gun=gun.slerp(base*Basis(Vector3.RIGHT,1.23),actions.stow)
		grip=grip.lerp(belt+base*Vector3(-.26,.044,.15),actions.stow)
	# Tuck the weapon parallel to the shoulders while rolling.
	gun=gun.slerp(base*Basis(Vector3.UP,1.47),smoothstep(.05,.73,dodge))
	grip=actions.reach(base,belt,belt+chest*Vector3(-.171,.379,0),-1,grip)
	var rack:=Art.cycle(family,age)
	var action:=Vector3(0,-rack.y*.00145,rack.x*.0018)
	if family in [0,1,3,4]:action.z-=.032*Art.pulse(reload_phase-.73,.095,.235)
	var offset:=Vector3(.128,-.173,-.05)*release
	var mag_rot:=gun
	var feed:String=weapon.feed
	var grasp:=smoothstep(.02,.22,reload_phase)*(1.-smoothstep(.72,.96,reload_phase))
	var support:Vector3=weapon.Support+Vector3(.019,0,0)
	pieces.magazine.visible=true
	match feed:
		"grip":
			offset=Vector3(.064,-.139,-.04)*release
			support=Vector3(.038,-.019,.018)
		"rear":
			offset=Vector3(.126,-.148,.062)*release
		"drum","belt":
			offset=Vector3(.134,-.204,.031)*release
			mag_rot=gun*Basis(Vector3.RIGHT,-.22*release)
		"shell":
			var feed_time:=fposmod(reload_phase*3.,1.)
			offset=Vector3(.086,-.105,.028)*sin(PI*feed_time)
			pieces.magazine.visible=reload_phase>0. and reload_phase<.99 and feed_time>.08 and feed_time<.92
			support.z+=action.z
		"rocket":
			offset=Vector3(.041,.102,.18)*(1.-smoothstep(.24,.8,reload_phase))
			pieces.magazine.visible=loaded or (reload_phase>.22 and reload_phase<1.)
	if family==4: support.y-=.018
	if family==5: support.y-=.015
	var magazine:Vector3=grip+gun*weapon.Magwell+base*offset
	pose("weapon",gun,grip)
	pose("bolt",gun,grip+gun*action)
	pose("magazine",mag_rot,magazine)
	hold(base,chest,belt,gun,grip,support,magazine,mag_rot,grasp,phase,run)

# Same skeleton and inverse kinematics for every assignment. The instrument
# grip, auxiliary hand, linkage and rotor follow separate motion curves.
func instrument_pose(base:Basis,chest:Basis,belt:Vector3,run:float,dodge:float,phase:float):
	var swing:=smoothstep(.017,.249,age)
	var force:=smoothstep(.0,.088,age)*(1.-smoothstep(.213,.42,age))
	var use:=smoothstep(.0,.123,alt_age)*(1.-smoothstep(.264,.522,alt_age))
	var engage:=maxf(force,use)
	var anchor:=Vector3.ZERO
	var mount:=Basis.IDENTITY
	var aux:Vector3=weapon.Support
	var link:=Vector3.ZERO
	var rotor:=Vector3.ZERO
	var spin:=0.
	var cycle:=minf(.5,age)*TAU
	match weapon.key:
		"fa_rue":
			# Hold the carry bar between both hands and lift both contacts.
			anchor=Vector3(-.086,.276+.116*engage,.399+.077*engage)
			mount=Basis(Vector3.RIGHT,-.11-.52*force+.27*use)*Basis(Vector3.UP,1.44+.17*force)
			link=Vector3(0,.052*engage,-.024*engage)
			rotor=Vector3(0,.052*engage,.024*engage)
			aux=aux.lerp(Vector3(-.05,-.036,.221),use)
		"fa_ratchet":
			# Wind up beside the hip, sweep across, then return to a high guard.
			var sweep:=force*(swing*2.-1.)
			anchor=Vector3(-.168+.235*sweep,.078+.139*force+.102*use,.31+.104*engage)
			mount=Basis(Vector3.UP,.835+1.325*sweep-.72*use)*Basis(Vector3.RIGHT,-.717+.537*force+.814*use+.18*sweep)*Basis(Vector3.BACK,.095+1.17*force)
			link=Vector3.UP*(.034*engage)
			spin=cycle*force+use*2.5
			aux+=Vector3(.017,.0,.032*use)
		"fa_polaris":
			# Support the left rim and tap the moving target on the screen.
			anchor=Vector3(-.184,.188+.067*engage,.412+.01*engage)
			mount=Basis(Vector3.RIGHT,.835+.235*engage)*Basis(Vector3.UP,1.55-.088*engage)
			aux=aux.lerp(Vector3(.049+.034*sin(PI*force),.006+.031*use,.203-.065*use),engage)
			link=Vector3.UP*(.035*engage)
			spin=force*1.56+2.37*use
		"fa_echo":
			anchor=Vector3(-.092,.213+.07*engage,.336+.107*engage)
			mount=Basis(Vector3.UP,.927-.79*engage)*Basis(Vector3.RIGHT,-.22+.16*force-.38*use)*Basis(Vector3.BACK,.542-.31*force+.29*use)
			link=Vector3.BACK*(.024+.012*sin(55.*age))*engage
			spin=last_time*.56+force*2.82+use*3.5
			aux+=Vector3(-.07,.004,-.041)
	var lower:=maxf(actions.pickup,maxf(actions.heal,actions.eat))
	var tuck:=maxf(maxf(carry*.64,dodge),maxf(actions.stow,lower))
	anchor+=Vector3(.033*sin(phase)*run,-.048*run-.08*swap-.043*actions.hit,.054*run)
	anchor=anchor.lerp(Vector3(-.243,.081,.253),tuck)
	mount=mount.slerp(Basis(Vector3.UP,1.283)*Basis(Vector3.RIGHT,.38),tuck)
	var obj:=base*mount
	var grip:Vector3=actions.reach(base,belt,belt+chest*Vector3(-.171,.379,0),-1,belt+base*anchor)
	pieces.magazine.visible=true
	var axis:=obj*Basis(Vector3.RIGHT,spin)
	var axle:Vector3=grip+obj*(weapon.Magwell+rotor)
	pose("weapon",obj,grip)
	pose("bolt",obj,grip+obj*link)
	pose("magazine",axis,axle)
	hold(base,chest,belt,obj,grip,aux,axle,axis,0.,phase,run)

func hold(base:Basis,chest:Basis,belt:Vector3,gun:Basis,grip:Vector3,support:Vector3,magazine:Vector3,mag_rot:Basis,grasp:float,phase:float,run:float):
	var x:=base.x
	var f:=base.z
	var feed:String=weapon.feed
	for i in [-1,1]:
		var key:=str(i)
		var palm:=grip
		var socket:=belt+chest*Vector3(.171*i,.379,0)
		if i>0:
			var at:Vector3=grip+gun*support
			if actions.stow>0.: at=at.lerp(socket+base*Vector3(.11,-.465,.12),actions.stow)
			var mag_handle:=magazine+mag_rot*Vector3(.023,-.044,0.)
			if feed=="shell":mag_handle=magazine+gun*Vector3(.017,-.01,0.)
			if feed=="rocket":mag_handle=magazine-gun.z*.065
			palm=at.lerp(mag_handle,grasp)
			palm=actions.reach(base,belt,socket,1,palm)
		var hand:=gun
		var pole:Vector3=Vector3.DOWN+x*.75*i-f*.235
		if actions.free_hands>0.:
			var bare_target:Vector3=actions.bare_palm(base,socket,i,phase,weight,run,last_time)
			var mix:float=actions.free_hands*(1.-actions.toss)
			palm=palm.lerp(actions.reach(base,belt,socket,i,bare_target),mix)
			pole=pole.lerp(-f*.85+Vector3.DOWN*.95+x*.19*i,mix)
			var wrist:=base*Basis(Vector3.RIGHT,lerpf(1.26-.72*run,0.,actions.guard))*Basis(Vector3.BACK,.19*i)
			hand=hand.slerp(wrist,mix)
		limb(socket,palm,pole,.288,"arm"+key,"sleeve"+key,chest)
		pose("hand"+key,hand,palm)
	gun=tumble.basis*gun
	grip=tumble*grip
	var nose:Vector3=(grip+gun*weapon.Muzzle)*stature
	knife_tip=camera.unproject_position((grip+gun.z*.29)*stature)-foot
	muzzle=camera.unproject_position(nose)-foot
	var axis:Vector3=base.z if weapon.kind=="instrument" else gun.z
	bore=(camera.unproject_position(nose+axis)-foot-muzzle).normalized()
	port=camera.unproject_position((grip+gun*weapon.Ejection)*stature)-foot

