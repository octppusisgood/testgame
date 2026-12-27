extends SceneTree
# Bake small-scale crowd poses from the very same skinned survivors.
const Humans=preload("res://hero/people.gd")
func _initialize():call_deferred("run")
func run():
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.combat_demo()
	var stage=Humans.new()
	root.add_child(stage)
	stage.crowd_mode(true)
	var image=Image.create_empty(3072,2304,false,Image.FORMAT_RGBA8)
	var muzzle=[]
	for slot in 48:
		var role=slot/8
		var yaw=(slot%8)*TAU/8.
		for pose in 16:
			var state=0 if pose<=9 else 5 if pose<=11 else pose-11
			var guy=stage.take(app.view.rig.bones,role,{},slot*3,state)
			var key=("rifle" if role>=4 else "pistol") if pose in [9,10,11] else ""
			guy.animate(yaw,.57,(pose-1)*TAU/8.,pose>=1 and pose<=8,state,.86 if state==1 else 0.,key,.024 if pose==11 else .16)
			if pose in [10,11]:
				var tip=Humans.project(guy.muzzle)
				muzzle.append("Vector2(%.4f,%.4f)"%[tip.x,tip.y])
		for i in 2:
			stage.render_target_update_mode=SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
		var sheet=stage.get_texture().get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		sheet.resize(384,384,Image.INTERPOLATE_LANCZOS)
		image.blit_rect(sheet,Rect2i(0,0,384,384),Vector2i(slot%8,role)*384)
	image.fix_alpha_edges()
	image.save_png("res://camp/crew.png")
	var f=FileAccess.open("res://camp/sockets.gd",FileAccess.WRITE)
	f.store_string("extends RefCounted\nconst MUZZLES=["+",\n".join(muzzle)+"]\n")
	f.close()
	print("poses ",muzzle.size())
	quit()

