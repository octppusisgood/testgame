extends SceneTree
const City=preload("res://city/ink.gd")
class Survey extends Node2D:
	var bank:=0
	func _draw():
		draw_rect(Rect2(0,0,1280,920),Color("334153"))
		for idx in 8:
			var id:=idx+bank*8
			var data=City.SOURCES[id]
			var w:=300.
			var src:Rect2=data[1]
			var foot:=Vector2(160+320*(idx%4),340+460*floori(idx/4.))
			preload("res://city/facade55.gd").draw(self,City.BLOCKS[data[0]],src,foot+Vector2(0,w*City.SILL[id]+3.),w,w/src.size.aspect(),false,Color.WHITE,id,0,false)
			var at=foot-Vector2(150,300)
			for j in range(0,401,25):
				var c:=Color(1.,.32,.24,.35) if j%50==0 else Color(.1,.95,.85,.25)
				if j<=300:draw_line(at+Vector2(j,-25),at+Vector2(j,400),c)
				draw_line(at+Vector2(0,j),at+Vector2(300,j),c)
				if j%50==0:
					draw_string(ThemeDB.fallback_font,at+Vector2(-6,j),str(j),0,-1,10,Color("edc261"))
					if j<=300:draw_string(ThemeDB.fallback_font,at+Vector2(j,-6),str(j),0,-1,10,Color("edc261"))
			draw_string(ThemeDB.fallback_font,at+Vector2(8,50),str(id),0,-1,22,Color.WHITE)
func _initialize():call_deferred("run")
func run():
	var vp:=SubViewport.new()
	vp.size=Vector2i(1280,920)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var s:=Survey.new()
	vp.add_child(s)
	for j in 3:
		s.bank=j
		s.queue_redraw()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png",str(j)+".png"))
	quit()
