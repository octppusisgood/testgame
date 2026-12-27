extends SceneTree
## Run with --headless --script res://tests/humans55.gd, isolated from profiles.
const People=preload("res://hero/people.gd")
const Hero=preload("res://hero/rig.gd")
var failures:=0

func _initialize():
	call_deferred("check")

func expect(ok:bool,label:String):
	if not ok:
		failures+=1
		printerr("NPC_FAILED ",label)

func check():
	var hero:=Hero.new()
	root.add_child(hero)
	var atlas:=People.new()
	root.add_child(atlas)
	expect(atlas.library.size()==6,"all roles")
	var n:=hero.bones.get_bone_count()
	var cases:=0
	for role in 6:
		var actor=atlas.take(hero.bones,role)
		expect(actor!=null and atlas.library[role].size()==15,"15 meshes per role")
		expect(actor.bones.get_bone_count()==n,"skeleton")
		for i in n:
			expect(actor.bones.get_bone_name(i)==hero.bones.get_bone_name(i) and actor.bones.get_bone_parent(i)==hero.bones.get_bone_parent(i),"same joints")
		for state in 6:
			for octant in 8:
				var yaw:=octant*PI*.25
				actor.animate(yaw,.185,.751,true,state,.8,"rifle" if role>=4 or state==5 else "",.018)
				for i in n:
					expect(actor.bones.get_bone_pose(i).is_finite(),"pose")
				if state==5:
					var aim:=Vector3(sin(yaw),0,cos(yaw))
					expect(actor.muzzle.is_finite() and actor.muzzle.dot(aim)>.44,"muzzle")
				if state in [1,2,3,4]: expect(not actor.pieces.weapon.visible,"weapon hidden")
				cases+=1
	var first=atlas.actors[0]
	while atlas.frame==Engine.get_process_frames(): await process_frame
	var reused=atlas.take(hero.bones,5)
	expect(reused==first and reused.pieces.head.mesh==atlas.library[5].head,"reassigned mesh")
	expect(not atlas.actors[1].bones.visible,"suspend unused")
	for key in People.Rack.keys():
		reused.animate(1.,0.,0.,false,5,0.,key,.015)
		expect(reused.weapon.key==key and reused.muzzle.is_finite(),"armory "+key)
	print("R55_HUMANS roles=",atlas.library.size()," bones=",n," poses=",cases," weapons=",People.Rack.keys().size()," failures=",failures)
	quit(1 if failures else 0)
