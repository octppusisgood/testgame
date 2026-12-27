extends RefCounted
## Each mesh is local to an existing skeletal socket. The atlas is shared
## between viewport instances. No outfit or inventory data is serialized here.
const MODEL = "res://hero/outfit.meshbin"
static var kit:Dictionary={}
var mounted:Dictionary={}
var current:Dictionary={}
var armor_active:=false
var updates:=0
var hair_free:Mesh
static var hair_tucked:={}

static func under_helmet(source:Mesh)->Mesh:
	# Tuck stray locks inside the helmet once. Leave the face, eyes, temples
	# and the separately animated ponytail exactly where they are.
	if hair_tucked.has(source):return hair_tucked[source]
	var surface:=source.surface_get_arrays(0)
	var vertices:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	var dyes:PackedColorArray=surface[Mesh.ARRAY_COLOR]
	for j in vertices.size():
		var p:=vertices[j]
		if p.y<=.012 or dyes[j].a8 not in [2,6]:continue
		var fit:=smoothstep(.03,.15,p.y)
		var side_fit:=smoothstep(.14,.174,absf(p.x)) * smoothstep(.012,.046,p.y)
		vertices[j]=p.lerp(p*Vector3(.85,.695,.78),maxf(fit,side_fit))
	surface[Mesh.ARRAY_VERTEX]=vertices
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	hair_tucked[source]=result
	return result

static func load_kit():
	if not kit.is_empty():return
	var file:=FileAccess.open(MODEL,FileAccess.READ)
	for n in file.get_32():
		var size_name:=file.get_32()
		var nv:=file.get_32()
		var ni:=file.get_32()
		var label:=file.get_buffer(size_name).get_string_from_utf8().split("@")
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		var colors:=PackedColorArray()
		colors.resize(nv)
		var pos:=file.get_buffer(nv*12).to_float32_array()
		var nor:=file.get_buffer(nv*12).to_float32_array()
		var col:=file.get_buffer(nv*4)
		var vertices:=PackedVector3Array()
		var normals:=PackedVector3Array()
		vertices.resize(nv)
		normals.resize(nv)
		for i in nv:
			var j:=i*3
			vertices[i]=Vector3(pos[j],pos[j+1],pos[j+2])
			normals[i]=Vector3(nor[j],nor[j+1],nor[j+2])
			j=i*4
			colors[i]=Color8(col[j],col[j+1],col[j+2],col[j+3])
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_COLOR]=colors
		arrays[Mesh.ARRAY_INDEX]=file.get_buffer(ni*4).to_int32_array()
		var piece:=ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		if not kit.has(label[0]):kit[label[0]]={}
		kit[label[0]][label[1]]=piece
	file.close()

func setup(rig):
	hair_free=rig.pieces.head.mesh
	load_kit()
	for id in kit:
		mounted[id]=[]
		for bone in kit[id]:
			var piece:=MeshInstance3D.new()
			piece.name="worn_"+id
			piece.mesh=kit[id][bone]
			piece.material_override=rig.pieces[bone].material_override
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.visible=false
			rig.pieces[bone].add_child(piece)
			mounted[id].append(piece)

func replace_skin(rig):
	hair_free=rig.pieces.head.mesh
	current={"refresh":"skin"}

func sync(rig,w):
	var field:Dictionary=w.s.field
	var worn:Dictionary=field.worn
	var protected_now:bool=field.armor>0
	if current==worn and protected_now==armor_active:return
	current=worn.duplicate()
	armor_active=protected_now
	updates+=1
	var ids:=current.values()
	var helmet:bool="helmet" in ids
	rig.pieces.head.mesh=under_helmet(hair_free) if helmet else hair_free
	rig.pieces.ribbon.visible=not helmet and rig.pieces.ribbon.mesh!=null
	rig.pieces.fieldpack.visible=rig.pieces.fieldpack.mesh!=null and not worn.has("back") and not "pack" in ids
	if armor_active:
		if not mounted.has(current.get("chest","")):ids.append("body_armor")
		ids.append("plate_badge")
	for id in mounted:
		var enabled:bool=id in ids
		for part in mounted[id]:
			part.visible=enabled

