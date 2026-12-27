extends SceneTree
## Same screen scale, fixed camera and a shared floor across each row.
class Comparison extends "res://painter.gd":
	var frame:=0
	const ACTIONS=["idle","walk","run","side","back","sneak","jump"]
	const LABELS=["警戒","行走","快跑","侧移","后退","静步","跳跃"]
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("18222b"))
		var s=game.s
		txt(Vector2(36,43),"回响之城    /    主角动作校准",21,Color("eeeee9"))
		txt(Vector2(1090,43),"统一比例",18,MINT)
		for i in 7: txt(Vector2(95+i*180,101),LABELS[i],18,Color("becdd2"))
		for r in 3:
			var direction:int=[0,1,2][r]
			var base:=291+r*191
			draw_rect(Rect2(24,base-165,1232,181),Color("374a56") if r%2==0 else Color("2c404c"))
			draw_line(Vector2(24,base),Vector2(1256,base),Color("8aa4a5"),1)
			for i in 7:
				s.motion=ACTIONS[i]
				s.aiming=i in [0,3,4,6]
				s.duck=1.0 if i==5 else 0.0
				s.air=.36 if i==6 else 0.
				s.height=55. if i==6 else 0.
				s.phase=(frame+.01)*PI/2
				s.face=game.ground(Vector2.from_angle(direction*PI/4)).angle()
				s.vel=Vector2.ZERO
				draw_hero(Vector2(114+i*180,base))
		draw_line(Vector2(24,58),Vector2(1256,58),Color("586b75"),1)
func _initialize():
	call_deferred("render")
func render():
	var v=Comparison.new()
	var game=preload("res://world.gd").new()
	game.start(1,[0,1,2],[0,0,0,0])
	root.add_child(v)
	v.mode(false)
	v.attach(game)
	for n in 4:
		v.frame=n
		v.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://proportions-after-%d.png"%n)
	quit()
