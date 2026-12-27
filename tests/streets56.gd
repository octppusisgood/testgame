extends SceneTree
const World=preload("res://world.gd")
const Cases=[[4,2,5],[0,1,3,9],[6,7,10,16],[8,11,13,19],[12,14,15,17],[18,27,28,29,30],[20,21,22,23],[24,25,26]]
class Piece extends "res://painter.gd":
	var site:Dictionary
	var done:=false
	func _draw():
		district.init_for_frame(self)
		district.building(site,Vector2.ZERO)
		done=true
class Table extends Node2D:
	var rows:Array
	var world
	var pen:=SystemFont.new()
	func text(t:String,x:int,y:int,size:int,c:Color):
		draw_string(pen,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
	func _draw():
		pen.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Arial"])
		draw_rect(Rect2(0,0,1440,2500),Color("101b29"))
		text("位面入侵保卫战",26,42,24,Color("f9cc72"))
		text("城市建筑    /    外观损伤",26,78,16,Color("b9d0dd"))
		for i in 3:
			text(["正常","轻度损坏","中度损坏"][i],308+i*397,60,27,[Color("dfeffe"),Color("7de9cc"),Color("ffac66")][i])
			text(["100%","80%","50%"][i],568+i*397,60,17,Color("a4bbcc"))
		for j in rows.size():
			var idx:int=rows[j]
			var y:=94+j*449
			draw_rect(Rect2(18,y,204,442),Color("18293a"))
			text("%02d / 31"%(idx+1),37,y+197,19,Color("8eb7c1"))
			text(world.scenery[idx].title,37,y+245,23,Color("f6f9fa"))
			for k in 3:draw_rect(Rect2(231+k*397,y,390,442),Color("3b4d5f" if j%2==0 else "334457"))
func _initialize():call_deferred("run")
func run():
	var w=World.new()
	w.start(512,[],[0,0,0,0])
	w.s.player=Vector2.ZERO
	w.s.time=13.24
	var total:=0
	for group in Cases.size():
		var view=SubViewport.new()
		view.size=Vector2i(1440,112+449*Cases[group].size())
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		view.disable_3d=true
		root.add_child(view)
		var table=Table.new()
		table.world=w
		table.rows=Cases[group]
		view.add_child(table)
		for row in table.rows.size():
			var idx:int=table.rows[row]
			for stage in 3:
				var piece=Piece.new()
				piece.muted=true
				piece.game=w
				piece.site=w.scenery[idx].duplicate(true)
				var h=piece.site.house
				h.claimed=false
				h.hit=-120.
				h.hp=[1.,.8,.5][stage]*h.get("max",1000.)
				var width:float=piece.site.width
				var span:=286. if idx in [27,28] else 311. if idx in [8,13,19,21,26] else 337.
				piece.scale=Vector2.ONE*span/width
				piece.position=Vector2(425+397*stage,94+449*row+327)
				table.add_child(piece)
				total+=1
		for i in 2:await RenderingServer.frame_post_draw
		var out:String=OS.get_cmdline_user_args()[0].replace(".png",str(group)+".png")
		var im:=view.get_texture().get_image()
		im.save_png(out)
		var compare:=Image.create_empty(546,table.rows.size()*303,false,Image.FORMAT_RGBA8)
		for j in table.rows.size():
			for k in [1,2]:
				var pic:=im.get_region(Rect2i(231+397*k,94+j*449,390,442))
				pic.resize(267,302,Image.INTERPOLATE_LANCZOS)
				compare.blit_rect(pic,Rect2i(0,0,328,372),Vector2i((k-1)*273,j*303))
		compare.save_png(out.replace(".png","_crop.png"))
		view.queue_free()
		await process_frame
	print("STREETS ",total)
	quit()
