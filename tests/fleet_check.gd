extends SceneTree
## Run offline with Godot --headless --path . --script tests/fleet_check.gd
## Read the source PNGs directly, including their alpha channels. No GPU,
## editing, import cache or executable build is required.
const Fleet=preload("res://city/fleet.gd")
const MeshSource=preload("res://tools/vehicle_mesh.gd")
# Clockwise in screen space, starting at the right. Coordinates are ground axes.
const HEADINGS:=[Vector2(1,-1),Vector2(1,0),Vector2(1,1),Vector2(0,1),
	Vector2(-1,1),Vector2(-1,0),Vector2(-1,-1),Vector2(0,-1)]
var faults:=0
var n_cels:=0
var min_guard:=Fleet.CELL.y
var min_fit:=1.
var min_gap:=1.

func expect(ok:bool,msg:String):
	if not ok:
		faults+=1
		print("FLEET FAIL ",msg)

func _initialize():
	var config=JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json"))
	expect(config.cars.size()==22,"expected 22 vehicle definitions")
	for id in 22:
		check_vehicle(id)
	expect(n_cels==176,"missing cels")
	print("FLEET models=22 frames=%d guard=%dpx fit>=%.5f separation>=%.5f errors=%d"%[n_cels,min_guard,min_fit,min_gap,faults])
	quit(1 if faults else 0)

func check_vehicle(id:int):
	var sheet:=Image.new()
	var path:=Fleet.ATLAS%id
	if not FileAccess.file_exists(path):
		expect(false,"missing "+path)
		return
	var status:=sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	if status!=OK or sheet.is_empty() or sheet.get_size()!=Fleet.CELL*Vector2i(8,1):
		expect(false,"bad strip %02d"%id)
		return
	var data:Array[PackedByteArray]=[]
	var source=MeshSource.new()
	source.build(id)
	# Count each distinct model vertex only once, regardless of face count.
	var unique:Dictionary={}
	for p in source.verts: unique[p]=true
	var verts:=PackedVector3Array(unique.keys())
	if verts.size()<=40:
		expect(false,"empty mesh %02d"%id)
		return
	var textures:Array[Image]=[]
	for f in 8:
		var label="%02d/%d"%[id,f]
		var dir:Vector2=HEADINGS[f].normalized()
		for angle in [-.391,0.,.391]:
			var d=dir.rotated(angle)
			var screen=Vector2(d.x-d.y,(d.x+d.y)*.5).normalized()
			expect(Fleet.frame(d)==f,label+" heading")
			var nose=Fleet.project(id,d,Vector3.RIGHT).normalized()
			expect(nose.dot(screen)>.99999,label+" forward projection")
		var expected=Rect2i(Vector2i(f*Fleet.CELL.x,0),Fleet.CELL)
		expect(Fleet.region(id,dir)==Rect2(expected),label+" source rectangle")
		var cell=sheet.get_region(expected)
		var used=cell.get_used_rect()
		var guard=mini(mini(used.position.x,used.position.y),mini(Fleet.CELL.x-used.end.x,Fleet.CELL.y-used.end.y))
		min_guard=mini(min_guard,guard)
		expect(cell.detect_alpha()!=Image.ALPHA_NONE and used.size.x>=63 and used.size.y>=60 and guard>=3,label+" coverage "+str(used))
		var pixels=cell.get_data()
		expect(not data.has(pixels),label+" duplicate pixel data")
		data.append(pixels)
		textures.append(cell)
		n_cels+=1
	for f in 8:
		check_alignment(id,f,verts,textures)

func check_alignment(id:int,f:int,verts:PackedVector3Array,textures:Array[Image]):
	# Reproject the mesh from the independent world-space heading. For each
	# azimuth, the intended cell must fit better than ANY other silhouette,
	# including the opposite end of a truck or a helicopter.
	var d:Vector2=HEADINGS[f].normalized()
	var along=Vector2(d.x-d.y,d.x+d.y).normalized()
	var across=Vector2(-along.y,along.x)
	var px:float=Fleet.CELL.x/Fleet.SPAN[id]
	var probes:=PackedVector2Array()
	for v in verts:
		var ground=along*v.x+across*v.z
		var q=Fleet.FOOT+Vector2(ground.x,ground.y*.5-sqrt(.75)*v.y)*px
		if q.x>=0. and q.y>=0. and q.x<Fleet.CELL.x and q.y<Fleet.CELL.y: probes.append(q.floor())
	expect(probes.size()==verts.size(),"unframed mesh %02d/%d"%[id,f])
	if probes.is_empty(): return
	var scores:=PackedInt32Array()
	for image in textures:
		var inside:=0
		for pos in probes:
			if image.get_pixelv(Vector2i(pos)).a>.3: inside+=1
		scores.append(inside)
	var correct=scores[f]
	scores[f]=-1
	var fit=correct/float(probes.size())
	var alternate=-1
	for score in scores: alternate=maxi(alternate,score)
	var gap=(correct-alternate)/float(probes.size())
	min_fit=minf(min_fit,fit)
	min_gap=minf(min_gap,gap)
	expect(fit>=.985 and gap>0.,"misaligned %02d/%d fit=%.5f gap=%.5f"%[id,f,fit,gap])
