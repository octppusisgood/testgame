extends SceneTree
const City=preload("res://city/ink.gd")
const Damage=preload("res://city/damage.gd")
const Guide=preload("res://city/facade55.gd")
class Survey extends Node2D:
	var stage:=0
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("233347"))
		var id:=4
		var data=City.SOURCES[id]
		var tex:Texture2D=Damage.SHEETS[data[0]] if stage==3 else City.BLOCKS[data[0]]
		var src:Rect2=Damage.FACE[data[0]][Damage.CELLS[id]] if stage==3 else data[1]
		var w:=528.
		var ht:=w/src.size.aspect()
		for side in 2:
			var p:=Vector2(320.+640.*side,495.)
			var foot:=p+Vector2(0,w*City.SILL[id]+3.)
			var a:=Vector2(w*Guide.HALF,0)
			var b:=Vector2(0,w*Guide.HALF*.5)
			for n in range(-4,5):
				var q:=n*.25
				draw_line(p-a+q*(a+b),p+b+q*(a+b),Color("41516a"),1.,true)
				draw_line(p-a+q*(a-b),p-b+q*(a-b),Color("41516a"),1.,true)
			draw_colored_polygon(PackedVector2Array([p-a,p-b,p+a,p+b]),Color("49596d"))
			draw_polyline(PackedVector2Array([p-a,p+b,p+a]),Color("56efc3"),2.,true)
			if side==0:draw_texture_rect_region(tex,Rect2(foot-Vector2(w*.5,ht),Vector2(w,ht)),src)
			else: Guide.draw(self,tex,src,foot,w,ht,false,Color.WHITE,id,stage,false)
			draw_string(ThemeDB.fallback_font,Vector2(p.x-239,41),"01    /    BEFORE" if side==0 else "02    /    STREET PROJECTION",0,-1,22,Color("eefffa"))
func _initialize():call_deferred("run")
func run():
	var painter:=Survey.new()
	root.add_child(painter)
	for s in [0,3]:
		painter.stage=s
		painter.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png",str(s)+".png"))
	quit()
