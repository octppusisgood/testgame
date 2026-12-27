extends RefCounted
const INDEX="res://data/weapon_models.json"
static var data:Dictionary={}
static var cache:Dictionary={}
static var material:ShaderMaterial
const PARTS={"Body":"weapon","Action":"bolt","Magazine":"magazine"}
const SIGNS=["Grip","Support","Magwell","Muzzle","Ejection","Rail","Lower","Butt","Housing"]
const CLASSES=["pistol","smg","shotgun","rifle","sniper","lmg","rpg","instrument"]
const NAMES=["手枪","冲锋枪","霰弹枪","步枪","狙击枪","重机枪","火箭炮","专属器械"]
const LINE={"base":"标准型","coast":"海岸巡防","foundry":"熔铸工坊","forest":"林地猎手","prism":"星夜棱镜"}
static func catalog()->Dictionary:
	if data.is_empty(): data=JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	return data

static func keys()->Array:
	var out:=[]
	var all:=catalog()
	for kind in CLASSES:
		for id in all:
			if all[id].kind==kind: out.append(id)
	return out

static func style()->ShaderMaterial:
	if material==null:
		material=ShaderMaterial.new()
		material.shader=preload("res://hero/hardware.gdshader")
		var outline:=ShaderMaterial.new()
		outline.shader=preload("res://hero/hardware_edge.gdshader")
		material.next_pass=outline
	return material

static func get_model(key:String)->Dictionary:
	if cache.has(key):return cache[key]
	var rec:Dictionary=catalog()[key].duplicate()
	var path:="res://hero/guns/"+key+".glb"
	var root=load(path).instantiate()
	var bounds:=AABB()
	for part in PARTS:
		var node:MeshInstance3D=root.find_child(part,true,false)
		var t:Transform3D=node.transform
		var aabb:AABB=t*node.mesh.get_aabb()
		bounds=aabb if part=="Body" else bounds.merge(aabb)
		rec[PARTS[part]]=node.mesh
	for id in ["FactoryTop","FactoryRest"]:
		var extra:MeshInstance3D=root.find_child(id,true,false)
		rec[id]=extra.mesh if extra!=null else null
		if extra:bounds=bounds.merge(extra.mesh.get_aabb())
	for pin in SIGNS:
		rec[pin]=root.find_child(pin,true,false).position
	rec["bounds"]=bounds
	rec["key"]=key
	rec["family"]=CLASSES.find(rec.kind)
	root.free()
	cache[key]=rec
	return rec

static func bind_meshes(pieces:Dictionary,key:String)->Dictionary:
	var rec:=get_model(key)
	for part in PARTS.values():
		pieces[part].mesh=rec[part]
		pieces[part].material_override=style()
	for name in ["FactoryTop","FactoryRest"]:
		var node:MeshInstance3D=pieces.weapon.get_node_or_null(name)
		if not node:
			node=MeshInstance3D.new()
			node.name=name
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.material_override=style()
			pieces.weapon.add_child(node)
		node.mesh=rec[name]
		node.visible=node.mesh!=null
	return rec

