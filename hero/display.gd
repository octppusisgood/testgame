extends SubViewport
const Rack=preload("res://hero/armory.gd")
var mounts=preload("res://hero/attachments.gd").new()
var pivot:=Node3D.new()
var parts:={}
var camera:=Camera3D.new()
var info:Dictionary={}
var yaw:=1.28
var tilt:=.195
var zoom:=1.
var turn:=false
var props:={}
var last_id:=""
var last_scope:=""
var last_mods:Array=[]
func _ready():
	size=Vector2i(1740,748)
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=UPDATE_DISABLED
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.position=Vector3(0,0,4)
	camera.current=true
	add_child(camera)
	add_child(pivot)
	for name_key in Rack.PARTS.values():
		var mesh:=MeshInstance3D.new()
		pivot.add_child(mesh)
		parts[name_key]=mesh
	for id in ["blade","grenade","meal","kit"]:
		var prop:=Node3D.new()
		pivot.add_child(prop)
		props[id]=prop
		prop.visible=false
	preload("res://hero/actions.gd").build_props(props)

func show_weapon(w,i:int,override_phase:=-1)->bool:
	if i<0 or i>=w.cfg.guns.size():return false
	var spec:Dictionary=w.cfg.guns[i]
	var n:int=w.field.phase(i) if override_phase<0 else override_phase
	var scope:String=w.cfg.scopes[w.s.field.scopes[i]].id
	if mounts.phase!=n or last_id!=spec.key or last_scope!=scope or last_mods!=w.s.field.mods[i]:
		select(spec.key,w,n)
	return true
func select(id:String,w=null,n:=-1):
	var i:int=w.cfg.index.weapons.get(id,-1) if w!=null else -1
	last_id=id
	last_scope=w.cfg.scopes[w.s.field.scopes[i]].id if i>=0 else ""
	last_mods=w.s.field.mods[i].duplicate() if i>=0 else []
	for obj in props.values():obj.visible=false
	for obj in parts.values():obj.visible=true
	if i>=0 and w.cfg.guns[i].art in [6,8]:
		for obj in parts.values():obj.visible=false
		var bomb:bool=w.cfg.guns[i].art==6
		var prop:Node3D=props.grenade if bomb else props.blade
		prop.visible=true
		mounts.phase=w.field.phase(i) if n<0 else n
		preload("res://hero/void_form.gd").grow(prop,{"key":"grenade" if bomb else "melee"},mounts.phase)
		var bounds:=AABB()
		for child in prop.get_children():
			if child.visible:
				var box:AABB=child.transform*child.mesh.get_aabb()
				bounds=bounds.merge(box) if bounds.has_volume() else box
		prop.position=-bounds.get_center()
		info={"bounds":bounds,"key":id}
		refresh()
		return
	if not Rack.catalog().has(id):
		if i<0:return
		var art:int=w.cfg.guns[i].art
		if art<0 or art>5 and art!=7:return
		id="rpg" if art==7 else Rack.CLASSES[art]
	info=Rack.bind_meshes(parts,id)
	info=mounts.apply(parts,info,w,i,n)
	info.bounds=mounts.combined_bounds(info,parts)
	var p:Vector3=info.bounds.get_center()
	for part in parts:
		parts[part].position=-p
	parts.magazine.position+=info.Magwell
	parts.magazine.visible=info.feed!="shell"
	refresh()
func refresh():
	if info.is_empty():return
	pivot.basis=Basis(Vector3.RIGHT,tilt)*Basis(Vector3.UP,yaw)
	var extent:Vector3=info.bounds.size
	camera.size=maxf(extent.z*1.14,extent.y*size.aspect()*1.26)/zoom
	render_target_update_mode=UPDATE_ONCE
func spin(dt:float):
	if turn:
		yaw+=dt*.7
		refresh()

