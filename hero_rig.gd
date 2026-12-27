extends SubViewport
## One transparent orthographic render target. Skeleton poses are absolute in
## character space. Rigid parts follow named bones and can be replaced independently.
var bones:=Skeleton3D.new()
var camera:=Camera3D.new()
var sockets:={}
var ids:={}
var poses:={}
var palette:={}
var outline:=ShaderMaterial.new()
var shader:=Shader.new()
var muzzle:=Vector2.ZERO
var foot:=Vector2.ZERO
var joint_count:=0
var sphere:=SphereMesh.new()
var cube:=BoxMesh.new()
const INK="101523"
const HAIR="20243c"
const BLUE="343b59"
const CLOTH="ffba15"
const DARK="161a28"
const SKIN="ffca98"
const RED="d93232"

func _ready():
	size=Vector2i(384,384)
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=SubViewport.UPDATE_ALWAYS
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=3.28
	add_child(camera)
	camera.position=Vector3(0,4.89,6.9282)
	camera.look_at(Vector3(0,.89,0))
	camera.current=true
	add_child(bones)
	foot=camera.unproject_position(Vector3.ZERO)
	shader.code="""shader_type spatial;
render_mode unshaded;
uniform vec4 tint:source_color;
void fragment(){
	float l = dot(NORMAL, normalize(vec3(0.48,0.76,0.40)));
	vec3 color=tint.rgb;
	vec3 shade=mix(vec3(0.44,0.37,0.51),vec3(0.85,0.78,0.74),step(0.03,l));
	shade=mix(shade,vec3(1.13,1.08,0.99),step(.48,l));
	if (tint.r>.9 && tint.b>.2) { shade=max(shade,vec3(.82)); }
	ALBEDO=color*shade + vec3(.17,.096,.02)*step(.87,l);
}"""
	outline.shader=Shader.new()
	outline.shader.code="""shader_type spatial;
render_mode unshaded,cull_front;
void vertex(){VERTEX+=NORMAL*0.027;}
void fragment(){ ALBEDO=vec3(.003,.004,.011); }"""
	sphere.radial_segments=16
	sphere.rings=9
	sphere.height=1.0
	sphere.radius=.5
	build()
	animate(0,Vector2.ZERO,0,0,0,0,0,0)

func joint(key:String,parent:String=""):
	bones.add_bone(key)
	ids[key]=joint_count
	if not parent.is_empty(): bones.set_bone_parent(joint_count,ids[parent])
	var a:=BoneAttachment3D.new()
	bones.add_child(a)
	a.bone_idx=joint_count
	sockets[key]=a
	joint_count+=1

func shape(id:String,xyz:Vector3,d:Vector3,hex:String,box:=false,rot:=Vector3.ZERO,edge:=true):
	var key=hex+str(edge)
	if not palette.has(key):
		var mat=ShaderMaterial.new()
		mat.shader=shader
		mat.set_shader_parameter("tint",Color(hex))
		if edge: mat.next_pass=outline
		palette[key]=mat
	var mesh=MeshInstance3D.new()
	mesh.mesh=cube if box else sphere
	mesh.material_override=palette[key]
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sockets[id].add_child(mesh)
	mesh.position=xyz
	mesh.rotation=rot
	mesh.scale=d
	return mesh

func build():
	joint("hip")
	joint("chest","hip")
	joint("head","chest")
	joint("tail","head")
	joint("weapon","chest")
	shape("hip",Vector3.ZERO,Vector3(.43,.26,.32),BLUE)
	shape("hip",Vector3(0,.082,0),Vector3(.43,.083,.33),DARK)
	shape("hip",Vector3(0,.086,.17),Vector3(.1,.065,.025),"a79168",true)
	shape("chest",Vector3(0,.25,0),Vector3(.45,.55,.334),CLOTH)
	shape("chest",Vector3(0,.375,0),Vector3(.52,.28,.34),CLOTH)
	shape("chest",Vector3(0,.385,-.134),Vector3(.51,.248,.245),"db840a")
	shape("chest",Vector3(0,.361,.155),Vector3(.17,.29,.064),INK)
	shape("chest",Vector3(0,.51,0),Vector3(.17,.18,.16),SKIN)
	shape("head",Vector3(0,-.025,.049),Vector3(.391,.431,.388),SKIN)
	shape("head",Vector3(0,.054,-.03),Vector3(.423,.412,.384),HAIR)
	shape("head",Vector3(0,.139,.096),Vector3(.375,.172,.185),HAIR,false,Vector3(0,0,-.2))
	shape("head",Vector3(0,-.143,.207),Vector3(.059,.009,.009),"823c37",false,Vector3.ZERO,false)
	shape("head",Vector3(0,-.086,.236),Vector3(.036,.034,.042),SKIN,false,Vector3.ZERO,false)
	shape("chest",Vector3(0,.267,-.154),Vector3(.34,.074,.04),"e6950a")
	shape("chest",Vector3(0,.26,-.175),Vector3(.13,.105,.022),INK,true)
	shape("chest",Vector3(0,.26,-.189),Vector3(.07,.026,.012),"ffde60",true)
	shape("head",Vector3(0,.17,-.197),Vector3(.185,.177,.164),RED)
	shape("tail",Vector3(0,-.07,-.148),Vector3(.231,.26,.426),HAIR,false,Vector3(-.6,0,0))
	shape("tail",Vector3(0,-.285,-.30),Vector3(.237,.60,.247),HAIR,false,Vector3(.40,0,.18))
	shape("tail",Vector3(.04,-.49,-.43),Vector3(.103,.28,.121),HAIR,false,Vector3(.76,0,.32))
	for side in [-1,1]:
		var k=str(side)
		var f=float(side)
		shape("head",Vector3(.174*f,.034,.06),Vector3(.068,.292,.095),HAIR,false,Vector3(-.15,0,.21*f))
		shape("head",Vector3(.058*f,.103,.182),Vector3(.107,.221,.091),HAIR,false,Vector3(-.24,0,-.52*f))
		shape("head",Vector3(.073*f,-.042,.226),Vector3(.086,.062,.022),"fff9ea",false,Vector3(0,.39*f,.12*f),false)
		shape("head",Vector3(.07*f,-.039,.238),Vector3(.045,.059,.012),"321e28",false,Vector3(0,.36*f,0),false)
		shape("head",Vector3(.07*f,-.024,.246),Vector3(.015,.015,.01),"ffffff",false,Vector3.ZERO,false)
		shape("head",Vector3(.076*f,-.018,.23),Vector3(.113,.018,.019),INK,false,Vector3(0,.39*f,.19*f),false)
		shape("head",Vector3(.083*f,.016,.221),Vector3(.085,.013,.014),INK,false,Vector3(0,.39*f,.28*f),false)
		shape("tail",Vector3(.125*f,-.043,-.042),Vector3(.055,.265,.069),RED,false,Vector3(.47,0,.77*f))
		shape("hip",Vector3(.215*f,.024,.034),Vector3(.096,.16,.16),"544235",true)
		shape("chest",Vector3(.137*f,.212,.043),Vector3(.205,.381,.289),CLOTH)
		shape("chest",Vector3(.107*f,.339,.156),Vector3(.055,.285,.057),"fcd554",true,Vector3(0,0,-.19*f))
		joint("thigh"+k,"hip")
		joint("leg"+k,"thigh"+k)
		joint("boot"+k,"leg"+k)
		joint("arm"+k,"chest")
		joint("sleeve"+k,"arm"+k)
		joint("hand"+k,"sleeve"+k)
		shape("thigh"+k,Vector3(0,-.205,0),Vector3(.216,.546,.239),BLUE)
		shape("thigh"+k,Vector3(.079*f,-.21,0),Vector3(.092,.166,.19),"2b3245",true)
		shape("leg"+k,Vector3(0,-.176,0),Vector3(.164,.48,.176),"262d44")
		shape("leg"+k,Vector3(0,-.012,.055),Vector3(.174,.168,.126),DARK)
		shape("leg"+k,Vector3(0,-.327,0),Vector3(.178,.25,.189),"352e30")
		shape("boot"+k,Vector3(0,-.039,.062),Vector3(.183,.164,.326),"392f2b")
		shape("boot"+k,Vector3(0,-.095,.055),Vector3(.183,.065,.314),INK)
		shape("arm"+k,Vector3(0,-.147,0),Vector3(.201,.39,.213),CLOTH)
		shape("arm"+k,Vector3(.087*f,-.119,0),Vector3(.032,.097,.107),INK,true)
		shape("sleeve"+k,Vector3(0,-.12,0),Vector3(.174,.33,.196),CLOTH)
		shape("hand"+k,Vector3.ZERO,Vector3(.129,.146,.138),DARK)
	shape("weapon",Vector3(0,.04,.146),Vector3(.092,.129,.449),DARK,true)
	shape("weapon",Vector3(0,.084,.148),Vector3(.096,.037,.457),"475167",true)
	shape("weapon",Vector3(0,.045,.424),Vector3(.057,.065,.139),INK,true)
	shape("weapon",Vector3(0,-.11,.16),Vector3(.062,.244,.076),INK,true,Vector3(.13,0,0))
	shape("weapon",Vector3(0,.048,.463),Vector3(.075,.076,.059),"424959",true)
	shape("weapon",Vector3(0,.142,.042),Vector3(.067,.082,.087),"323848",true)
	shape("weapon",Vector3(0,.142,.09),Vector3(.034,.035,.008),"54ece0",true,Vector3.ZERO,false)
	shape("weapon",Vector3(0,.123,.26),Vector3(.04,.055,.07),INK,true)
	shape("weapon",Vector3(0,.024,-.156),Vector3(.067,.067,.18),INK,true)

func pose(key:String,base:Basis,origin:Vector3):
	var id:int=ids[key]
	var p=bones.get_bone_parent(id)
	var current=Transform3D(base,origin)
	poses[id]=current
	if p>=0: current=poses[p].affine_inverse()*current
	bones.set_bone_pose(id,current)

# Two equal-length bones with stable knee / elbow pole vectors.
func limb(a:Vector3,b:Vector3,pole:Vector3,r:float,one:String,two:String):
	var dir:=a.direction_to(b)
	var mid:Vector3=(a+b)*.5+(pole-dir*pole.dot(dir)).normalized()*sqrt(maxf(0,r*r-a.distance_squared_to(b)*.25))
	pose(one,Basis(Quaternion(Vector3.DOWN,a.direction_to(mid))),a)
	pose(two,Basis(Quaternion(Vector3.DOWN,mid.direction_to(b))),mid)

func animate(face:float,movement:Vector2,phase:float,duck:float,leap:float,recoil:float,reload_amount:float,pitch:float):
	var axis=Vector3(sin(face),0,cos(face))
	var right=Vector3(cos(face),0,-sin(face))
	var walk=Vector3(movement.x,0,movement.y)
	var speed=walk.length()
	var forward=walk.normalized()
	var base=Basis(Vector3.UP,face)
	var lower=Basis(Vector3.UP,face+clampf(walk.dot(right)*.46,-.50,.50))
	var hip=Vector3(0,.958-duck*.284-absf(cos(phase))*speed*.065-leap*.13,0)
	var slope=duck*.31+speed*.17+.035
	var chest=base*Basis(Vector3.RIGHT,slope)
	var head=hip+chest*Vector3(0,.701,.028)
	var gun=base*Basis(Vector3.RIGHT,pitch+reload_amount*.93-recoil*.091)
	var handle=hip+axis*(.30+.13*slope-recoil*.06)+Vector3.UP*(.342-.052*slope-reload_amount*.056)-right*.078
	var cuff=handle+gun*Vector3(.035,0,.259)
	pose("hip",lower,hip)
	pose("chest",chest,hip)
	pose("head",base*Basis(Vector3.RIGHT,pitch*.53-.13),head)
	pose("tail",base*Basis(Vector3.RIGHT,-speed*.55-leap*.56+sin(phase)*speed*.11)*Basis(Vector3.FORWARD,sin(phase)*.19),head+base*Vector3(0,.16,-.215))
	pose("weapon",gun,handle)
	for i in [-1,1]:
		var k=str(i)
		var t=phase if i==1 else phase+PI
		var ankle=Vector3(0,.122,0)+lower*Vector3(.157*i,0,.066*i)
		ankle+=forward*(-cos(t)*speed*.375)+Vector3.UP*(maxf(0,sin(t))*.31*speed)
		ankle+=leap*(axis*(i*.15-.16)+Vector3.UP*(.395+.077*i))
		limb(hip+lower*Vector3(.115*i,0,0),ankle,axis+right*.18*i,.439,"thigh"+k,"leg"+k)
		pose("boot"+k,lower*Basis(Vector3.RIGHT,maxf(0,sin(t))*.27*speed),ankle)
		var palm=handle if i<0 else cuff
		limb(hip+chest*Vector3(.21*i,.374,0),palm,Vector3.DOWN+right*i*.85,.298,"arm"+k,"sleeve"+k)
		pose("hand"+k,gun,palm)
	muzzle=camera.unproject_position(handle+gun*Vector3(0,.044,.493))-foot
