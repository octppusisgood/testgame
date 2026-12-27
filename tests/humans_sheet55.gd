extends SceneTree
## The same painter and citizen entry point as the game. Optional PNG path after --.
const Citizens=preload("res://city/civilians.gd")

class Strip extends "res://painter.gd":
	var cast:=Citizens.new()
	func tag(_p:Vector2,_msg:String,_color:Color,_ratio:float=-1,_important:=false):
		pass

	func _draw():
		if game==null:return
		draw_rect(Rect2(0,0,1280,720),Color("101e2b"))
		draw_string(font,Vector2(38,60),"城防人员档案     /     位面入侵保卫战",0,-1,28,Color("f1f8ff"))
		draw_string(font,Vector2(1000,55),"06     /     FIELD UNIT",0,-1,19,MINT)
		var actions:=["移动","受击","受伤","倒地","死亡","攻击"]
		for row in 2:
			for col in 6:
				var x:=130.+col*204.
				var y:=94.+row*302.
				var label:String=Citizens.ROLES[col] if row==0 else actions[col]
				draw_rect(Rect2(x-98,y,196,289),Color("283e50" if row==0 else "1a2c3c"))
				draw_line(Vector2(x-98,y),Vector2(x+98,y),MINT if row==0 else GOLD,2.)
				draw_string(font,Vector2(x-92,y+263),label,HORIZONTAL_ALIGNMENT_CENTER,184,18,Color.WHITE)
				var state:=0 if row==0 else col
				var theta:float=[.502,.91,.68,-.803,1.05,1.18][col] if row else (.444 if col%2==0 else -.455)
				var e:={"citizen":col,"preview":state,"name":"sample","p":Vector2.ZERO,"heading":Vector2.from_angle(PI*.25-theta),"walk":6.,"moving":bool(row==1 and state<3),"prev":Vector2.ZERO,"frame":0,"alarm":0.,"hp":100.}
				game.art_scale=1.63 if row==0 else 1.28
				var point:=Vector2(x,y+(164. if state==4 else 220.))

				cast.draw(self,e,point)

func _initialize(): call_deferred("shoot")

func shoot():
	var w=preload("res://world.gd").new()
	w.start(715,[0,1,2],[600,0,0,0])
	w.field.arm()
	w.s.time=.073
	var scene:=Strip.new()
	root.add_child(scene)
	scene.attach(w)
	scene.mode(true)
	var atlas:=Citizens.Humans.new()
	atlas.cell_size=544
	atlas.name="HumanAtlas55"
	scene.add_child(atlas)
	for i in 5:
		scene.queue_redraw()
		await RenderingServer.frame_post_draw
	var out:=OS.get_cmdline_user_args()
	if not out.is_empty(): root.get_texture().get_image().save_png(out[0])
	quit()
