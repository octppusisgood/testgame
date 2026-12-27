extends SceneTree
## Review all models with the same plates, fire, smoke and scorch as in game.
const World=preload("res://world.gd")
const Fleet=preload("res://city/fleet.gd")
class Tile extends Node2D:
	var game
	var fleet
	var kick:=Vector2.ZERO
	var ink=preload("res://combat_ink.gd").new()
	var car
	func _draw(): fleet.draw(self,car,Vector2.ZERO)
class Board extends Node2D:
	var font=SystemFont.new()
	var game
	var ids
	func _draw():
		font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
		draw_rect(Rect2(0,0,1612,138+266*ids.size()),Color("0c1926"))
		draw_rect(Rect2(24,21,5,31),Color("ffce61"))
		draw_string(font,Vector2(44,47),"河湾城    /    载具战损",0,-1,27,Color("f4f5f2"))
		draw_string(font,Vector2(1335,45),"R4.2     ·     八向载具",2,245,20,Color("79e1d2"))
		for j in 5:
			draw_string(font,Vector2(184+282*j,99),Fleet.Wear.LABELS[j],1,282,20,[Color("aee4dd"),Color("ffe0a8"),Color("ffc35f"),Color("ff8b65"),Color("b1bdca")][j])
		for i in ids.size():
			var y=115+i*266
			draw_rect(Rect2(23,y,1566,262),Color("42566b") if i%2 else Color("35495f"))
			draw_string(font,Vector2(42,y+129),game.cfg.cars[ids[i]][1],0,-1,20,Color.WHITE)
			draw_string(font,Vector2(43,y+156),"NO. %02d"%(ids[i]+1),0,-1,14,Color("acceec"))
			for j in 5: draw_line(Vector2(177+j*282,y),Vector2(177+j*282,y+262),Color("53667b"),1.)
func _initialize(): call_deferred("run")
func run():
	var game=World.new()
	game.start(10,[],[0,0,0,0])
	game.s.time=2.34
	var pages=[[5,6,12,21],range(0,6),range(6,12),range(12,17),range(17,22)]
	var fleet=Fleet.new()
	for index in pages.size():
		var ids=pages[index]
		var vp=SubViewport.new()
		vp.size=Vector2i(1612,138+266*ids.size())
		vp.disable_3d=true
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var board=Board.new()
		board.game=game
		board.ids=ids
		vp.add_child(board)
		for r in ids.size():
			var id=ids[r]
			for j in 5:
				var tile=Tile.new()
				tile.game=game
				tile.fleet=fleet
				tile.car={"model":id,"dir":Vector2.RIGHT,"hp":Fleet.max_hp(id)*[1.,.84,.48,.18,0.][j],"p":Vector2.ZERO,"fly":id>=20,"wreck_at":-23.}
				tile.position=Vector2(318+j*282,115+r*266+193)
				tile.scale=Vector2.ONE*minf(1.00,251./(Fleet.SPAN[id]*Fleet.PPM[id]))
				board.add_child(tile)
		for frame in 3: await RenderingServer.frame_post_draw
		if vp.get_texture().get_image().save_png("user://wear_%d.png"%index)!=OK: quit(1);return
		vp.queue_free()
		fleet.wear.cache.clear()
		await process_frame
	print("WEAR GALLERY 22 models x 5 states")
	quit()

