extends SceneTree
class Board extends "res://painter.gd":
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("0b151f"))
		txt(Vector2(36,51),"回响之城     /     持枪比例",24,GOLD)
		txt(Vector2(878,49),"同一角色   ·   侧面与斜向   ·   站姿对比",18,MINT)
		var s=game.s
		s.motion="idle"
		s.aiming=true
		for row in 3:
			for col in 3:
				var i=row*3+col
				var p=Vector2(32+col*411,83+row*207)
				draw_rect(Rect2(p,Vector2(397,195)),Color("203241"))
				draw_rect(Rect2(p,Vector2(397,3)),Art.COLOR[i])
				game.field.equip(i)
				s.ammo=game.mag()
				s.field.swap_at=-10.
				txt(p+Vector2(18,37),"0"+str(i+1),16,Art.COLOR[i])
				txt(p+Vector2(18,70),game.cfg.guns[i].name,20,Color("f3f3e7"))
				txt(p+Vector2(18,167),"身高 %.0f%%"%(Art.LENGTH_RATIO[i]*100),14,Color("9fb4c4"))
				draw_line(p+Vector2(112,169),p+Vector2(371,169),Color("465d6d"),1.)
				for j in 2:
					var feet=p+Vector2(165+j*141,168)
					s.face=game.ground(Vector2(1,j)).angle()
					draw_hero(feet)
func _initialize(): call_deferred("run")
func run():
	var scene=Board.new()
	root.add_child(scene)
	var w=preload("res://world.gd").new()
	w.start(1,[0,1,2],[100,0,4,3])
	w.field.arm()
	w.s.field.armor=0
	scene.mode(false)
	scene.attach(w)
	scene.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://scale.png")
	quit()
