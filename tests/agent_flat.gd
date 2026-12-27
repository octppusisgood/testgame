extends SceneTree
const World=preload("res://world.gd")
const R=preload("res://hero/roster.gd")
var checks:=0
var faults:=0
var path:=""
class Show extends "res://painter.gd":
	var errors:=0
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("344457"))
		var s=game.s
		var d=s.field
		var original=R.assignment(game.cfg,s.players[1].agent_id)
		for j in 5:
			s.motion="run" if j==1 else "idle"
			d.unarmed=j==3
			s.phase=.84
			d.weapon=0 if j==4 else original
			var tool:bool=game.field.is_tool(d.weapon)
			s["reload"]=.55*game.field.reload_time() if j==2 and not tool else 0.
			d.fired_id=d.weapon if j==2 and tool else -1
			d.fired_at=s.time-.167
			for i in 8:
				s.face=game.ground(Vector2.from_angle(i*PI/4)).angle()
				var at:=Vector2(82+i*159,135+j*143)
				draw_hero(at)
				if j==0 and gun_axis.dot(Vector2.from_angle(i*PI/4))<.8:
					errors+=1
					push_error("Bad projection "+flat.key+str(i)+str(gun_axis))
		d.weapon=original
func _initialize():call_deferred("test")
func check(ok:bool,why:String):
	checks+=1
	if not ok:
		faults+=1
		push_error(why)
func test():
	if not OS.get_cmdline_user_args().is_empty():path=OS.get_cmdline_user_args()[0].get_basename()
	var board=Show.new()
	root.add_child(board)
	var w=World.new()
	w.start(908,[],[])
	w.art_scale=.92
	board.game=w
	for id in R.IDS:
		for ops in [false,true]:
			if "part" in path and not FileAccess.file_exists(board.flat.file_name(id,ops)):continue
			R.issue(w,R.chosen(id,ops))
			board.mode(false)
			check(board.flat.key==board.flat.file_name(id,ops),"wrong identity")
			check(board.sheets.size()==6,"six sets")
			for row in board.flat.frames.values():
				check(row.cells.size()==row.n*8,"eight angles")
				for frame in row.cells:
					check(frame.src.has_area() and frame.grip.is_finite() and frame.muzzle.is_finite() and frame.port.is_finite(),"socket")
					if frame.has("gun"):check(frame.gun.size.y+frame.split<=frame.src.size.y,"overlay")
			board.queue_redraw()
			if DisplayServer.get_name()=="headless":
				await process_frame
			else:
				for _frame in 2:await RenderingServer.frame_post_draw
				if path!="":root.get_texture().get_image().save_png(path+"_"+id+("_ops" if ops else "")+".png")
	board.mode(true)
	check(board.flat.frames.is_empty() and board.sheets.is_empty(),"release when back in 3D")
	faults+=board.errors
	print("FLAT OPERATIVES ",checks," failures ",faults)
	quit(int(faults>0))
