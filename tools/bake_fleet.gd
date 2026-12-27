extends SceneTree
## Rebuild the eight cels of each fleet member from the original mesh.
## Godot --path . --script tools/bake_fleet.gd   (optional -- 3 5 7)
const Build=preload("res://tools/vehicle_mesh.gd")
const Fleet=preload("res://city/fleet.gd")
const SS=2
var camera:Camera3D
var color_pass:SubViewport
var edge_pass:SubViewport
var model:MeshInstance3D
var mat:ShaderMaterial
var ink:ShaderMaterial
var output:SubViewport
var mirror:MeshInstance3D
var cam2:Camera3D
var faults=0

func _initialize(): call_deferred("bake")

func make_vp()->SubViewport:
	var vp=SubViewport.new()
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.size=Fleet.CELL*SS
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(vp)
	return vp

func setup(vp:SubViewport,mesh:MeshInstance3D,cam:Camera3D,normal:bool):
	var m=ShaderMaterial.new()
	m.shader=preload("res://tools/vehicle.gdshader")
	m.set_shader_parameter("auxiliary",normal)
	vp.add_child(mesh)
	mesh.material_override=m
	vp.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.current=true
	cam.near=.1
	cam.far=54.
	if normal: ink=m
	else: mat=m

func bake():
	color_pass=make_vp()
	camera=Camera3D.new()
	model=MeshInstance3D.new()
	setup(color_pass,model,camera,false)
	edge_pass=make_vp()
	cam2=Camera3D.new()
	mirror=MeshInstance3D.new()
	setup(edge_pass,mirror,cam2,true)
	output=make_vp()
	output.disable_3d=true
	var sprite=TextureRect.new()
	sprite.texture=color_pass.get_texture()
	sprite.size=output.size
	var post=ShaderMaterial.new()
	post.shader=preload("res://tools/fleet_ink.gdshader")
	post.set_shader_parameter("normals",edge_pass.get_texture())
	sprite.material=post
	output.add_child(sprite)
	var ids=range(22)
	var args=Array(OS.get_cmdline_user_args())
	var damaged=args.has("--wear")
	args.erase("--wear")
	if args.size()>0: ids=Array(args).map(func(arg): return int(arg))
	var manifest={}
	if damaged:
		DirAccess.make_dir_recursive_absolute("res://sprites/wear")
		if FileAccess.file_exists("res://data/wear.json"):
			manifest=JSON.parse_string(FileAccess.get_file_as_string("res://data/wear.json"))
	for id in ids:
		var span:float=Fleet.SPAN[id]
		var offset=span*(Fleet.FOOT.y-Fleet.CELL.y*.5)/Fleet.CELL.x
		for cam in [camera,cam2]:
			cam.size=span
			var look=Vector3(0,offset*Fleet.DEPTH,-offset*.5)
			cam.position=look+Vector3(0,10,20.*Fleet.DEPTH)
			cam.look_at(look)
		for level in (range(1,5) if damaged else [0]):
			model.mesh=Build.new().build(id,level)
			mirror.mesh=model.mesh
			for material in [mat,ink]:
				material.set_shader_parameter("stage",float(level))
				material.set_shader_parameter("chassis",Vector3(Fleet.BODY[id]*.5,Fleet.BEAM[id]*.5,id))
			await bake_stage(id,level,manifest)
	if damaged and faults==0:
		var file=FileAccess.open("res://data/wear.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(manifest))
		file.close()
	print("FLEET ",ids.size()*(32 if damaged else 8)," CELLS ",faults," FAULTS")
	quit(1 if faults>0 else 0)

func bake_stage(id,level,manifest):
		var sheet=Image.create_empty(Fleet.CELL.x*8,Fleet.CELL.y,false,Image.FORMAT_RGBA8)
		var cuts=[]
		var width=0
		var height=0
		var min_border=999
		for i in 8:
			model.rotation.y=-i*PI*.25
			mirror.rotation.y=model.rotation.y
			for f in (4 if i==0 else 2): await RenderingServer.frame_post_draw
			var cell=output.get_texture().get_image()
			cell.convert(Image.FORMAT_RGBA8)
			cell.resize(Fleet.CELL.x,Fleet.CELL.y,Image.INTERPOLATE_LANCZOS)
			var r=cell.get_used_rect()
			var inset=min(min(r.position.x,r.position.y),min(Fleet.CELL.x-r.end.x,Fleet.CELL.y-r.end.y))
			if inset<3 or r.size.x<63:
				print("BAD_CELL ",id," ",i," ",r)
				faults+=1
			min_border=mini(min_border,inset)
			var cut=r.grow(5).intersection(Rect2i(Vector2i.ZERO,Fleet.CELL))
			cuts.append(cut)
			width+=cut.size.x
			height=maxi(height,cut.size.y)
			sheet.blit_rect(cell,Rect2i(Vector2i.ZERO,Fleet.CELL),Vector2i(i*Fleet.CELL.x,0))
		var path=Fleet.ATLAS%id
		if level>0:
			var compact=Image.create_empty(width,height,false,Image.FORMAT_RGBA8)
			var at=0
			var rects=[]
			for i in 8:
				var r:Rect2i=cuts[i]
				rects.append([at,r.position.x,r.position.y,r.size.x,r.size.y])
				r.position.x+=i*Fleet.CELL.x
				compact.blit_rect(sheet,r,Vector2i(at,0))
				at+=r.size.x
			sheet=compact
			path="res://sprites/wear/%02d_%d.png"%[id,level]
			manifest[path]=rects
		if sheet.save_png(path)!=OK: faults+=1
		print("BAKED ",id," guard=",min_border," ",path)
