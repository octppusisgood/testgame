extends SceneTree
const Keys=["boots","vest","helmet","mask","gloves","pack","heavy_vest","pads","belt","snowboots","watch","pendant"]
var w
var rig
var outfit
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<10:push_error(msg)
func sync():
	rig.update_character(w)
func equip(key:String):
	var index:int=w.cfg.index.items[key]
	expect(w.field.wear(index),key+" toggle")
	sync()
func verify(active:Array):
	expect(rig.pieces.ribbon.visible==("helmet" not in active),"ribbon clearance")
	expect((rig.pieces.head.mesh==outfit.hair_free)==("helmet" not in active),"hair state")
	for id in outfit.mounted:
		for m in outfit.mounted[id]:
			expect(m.visible==(id in active),id+" visibility")
			expect(m.mesh.get_surface_count()==1 and m.material_override!=null,id+" geometry")
			expect(rig.pieces.values().has(m.get_parent()),id+" bone")
func run():
	w=preload("res://world.gd").new()
	w.start(715,[0,1,2],[600,0,0,0])
	w.field.arm()
	w.s.field.armor=0
	rig=preload("res://hero/rig.gd").new()
	root.add_child(rig)
	outfit=rig.outfit
	sync()
	verify([])
	for id in Keys:
		expect(outfit.mounted.has(id),id+" socket")
		equip(id)
		verify([id])
		equip(id)
		verify([])
	w.s.field.armor=80
	sync()
	verify(["body_armor","plate_badge"])
	for id in Keys:equip(id)
	verify(["snowboots","heavy_vest","helmet","mask","gloves","pack","pads","belt","watch","pendant","plate_badge"])
	w.s.field.armor=0
	sync()
	verify(["snowboots","heavy_vest","helmet","mask","gloves","pack","pads","belt","watch","pendant"])
	var previous:int=outfit.updates
	for j in 8:
		w.s.face=TAU*j/8.
		w.s.time+=.1
		sync()
		for p in rig.poses.values():expect(p.is_finite(),"pose")
	expect(outfit.updates==previous,"no work on idle")
	print("OUTFIT54 checks=",checks," errors=",failures)
	quit(0 if failures==0 else 1)

