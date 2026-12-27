extends SceneTree
const sets=[
	["boots","vest","watch","gloves","helmet","pendant","pads"],
	["snowboots","heavy_vest","helmet","mask","gloves","pack","pads","belt","watch","pendant"],
	["snowboots","heavy_vest","helmet","mask","gloves","pack","pads","belt","watch","pendant"],
	["boots","mask","gloves","pack","pads","belt","watch","pendant"],
]
func _initialize():call_deferred("run")
func run():
	var w=preload("res://world.gd").new()
	w.start(715,[0,1,2],[600,0,0,0])
	w.field.arm()
	w.field.equip(0)
	w.s.field.swap_at=-1.
	var rig=preload("res://hero/rig.gd").new()
	root.add_child(rig)
	rig.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	rig.camera.size=2.39
	var result:=Image.create_empty(1680,730,false,Image.FORMAT_RGBA8)
	for i in sets.size():
		w.s.field.worn.clear()
		w.field.arm()
		w.s.field.armor=70 if i in [1,3] else 0
		for key in sets[i]:
			w.field.wear(w.cfg.index.items[key])
		w.s.face=PI*.25-[.48,-.83,2.59,3.9][i]
		w.s.time+=.5
		rig.update_character(w)
		for j in 5:await RenderingServer.frame_post_draw
		var pic=rig.get_texture().get_image()
		pic.convert(Image.FORMAT_RGBA8)
		result.fill_rect(Rect2i(i*420,0,420,730),Color("5a6b80") if i%2 else Color("485d71"))
		result.blend_rect(pic,Rect2i(174,0,420,730),Vector2i(i*420,0))
	result.save_png(OS.get_cmdline_user_args()[0])
	print("OUTFIT SHEET")
	quit()


