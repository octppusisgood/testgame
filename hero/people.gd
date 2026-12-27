extends SubViewport
## One camera for all visible people. Each occupied cell borrows the hero's
## bone layout, with local poses and shared immutable meshes/materials.
const Rack=preload("res://hero/armory.gd")
const SIDE:=4
var cell_size:=216
const SPAN:=3.15
const CENTER:=.68
var camera:=Camera3D.new()
var library:={}
var actors:=[]
var frame:=-1
var used:=0
var material:=ShaderMaterial.new()
var outline:=ShaderMaterial.new()
var sparse_pass:=false
func crowd_mode(active:bool):
	if active==sparse_pass:return
	sparse_pass=active
	material.next_pass=null if active else outline
	material.set_shader_parameter("rim_ink",active)

func _ready():
	size=Vector2i.ONE*cell_size*SIDE
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=UPDATE_DISABLED
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=SPAN*SIDE
	add_child(camera)
	camera.position=Vector3(0,8,13.856406)
	camera.look_at(Vector3.ZERO)
	camera.current=true
	material.shader=preload("res://hero/fiber.gdshader")
	outline.shader=preload("res://hero/edge.gdshader")
	material.next_pass=outline
	var file:=FileAccess.open("res://hero/people.meshbin",FileAccess.READ)
	if not file: return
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
		var pair:=key.split("@")
		var role:=int(pair[0])
		if not library.has(role): library[role]={}
		library[role][pair[1]]=mesh
	file.close()

class Actor:
	var bones:=Skeleton3D.new()
	var ids:={}
	var poses:={}
	var pieces:={}
	var role:=-1
	var weapon:={}
	var muzzle:=Vector3.ZERO
	var wound:=Vector3.ZERO

	func _init(source:Skeleton3D,mat:ShaderMaterial):
		for i in source.get_bone_count():
			var key:=source.get_bone_name(i)
			ids[key]=bones.add_bone(key)
			bones.set_bone_parent(i,source.get_bone_parent(i))
			var slot:=BoneAttachment3D.new()
			bones.add_child(slot)
			slot.bone_idx=i
			var part:=MeshInstance3D.new()
			slot.add_child(part)
			part.material_override=mat
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pieces[key]=part

	func pose(key:String,rot:Basis,p:Vector3):
		var id:int=ids[key]
		var parent:=bones.get_bone_parent(id)
		var tr:=Transform3D(rot,p)
		poses[id]=tr
		if parent>=0: tr=poses[parent].affine_inverse()*tr
		bones.set_bone_pose(id,tr)

	func limb(a:Vector3,b:Vector3,pole:Vector3,r:float,one:String,two:String,frame:Basis):
		var dir:=a.direction_to(b)
		var mid:Vector3=(a+b)*.5+pole.slide(dir).normalized()*sqrt(maxf(.00001,r*r-a.distance_squared_to(b)*.25))
		pose(one,Basis(Quaternion(frame*Vector3.DOWN,a.direction_to(mid)))*frame,a)
		pose(two,Basis(Quaternion(frame*Vector3.DOWN,mid.direction_to(b)))*frame,mid)

	func assign(id:int,meshes:Dictionary):
		if role==id: return
		role=id
		for key in meshes: pieces[key].mesh=meshes[key]

	func animate(yaw:float,t:float,phase:float,moving:bool,state:int,flinch:float,key:String,age:float,imprint:=0):
		var aiming:=state==5
		var armed:=key!="" and state in [0,5]
		if armed and key!=weapon.get("key",""):
			weapon=Rack.bind_meshes(pieces,key)
			if pieces.weapon.has_node("VoidForm"):preload("res://hero/void_form.gd").apply(pieces,weapon,0)
		if armed and weapon.get("phase",0)!=imprint:
			weapon=weapon.duplicate()
			weapon.phase=imprint
			preload("res://hero/void_form.gd").apply(pieces,weapon,imprint)
		for part in Rack.PARTS.values(): pieces[part].visible=armed
		var base:=Basis(Vector3.UP,yaw)
		var breath:=sin(t*3.9+role)*.018
		var travel:=1. if moving and state<3 else 0.
		var sway:=sin(phase)*travel
		var recoil:=clampf(1.-absf(age-.023)/.102,0.,1.) if aiming and age>=0. else 0.
		var slope:=.043+breath+travel*.12
		var altitude:=.973-.037*absf(sway)
		match state:
			1:
				slope-=flinch*.58
				altitude-=flinch*.09
			2:
				slope+=.36+.08*sway
				altitude-=.091
			3:
				slope=.79+breath*2.
				altitude=.476
			4:
				slope=-1.57
				altitude=.176
			5:
				slope=.148-.134*recoil
				altitude=.932
		var belt:=Vector3.UP*altitude
		var torso:=base*Basis(Vector3.RIGHT,slope)*Basis(Vector3.UP,.133*sway)
		pose("hip",torso if state==4 else base,belt)
		pose("chest",torso,belt)
		var neck:=belt+torso*Vector3(0,.681,.022)
		pose("head",torso*Basis(Vector3.RIGHT,(-slope*.62 if state<3 or aiming else .13)),neck)
		wound=belt+torso*Vector3(.087,.272,.045)
		var lift:=smoothstep(-.055,0.,age)*(1.-smoothstep(.19,.44,age)) if aiming else 0.
		var gun:=base*Basis(Vector3.RIGHT,.68*(1.-lift)-.153*recoil)
		var pistol:bool=armed and weapon.feed=="grip"
		var grip:=belt+base*Vector3(-.035 if pistol else -.075,.255+.141*lift,(.401 if pistol else .267)-.06*recoil)
		if armed:
			pose("weapon",gun,grip)
			pose("bolt",gun,grip-gun.z*recoil*.031)
			pieces.magazine.visible=weapon.feed!="shell"
			pose("magazine",gun,grip+gun*weapon.Magwell)
			muzzle=grip+gun*weapon.Muzzle
		for i in [-1,1]:
			var suffix:=str(i)
			var ix:=float(i)
			var ankle:=base*Vector3(.116*ix,.114+.161*maxf(sway*ix,0.),-.323*cos(phase)*travel*ix)
			var shoe:=base
			if state==3:
				ankle=base*Vector3(.158*ix,.108,.431 if i==1 else -.404)
			elif state==4:
				ankle=base*Vector3(.195*ix,.102,.889+.017*ix)
				shoe=torso
			elif aiming:ankle+=base.z*.211*ix
			limb(belt+base.x*.09*ix,ankle,base.z+base.x*.286*ix,.46,"thigh"+suffix,"leg"+suffix,base)
			pose("boot"+suffix,shoe,ankle)
			var shoulder:=belt+torso*Vector3((.194 if role in [0,2] else .214)*ix,.388,0)
			var hand:=shoulder+base*Vector3(.038*ix,-.521,.079+.24*cos(phase)*ix*travel)
			if armed:
				var support:Vector3=Vector3(.046,-.017,.009) if pistol else weapon.Support
				hand=grip if i==-1 else grip+gun*support
			elif state==1:
				hand+=base*Vector3(.184*ix,.244,.158)*flinch
			elif state==2 and i==1:
				hand=belt+torso*Vector3(-.041,.132,.193)
			elif state==3:
				hand=belt+base*Vector3(.197*ix,-.234,.504)
			elif state==4:
				hand=belt+base*Vector3(.394*ix,-.091,.061+.067*ix)
			limb(shoulder,hand,base*Vector3(.55*ix,-1.,-.84),.302,"arm"+suffix,"sleeve"+suffix,base)
			pose("hand"+suffix,gun if armed else torso,hand)

var occupants:Array=[]
var last_update:=-99
var redraw_people:=true
var needs_pose:=true
var cell:=-1
# Poses can be reused between simulation ticks. World positions, targeting
# and shot trails still use the current draw. Never reuse a stranger's cell.
func take(source:Skeleton3D,role:int,entity:Dictionary={},tick:=-1,state:=-1):

	var f:=Engine.get_process_frames()
	if f!=frame:
		frame=f
		redraw_people=not sparse_pass or tick<last_update or tick-last_update>=2
		if redraw_people:
			last_update=tick
			occupants.clear()
			if not sparse_pass:
				for person in actors:person.bones.visible=false
			else:
				for i in range(used,actors.size()):actors[i].bones.visible=false
		used=0
	needs_pose=true
	if not library.has(role):return null
	if not redraw_people:
		for j in occupants.size():
			var old:Array=occupants[j]
			if is_same(old[0],entity) and old[1]==state and actors[j].role==role:
				cell=j
				used+=1
				needs_pose=false
				return actors[j]
		# A new arrival or a state transition needs a fresh pose immediately.
		# Keep earlier cells untouched, append in a free slot and refresh next tick.
		last_update=tick-2
		cell=occupants.size()
	else:
		cell=used
	if cell>=SIDE*SIDE:return null
	occupants.append([entity,state])
	if cell>=actors.size():
		var actor:=Actor.new(source,material)
		actors.append(actor)
		add_child(actor.bones)
		var grid_cell:=Vector2(cell%SIDE,floori(float(cell)/SIDE))-Vector2.ONE*(SIDE-1)*.5
		actor.bones.position=(camera.basis.x*grid_cell.x-camera.basis.y*grid_cell.y)*SPAN-Vector3.UP*CENTER
	var person:Actor=actors[cell]
	person.bones.visible=true
	person.assign(role,library[role])
	used+=1
	render_target_update_mode=UPDATE_ONCE
	return person

static func project(pt:Vector3)->Vector2:
	return Vector2(pt.x,pt.z*.5-pt.y*.8660254)

func draw_cell(v,p:Vector2,scale_factor:float,tint:Color):
	var index:=cell
	var offset:=Vector2(index%SIDE,floori(float(index)/SIDE))*cell_size
	var foot:=Vector2(SPAN*.5,SPAN*.5+CENTER*.8660254)
	var dst:=Rect2(p-foot*scale_factor,Vector2.ONE*SPAN*scale_factor)
	v.draw_texture_rect_region(get_texture(),dst,Rect2(offset,Vector2.ONE*cell_size),tint)
