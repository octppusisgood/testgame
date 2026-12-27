extends SceneTree
const World=preload("res://world.gd")
const Piece=preload("res://tests/streets56.gd").Piece
const GROUPS=[[4,2,5],[6,7,16],[18,15,11]]
class SetView extends Node2D:
	var pen:=SystemFont.new()
	var percent:=0.
	var stage:=0
	var section:=0
	var items:=[]
	func text(s:String,x:int,y:int,sz:int,c:Color):
		draw_string(pen,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)
	func _ready():
		pen.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Arial"])
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("101c29"))
		text("位面入侵保卫战",36,60,29,Color("eef8ff"))
		text("建筑损伤   /   R5.6",264,59,18,Color("96b5c9"))
		for j in 3:
			var hue:Color=[Color("8cecc7"),Color("f8d484"),Color("ff9164")][j]
			text(["正常","轻度损坏","中度损坏"][j],748+164*j,56,23,hue if stage==j else Color("76889a"))
			draw_rect(Rect2(745+164*j,75,128,3),hue if stage==j else Color("334559"))
		for i in 3:
			draw_rect(Rect2(20+415*i,103,409,509),Color("344759"))
			text(items[i].site.title,40+415*i,662,24,Color("ecf4ff"))
			text(["100%","80%","50%"][stage],320+415*i,662,20,Color("f3c379"))
		draw_rect(Rect2(24,699,1232,4),Color("324252"))
		draw_rect(Rect2(24,699,1232*percent,4),Color("83ecd1"))
func _initialize():call_deferred("run")
func run():
	var w=World.new()
	w.start(512,[],[0,0,0,0])
	w.s.player=Vector2.ZERO
	var vp=SubViewport.new()
	vp.size=Vector2i(1280,720)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.disable_3d=true
	root.add_child(vp)
	var area=SetView.new()
	vp.add_child(area)
	for i in 3:
		var piece=Piece.new()
		piece.game=w
		piece.muted=true
		piece.position=Vector2(225+i*415,487)
		area.items.append(piece)
		area.add_child(piece)
	for frame in 360:
		var section:=int(frame/120)
		var local:=frame%120
		area.percent=(frame+1)/360.
		area.stage=0 if local<22 else 1 if local<64 else 2
		w.s.time=10.+frame/24.
		for i in 3:
			var item=area.items[i]
			if local==0:
				item.site=w.scenery[GROUPS[section][i]].duplicate(true)
				item.site.house.hit=-150.
				item.scale=Vector2.ONE*363./item.site.width
			item.site.house.hp=[1.,.8,.5][area.stage]*item.site.house.get("max",1000.)
			item.queue_redraw()
		area.queue_redraw()
		await RenderingServer.frame_post_draw
		var path=OS.get_cmdline_user_args()[0].get_base_dir().path_join("film/frame%03d.png"%frame)
		if vp.get_texture().get_image().save_png(path)!=OK:quit(1);return
	print("FILM 360")
	quit()
