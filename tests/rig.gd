extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var root_node=Node2D.new()
	root.add_child(root_node)
	var bg=ColorRect.new()
	bg.size=Vector2(1280,720)
	bg.color=Color("68758a")
	root_node.add_child(bg)
	for i in 8:
		var r=preload("res://hero_rig.gd").new()
		root_node.add_child(r)
		var s=Sprite2D.new()
		root_node.add_child(s)
		s.position=Vector2(170+i%4*308,180+int(i/4)*335)
		s.texture=r.get_texture()
		r.animate(i*PI/4,Vector2(sin(i),cos(i))*.85,i*1.46,1 if i==4 else 0,0,0,0,0)
	for i in 5: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://rig.png")
	quit()
