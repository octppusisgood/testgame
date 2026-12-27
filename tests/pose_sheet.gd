extends SceneTree
class Sheet extends "res://painter.gd":
	var selected:int
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("525e68"))
		var s=game.s
		var modes=["idle","walk","sneak","run","side","back"]
		for i in 6:
			s.motion=modes[i]
			s.aiming=i in [0,4,5]
			s.duck=1.0 if i==2 else 0.0
			for f in 4:
				s.phase=(f+.01)*PI/2
				s.face=game.ground(Vector2.from_angle(selected*PI/4)).angle()
				s.vel=Vector2.ZERO
				draw_hero(Vector2((i%3)*426+56+f*104,162+int(i/3)*179))
		for i in 8:
			s.face=game.ground(Vector2.from_angle(i*PI/4)).angle()
			s.phase=(selected+.01)*PI/2
			s.motion="walk"
			s.aiming=true
			draw_hero(Vector2(i*155+77,523))
			draw_circle(barrel,2,GOLD)
			s.motion="side"
			draw_hero(Vector2(i*155+77,692))
			draw_circle(barrel,2,GOLD)

func _initialize():
	call_deferred("show_poses")
func show_poses():
	var v=Sheet.new()
	var game=preload("res://world.gd").new()
	game.start(1,[0,1,2],[0,0,0,0])
	root.add_child(v)
	v.mode(false)
	v.attach(game)
	for i in 8:
		v.selected=i
		v.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://gaits%d.png"%i)
	quit()
