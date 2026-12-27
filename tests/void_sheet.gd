extends SceneTree
func _initialize():call_deferred("run")
func run():
	var w=preload("res://world.gd").new()
	w.start(701,[0,1,2],[600,0,0,0])
	w.field.arm()
	var panel=preload("res://hero/display.gd").new()
	root.add_child(panel)
	panel.size=Vector2i(880,400)
	panel.yaw=1.34
	panel.tilt=.18
	var path=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	DirAccess.make_dir_recursive_absolute(path)
	var keys:Array=preload("res://hero/armory.gd").keys()+["grenade","melee"]
	var sheet:=Image.create_empty(880,100*keys.size(),false,Image.FORMAT_RGBA8)
	var clipped:=0
	for j in keys.size():
		var key:String=keys[j]
		var i:int=w.cfg.index.weapons[key]
		var span:=0.
		for n in 5:
			panel.show_weapon(w,i,n)
			span=maxf(span,panel.camera.size)
		for n in 5:
			panel.show_weapon(w,i,n)
			panel.camera.size=span
			await RenderingServer.frame_post_draw
			var img:Image=panel.get_texture().get_image()
			var rect:=img.get_used_rect()
			if rect.size.x<80 or rect.position.x<=1 or rect.position.y<=1 or rect.end.x>=879 or rect.end.y>=399:
				print("CLIP ",key,n," ",rect)
				clipped+=1
			img.save_webp(path+"/"+key+str(n)+".webp",true,.93)
			if n>0:
				img.resize(220,100,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(img,Rect2i(0,0,220,100),Vector2i((n-1)*220,j*100))
	sheet.save_png("res://hero/void_icons.png")
	print("RENDER ",keys.size()*5," clipped=",clipped)
	quit()

