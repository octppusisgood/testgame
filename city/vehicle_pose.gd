extends SubViewport
## One transparent, reusable vehicle layer. Same mesh, camera, damage and ink
## as tools/bake_fleet.gd, but the yaw comes from the actual front axle.
const Fleet=preload("res://city/fleet.gd")
const MeshSource=preload("res://tools/vehicle_mesh.gd")
const PAD:=Vector2i(28,48)
const EXTENT:=Fleet.CELL+PAD*2
const SS:=2
var supersample:=SS
var passes:Array[SubViewport]=[]
var models:Array[MeshInstance3D]=[]
var cameras:Array[Camera3D]=[]
var model:=-1
var stage:=-1
var direction:=Vector2.ZERO
var grade:=0.
var travel:=Vector2.ZERO
var last_position:=Vector2.ZERO
var tracked:Dictionary={}
# Damage and repair can alternate in consecutive physics ticks. Reuse the
# immutable geometry. Transform, tires, suspension and damage shader stay
# per car. A bounded FIFO prevents a long tour from retaining a city of meshes.
static var built:Dictionary={}
static var cache_hits:=0
static var cache_misses:=0
static func hull(which:int,damage:int)->ArrayMesh:
	var id:=which*5+damage
	if built.has(id):
		cache_hits+=1
		return built[id]
	if built.size()>=14:built.erase(built.keys()[0])
	var mesh:=MeshSource.new().build(which,damage)
	built[id]=mesh
	cache_misses+=1
	return mesh

func _ready():
	transparent_bg=true
	disable_3d=true
	size=EXTENT*supersample
	render_target_update_mode=UPDATE_DISABLED
	for i in 2:
		var vp:=SubViewport.new()
		vp.size=size
		vp.own_world_3d=true
		vp.transparent_bg=true
		vp.render_target_update_mode=UPDATE_DISABLED
		add_child(vp)
		passes.append(vp)
		var camera:=Camera3D.new()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect=Camera3D.KEEP_WIDTH
		camera.near=.1
		camera.far=54.
		vp.add_child(camera)
		camera.current=true
		cameras.append(camera)
		var body:=MeshInstance3D.new()
		var shader:=ShaderMaterial.new()
		shader.shader=preload("res://tools/vehicle.gdshader")
		shader.set_shader_parameter("auxiliary",i==1)
		body.material_override=shader
		vp.add_child(body)
		models.append(body)
	var image:=TextureRect.new()
	image.texture=passes[0].get_texture()
	image.size=size
	var outline:=ShaderMaterial.new()
	outline.shader=preload("res://tools/fleet_ink.gdshader")
	outline.set_shader_parameter("normals",passes[1].get_texture())
	image.material=outline
	add_child(image)

func matches(car:Dictionary,level:int,slope:float)->bool:
	return model==car.model and stage==level and direction==car.dir and grade==slope and is_same(car,tracked) and (model>=20 or last_position==car.p)

func update_pose(car:Dictionary,level:int,slope:float):
	if matches(car,level,slope): return
	# Use resolved displacement after collisions. Throttle against a wall
	# produces no spin, reversing unwinds the same distance.
	if model!=car.model or not is_same(car,tracked):
		travel=Vector2.ZERO
		tracked=car
	elif model<20 and level<4 and last_position!=car.p:
		var stride:Vector2=(car.p-last_position)/Fleet.PPM[model]
		if stride.length()<1.5:
			var metres:=stride.dot((direction+car.dir).normalized())
			var turn:=direction.angle_to(car.dir)*float(Fleet.BEAM[model])*.5
			travel+=Vector2(metres+turn,metres-turn)
	last_position=car.p
	if model!=car.model or stage!=level:
		model=car.model
		stage=level
		var mesh:=hull(model,stage)
		var span:float=Fleet.SPAN[model]
		var offset:=span*(Fleet.FOOT.y-Fleet.CELL.y*.5)/Fleet.CELL.x
		var focus:=Vector3(0.,offset*Fleet.DEPTH,-offset*.5)
		for i in 2:
			cameras[i].size=span*EXTENT.x/Fleet.CELL.x
			cameras[i].position=focus+Vector3(0,10,20.*Fleet.DEPTH)
			cameras[i].look_at(focus)
			models[i].mesh=mesh
			var mat:=models[i].material_override as ShaderMaterial
			mat.set_shader_parameter("stage",float(stage))
			mat.set_shader_parameter("chassis",Vector3(Fleet.BODY[model]*.5,Fleet.BEAM[model]*.5,model))
	direction=car.dir
	grade=slope
	var pose:=Basis(Vector3.UP,-Fleet.yaw(direction))
	# In the rotated camera plane, ground X is (x + z) / sqrt(2).
	var rise:=-grade*.70710678/Fleet.DEPTH
	var terrain:=Basis(Vector3(1,rise,0),Vector3.UP,Vector3(0,rise,1))
	for i in 2:
		models[i].material_override.set_shader_parameter("travel",travel)
		models[i].basis=terrain*pose
		passes[i].render_target_update_mode=UPDATE_ONCE
	render_target_update_mode=UPDATE_ONCE

func draw_body(view,center:Vector2,scale_px:float,tint:Color):
	var origin:=center-(Fleet.FOOT+Vector2(PAD))*scale_px
	view.draw_texture_rect(get_texture(),Rect2(origin,Vector2(EXTENT)*scale_px),false,tint)

