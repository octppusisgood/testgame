extends SceneTree
## Render weapons directly from their assembled sockets, including the
## four mutation stages. Keeps the original sheet's key ordering intact.
const Cast=preload("res://hero/roster.gd")
func _initialize():call_deferred("run")
func run():
	var display=preload("res://hero/display.gd").new()
	root.add_child(display)
	display.size=Vector2i(936,432)
	display.yaw=1.4
	display.tilt=.12
	var sheet:=Image.create(1560,864,false,Image.FORMAT_RGBA8)
	var shots:=0
	var dest:String=OS.get_cmdline_user_args()[0].get_basename()
	DirAccess.make_dir_recursive_absolute(dest)
	for j in Cast.IDS.size():
		for n in 5:
			var key="fa_"+Cast.IDS[j]
			display.select(key,null,n)
			display.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			for sub in 3:await RenderingServer.frame_post_draw
			var im:Image=display.get_texture().get_image()
			var rect:=im.get_used_rect()
			if not rect.has_area() or rect.position.x==0 or rect.end.x==936 or rect.position.y==0 or rect.end.y==432:print("crop ",key,n," ",rect)
			im.save_webp(dest+"/"+key+"-"+str(n)+".webp",true)
			im.resize(312,144,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im,Rect2i(0,0,312,144),Vector2i(n*312,j*144))
			shots+=1
	sheet.save_png(dest+".png")
	print("OPERATOR_ARMS ",shots)
	quit()
