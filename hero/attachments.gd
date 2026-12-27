extends RefCounted
## Runtime parts for the character and the magnified equipment preview.
## The GLB library is immutable. Only changed loadouts touch scene nodes.
const Rack=preload("res://hero/armory.gd")
const MUZZLE={"suppressor":41.,"brake":18.,"shroud":26.,"compensator":19.,"blastcone":22.}
const FEED={"drum":"drum","shortmag":"mag","boxmag":"belt","fastmag":"mag"}
const SCALE=.0035
static var meshes:Dictionary={}
var pool:Dictionary={}
var key:=""
var flags:Array=[]
var scope:=-1
var index:=-1
var phase:=-1

static func load_models():
	if not meshes.is_empty():return
	var scene:Node=load("res://hero/parts54.glb").instantiate()
	for child in scene.find_children("*","MeshInstance3D",true,false):
		meshes[str(child.name)]=child.mesh
	scene.free()

func setup(_rig):
	load_models()

func put(parent:Node,slot:String,id:String,at:Vector3,size:Vector3):
	if not meshes.has(id):return
	if not pool.has(slot):
		var mesh:=MeshInstance3D.new()
		mesh.name="Accessory_"+slot
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override=Rack.style()
		parent.add_child(mesh)
		pool[slot]=mesh
	var item:MeshInstance3D=pool[slot]
	item.mesh=meshes[id]
	item.position=at
	item.scale=size
	item.visible=true

func sync(rig,w):
	var d:Dictionary=w.s.field
	var i:int=d.weapon
	var sight:int=d.scopes[i]
	if index==i and key==rig.weapon.key and scope==sight and flags==d.mods[i] and phase==w.field.phase(i):return
	key=rig.weapon.key
	index=i
	flags=d.mods[i].duplicate()
	scope=sight
	rig.weapon=apply(rig.pieces,Rack.get_model(key),w,i)

func apply(parts:Dictionary,source:Dictionary,w,i:int,override_phase:=-1)->Dictionary:
	load_models()
	phase=override_phase if override_phase>=0 else (w.field.phase(i) if i>=0 and w!=null else 0)
	preload("res://hero/void_form.gd").apply(parts,source,phase if w==null or i<0 or w.cfg.guns[i].art not in [6,8] else 0)
	for item in pool.values():item.visible=false
	var rec:=source.duplicate()
	var body:MeshInstance3D=parts.weapon
	var mag:MeshInstance3D=parts.magazine
	mag.mesh=source.magazine
	mag.transform=Transform3D.IDENTITY
	var top:MeshInstance3D=body.get_node("FactoryTop")
	var rest:MeshInstance3D=body.get_node("FactoryRest")
	top.visible=top.mesh!=null
	rest.visible=rest.mesh!=null
	if w==null or i<0 or not w.field.is_firearm(i):return rec
	var d:Dictionary=w.s.field
	var ids:Dictionary={}
	for j in w.field.installed(i):ids[w.cfg.mods[j].id]=true
	var optic:String=w.cfg.scopes[d.scopes[i]].id
	var small:bool=rec.family==0
	var factor:float=[.66,.88,1.05,1.,1.07,1.07][rec.family]
	var scale:=Vector3.ONE*factor
	if optic!="none":
		var optic_key:="opt_"+optic
		if not meshes.has(optic_key):optic_key="opt_field"
		top.visible=false
		# A pistol bridge sits on the slide rather than the rifle rail.
		var rail:Vector3=rec.Rail
		if small and rec.series!="prism":rail.y-=.009
		if rec.family==1 and rec.series in ["foundry","prism","forest"]:rail.y-=.006
		put(body,"sight",optic_key,rail,scale)
	for id in MUZZLE:
		if not ids.has(id):continue
		put(body,"suppressor" if id=="suppressor" else "muzzle",id,rec.Muzzle,scale)
		rec.Muzzle.z+=MUZZLE[id]*SCALE*factor
	for id in FEED:
		if not ids.has(id):continue
		mag.mesh=meshes[id]
		mag.scale=scale
		rec.feed=FEED[id]
		if small:rec.Magwell+=Vector3(0,-.021,-.004)
		break
	if ids.has("mag"):
		if rec.feed=="shell":
			# Keep the travelling shell free. Add a fixed lower tube reservoir.
			put(body,"reservoir","mag",rec.Lower+Vector3(0,.016,.121),Vector3(1.,1.,1.65))
		else:
			var bounds:=mag.mesh.get_aabb()
			var at:=bounds.get_center()
			at.y=bounds.position.y+.004
			put(mag,"extension","mag",at,Vector3.ONE*clampf(bounds.size.x/.043,.75,1.4))
			mag.scale.y*=1.12
	for id in ["grip","bipod"]:
		if not ids.has(id):continue
		rest.visible=false
		var mount:Vector3=rec.Lower
		if rec.family==1:mount.y+=.006
		put(body,"under",id,mount,scale)
		if id=="grip":rec.Support=mount+Vector3(0,-.042,-.006)*factor
	for id in ["stock","pad"]:
		if not ids.has(id):continue
		put(body,"butt",id,rec.Butt,scale)
	if ids.has("laser"):
		var rail_z:float=rec.Lower.z
		if rec.family==5 and rec.series=="foundry":rail_z+=.037
		put(body,"side","laser",Vector3(0,rec.Muzzle.y,rail_z),scale)
	if ids.has("power"):
		put(body,"power","power",rec.Housing,scale)
	for id in ["regulator","cooler","coil"]:
		if not ids.has(id):continue
		put(body,"receiver",id,rec.Housing+Vector3(0,0,0. if small else .069*factor),scale)
	return rec

func combined_bounds(rec:Dictionary,parts:Dictionary)->AABB:
	var result:AABB=parts.weapon.mesh.get_aabb().merge(parts.bolt.mesh.get_aabb())
	for n in parts.weapon.get_children():
		if n.visible and n.mesh!=null:result=result.merge(n.transform*n.mesh.get_aabb())
	if rec.feed!="shell":
		var mount:Transform3D=parts.magazine.transform
		mount.origin=rec.Magwell
		result=result.merge(mount*parts.magazine.mesh.get_aabb())
		for n in parts.magazine.get_children():
			if n.visible:result=result.merge(mount*n.transform*n.mesh.get_aabb())
	return result

