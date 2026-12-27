extends SceneTree
const Driver=preload("res://tests/field_driver.gd")
class Plate extends "res://painter.gd":
	func _draw(): pass
var app
var w
var v
var board:=0
var objects=[]
func _initialize():call_deferred("run")
func run():
	var path:String=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	app=Driver.new()
	root.add_child(app)
	app.combat_demo()
	w=app.sim
	v=app.view
	w.s.time=3.
	w.s.tick=180
	w.note_time=0.
	var e=w.scenery[4]
	for h in w.scenery:
		if h.title=="西环加油站":e=h
	print(e.title," ",e.p)
	app.Cases.place(w,e.p+Vector2(-393,9))
	app.go("play")
	for j in 4:
		board=j
		if j==1:
			app.Cases.place(w,e.p+Vector2(187,67))
			w.s.field.inside=e.house.id
		if j==2:
			w.s.field.inside=-1
			w.s.field.fuel=20
			w.s.field.power=100
			w.s.field.load=30
			for id in [2,5,8,22,7,13,11,12,14,15,17,10,16,3,18,19,20,21]:
				var b={"kind":v.Kit55.IDS[id],"hp":900.,"max":900.,"id":id+4000,"staffed":true}
				objects.append(b)
				w.field.base_nodes.append(b)
			v=Plate.new()
			root.add_child(v)
			v.game=w
			v.z_index=4040
			v.district.init_for_frame(v)
			v.draw.connect(showcase)
		if j<2:v.animate(.016)
		v.queue_redraw()
		app.queue_redraw()
		for f in 4:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path+str(j)+".png")
	quit()
func showcase():
	v.draw_rect(Rect2(0,0,1280,720),Color("142238"))
	if board==2:
		for i in objects.size():
			var b=objects[i]
			var p=Vector2(110+212*(i%6),165+229*int(i/6))
			v.draw_rect(Rect2(p-Vector2(102,152),Vector2(203,219)),Color("354e62" if i%2 else "385569"))
			v.Kit55.draw(v,b.kind,p,202.,Color.WHITE,b)
			v.draw_string(v.font,p+Vector2(-96,54),v.label(b.kind),HORIZONTAL_ALIGNMENT_CENTER,192,17,Color("eafafa"))
	else:
		for i in 6:
			var id=[2,4,5,3,18,14][i]
			var e=w.scenery.filter(func(x):return x.art==id)[0]
			var p=Vector2(215+i%3*424,211+int(i/3)*352)
			e=e.duplicate(true)
			e.width=265.
			e.house.hp=.52*e.house.get("max",1000.)
			v.district.building(e,p+Vector2(0,41))
			v.draw_string(v.font,p+Vector2(-160,129),e.title,HORIZONTAL_ALIGNMENT_CENTER,320,18,Color("e1fcf9"))

