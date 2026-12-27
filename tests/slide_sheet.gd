extends SceneTree
class SlideSheet extends "res://painter.gd":
	func _draw():
		var s=game.s
		for j in 4:
			for i in 8:
				s.face=game.ground(Vector2.from_angle(i*PI/4)).angle()
				s.field.dash_dir=Vector2.from_angle(s.face)
				s.field.dash=[0.,.35,.2,.06][j]
				var p=Vector2(i*160+72,147+180*j)
				draw_rect(Rect2(160*i,180*j,160,180),Color("344857") if (i+j)%2==0 else Color("233245"))
				draw_hero(p)
func _initialize(): call_deferred("run")
func run():
	var v=SlideSheet.new()
	root.add_child(v)
	var w=preload("res://world.gd").new()
	w.start(1,[0,1,2],[100,0,4,3])
	v.mode(false)
	v.attach(w)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://slidesteps.png")
	quit()
