extends SceneTree
const Model=preload("res://camp/render.gd")
const Growth=preload("res://camp/imprint.gd")
class Plate extends "res://painter.gd":
	func _draw():pass
var app
var board
var index:=0
var tier:=0
func _initialize():call_deferred("run")
func run():
	var dir:String=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	DirAccess.make_dir_recursive_absolute(dir)
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://test_grounds_"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("build")
	preload("res://camp/training.gd").prepare(app)
	app.sim.s.field.energy=88.
	app.sim.s.time=24.75
	app.sim.s.tick=1485
	app.sim.s.field.freeze=true
	app.sim.note_time=0.
	app.field_ui.feedback_left=0.
	app.sim.s.field.free=false
	app.point(Vector2(745,405))
	app.step(2)
	app.view.animate(.016)
	app.view.queue_redraw()
	app.queue_redraw()
	for j in 6:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir+"/field.png")
	app.click_at(Vector2(560,660))
	app.step(1)
	print("CARD ",app.sim.s.field.energy," ",app.sim.core().imprint)
	app.sim.s.field.warehouse[1]=75
	app.action("maint",1)
	app.point(Vector2(746,405))
	app.step(2)
	app.queue_redraw()
	for j in 3:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir+"/upgrade.png")
	app.click_at(Vector2(935,660))
	app.step(2)
	print("UPGRADE ",app.sim.s.field.warehouse[1]," ",app.sim.s.buildings[2].up)
	app.go("play")
	board=Plate.new()
	root.add_child(board)
	board.game=app.sim
	board.z_index=4010
	board.draw.connect(redraw)
	for j in 96:
		index=j%24
		tier=[0,3,4,5][j/24]
		board.queue_redraw()
		for frame in 2:await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image().get_region(Rect2i(0,0,1280,400))
		img.save_png(dir+"/%02d_%d.png"%[index,tier])
	print("GALLERY 24 x 18")
	quit()
func redraw():
	var v=board
	app.sim.s.time=24.75
	var spec=app.sim.cfg.builds[index]
	v.draw_rect(Rect2(0,0,1280,720),Color("0e1e2e"))
	v.txt(Vector2(24,41),"位面入侵保卫战     /     %02d     /     %s"%[index+1,spec[1]],22,Color("e7f8ff"))
	v.txt(Vector2(928,39),("等级 %d    /    "%tier+Growth.EFFECT[spec[0]]+"    /    同比例") if tier else "建造升级    /    第 3 级解锁异化",16,Color("92dde7"))
	var m=Model.Size.METRES[index]
	var max_height:float=m[2]
	for j in range(1,6):max_height=maxf(max_height,Model.height(index,j)*Model.Size.UNITS[index])
	var k:float=min(81.,183./(.866*max_height+.16*(m[0]+m[1])),174./((m[0]+m[1])*.7071))
	var width:=251 if tier else 209
	for n in (5 if tier else 6):
		var x:=14+n*width
		var tone:Color=Growth.Rules.TINT[n] if tier else Color("ffc95a") if n>=3 else Color.WHITE
		v.draw_rect(Rect2(x,62,width-6,316),Color("263c56"))
		v.draw_rect(Rect2(x,315,width-6,63),Color("1a2c42"))
		var obj={"id":index+24,"kind":spec[0],"up":tier if tier else n,"imprint":Growth.Rules.rules.thresholds[n] if tier else 0}
		var p=Vector2(x+(width-6)*.5-(12 if index in [2,8,22] else 0),251)
		Model.draw(v,index,p,Model.width(index)*k/Model.PPM,Color.WHITE,obj,true)
		if not tier:
			v.txt(Vector2(x+14,342),"初始" if n==0 else "%d 级"%n,18,tone)
			if n==3:v.txt(Vector2(x+90,342),"解锁异化",16,Color("73ebe7"))
			elif n==5:v.txt(Vector2(x+129,342),"满级",16,tone)
			v.txt(Vector2(x+14,366),preload("res://camp/upgrades.gd").STYLES[spec[0]][n],15,Color("b9d3e6"))
			continue
		v.txt(Vector2(x+14,354),Growth.Rules.LABEL[n]+("异化" if n else "形态"),18,tone)
		v.txt(Vector2(x+162,354),"+%d%%"%(n*5) if n else "原型",17,tone)

