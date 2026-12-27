extends SceneTree
## Game-rendered dust jacket without HUD or names. All details use the live city painter.
class Traffic extends "res://city/fleet.gd":
	func draw_bars(_view):pass
class Cover extends "res://painter.gd":
	func tag(_p:Vector2,_msg:String,_color:Color,_ratio:float=-1,_important:=false):pass
	func draw_hero(_feet:=Vector2(640,390)):pass
func _initialize():call_deferred("run")
func run():
	var dest:String=OS.get_cmdline_user_args()[0].get_basename()
	var w=preload("res://world.gd").new()
	w.configure(false,true)
	w.start(182,[0,1,2],[0,0,0,0])
	w.crowd.units.clear()
	var board=Cover.new()
	root.add_child(board)
	board.attach(w)
	board.fleet=Traffic.new()
	board.compact_hud=true
	board.load_city(w)
	board.mode(false)
	board.muted=true
	w.s.field.weather=0
	w.s.boxes.clear()
	w.look=Vector2.ZERO
	board.field_page="play"
	for i in 3:
		w.s.player=[Vector2(0,298),Vector2(542,342),Vector2(-190,41)][i]
		w.s.time=w.cfg.day*.73 if i>0 else 12.
		for j in 5:
			board.queue_redraw()
			await RenderingServer.frame_post_draw
		var frame:Image=root.get_texture().get_image()
		assert(frame.save_png(dest+str(i)+".png")==OK)
	board.queue_free()
	await process_frame
	quit()
