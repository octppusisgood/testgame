extends SceneTree
class Sheet extends "res://painter.gd":
	var selected=0
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("243546"))
		var s=game.s
		for j in 4:
			var wall=[0,1,2,3,4,5,6,7,8,1,2,4][j+selected*4]
			game.field.equip(wall)
			s.ammo=game.mag()
			s.field.swap_at=-10.
			s.aiming=true
			s.motion="idle" if j!=3 else "side"
			s.phase=3.5
			s.air=.4 if selected==2 and j>0 else 0.
			s.height=19. if s.air>0 else 0.
			for i in 8:
				var floor_y=157+180*j
				s.face=game.ground(Vector2.from_angle(i*PI/4)).angle()
				draw_rect(Rect2(160*i,180*j,160,180),Color("344857") if (i+j)%2==0 else Color("273a4a"))
				draw_hero(Vector2(i*160+71,floor_y))
func _initialize(): call_deferred("run")
func run():
	var scene=Sheet.new()
	root.add_child(scene)
	var w=preload("res://world.gd").new()
	w.start(1,[0,1,2],[100,0,4,3])
	w.field.arm()
	w.s.field.armor=0
	scene.mode(false)
	scene.attach(w)
	for i in 3:
		scene.selected=i
		scene.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://weaponpose%d.png"%i)
	quit()
