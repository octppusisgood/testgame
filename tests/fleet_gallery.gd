extends SceneTree
## Render 22 x 8 orientations with the same atlas, colors, scale and shadow code as the street.
class Car extends Node2D:
	var game
	var fleet
	var e
	func _draw(): fleet.draw(self,e,Vector2.ZERO)
class Table extends Node2D:
	var font=SystemFont.new()
	var game
	var start
	func _draw():
		font.font_names=PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC"])
		draw_rect(Rect2(0,0,1830,1840),Color("0b1927"))
		draw_string(font,Vector2(28,54),"河湾城    /    载具八向图鉴",0,-1,30,Color("f3f7ef"))
		draw_string(font,Vector2(1590,51),"%02d  —  %02d"%[start+1,start+11],0,-1,26,Color("69e7d4"))
		for i in 8:
			draw_string(font,Vector2(182+i*205,107),["向右","右下","向下","左下","向左","左上","向上","右上"][i],HORIZONTAL_ALIGNMENT_CENTER,202,21,Color("93e2de"))
		for j in 11:
			var model:int=start+j
			var y=j*154+130
			draw_rect(Rect2(17,y,1798,150),Color("304457") if j%2 else Color("3c5367"))
			draw_string(font,Vector2(30,y+49),"%02d"%(model+1),0,-1,18,Color("a2e9dc"))
			draw_string(font,Vector2(30,y+89),game.cfg.cars[model][1],0,-1,22,Color.WHITE)
			for i in 8: draw_line(Vector2(180+i*205,y),Vector2(180+i*205,y+150),Color("537186"),1.)
func _initialize(): call_deferred("run")
func run():
	var source=preload("res://world.gd").new()
	source.start(591,[],[0,0,0,0])
	var fleet=preload("res://city/fleet.gd").new()
	for page in 2:
		var vp=SubViewport.new()
		vp.size=Vector2i(1830,1840)
		vp.disable_3d=true
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var board=Table.new()
		board.start=page*11
		board.game=source
		vp.add_child(board)
		for j in 11:
			var id:int=board.start+j
			for i in 8:
				var car=Car.new()
				car.game=source
				car.fleet=fleet
				car.e={"p":Vector2.ZERO,"hp":fleet.max_hp(id),"model":id,"dir":Vector2.from_angle((i-1)*PI*.25),"fly":id>=20,"fuel":100.}
				car.position=Vector2(282+i*205,j*154+223)
				car.scale=Vector2.ONE*minf(.78,187./(fleet.SPAN[id]*fleet.PPM[id]))
				board.add_child(car)
		for j in 3: await RenderingServer.frame_post_draw
		if vp.get_texture().get_image().save_png("user://fleet_page%d.png"%page)!=OK: quit(1);return
		vp.queue_free()
		await process_frame
	print("FLEET GALLERY 176")
	quit()
