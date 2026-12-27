extends SceneTree
const Model=preload("res://camp/render.gd")
class Plate extends "res://painter.gd":
	func _draw():pass
const ROWS=[[0,23,4,1,9,6],[2,8,5,22,7,10],[11,12,13,14,15,17],[3,16,18,19,20,21]]
var app
var w
var v
var board:=0
func _initialize():call_deferred("run")
func run():
	var path:String=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://camp_render/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	w=app.sim
	var s=w.s
	s.field.freeze=true
	w.crowd.units.clear()
	w.note_time=0.
	app.point(Vector2(899,428))
	app.step(2)
	for j in 5:await RenderingServer.frame_post_draw
	v=Plate.new()
	root.add_child(v)
	v.game=w
	v.z_index=4040
	v.draw.connect(showcase)
	for j in 4:
		board=j
		v.queue_redraw()
		for i in 2:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path+str(j)+".png")
	v.hide()
	app.go("build")
	app.queue_redraw()
	for i in 2:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path+"tray.png")
	quit()
func showcase():
	v.draw_rect(Rect2(0,0,1280,720),Color("101e2b"))
	v.txt(Vector2(23,36),"位面入侵保卫战     /     营地设施     +     "+["营地与防线","火力与侦察","供能与储存","生产与医疗"][board],21,Color("f0f6f6"))
	v.txt(Vector2(856,34),"统一比例     ·     每格 1 米     ·     含附件外廓     0%d / 04"%(board+1),15,Color("88ddd5"))
	for j in 6:
		var idx=ROWS[board][j]
		var top=Vector2(18+j%3*417,53+j/3*331)
		v.draw_rect(Rect2(top,Vector2(409,321)),Color("35485a"))
		v.draw_rect(Rect2(top+Vector2(0,268),Vector2(409,53)),Color("1d3041"))
		var pos:Vector2=top+Vector2(237,208)
		var k:float=Model.PPM*Model.Size.UNITS[idx]
		var dim=Model.Size.METRES[idx]
		var hero=top+Vector2(77,208)
		for n in range(-6,7):
			for a in [-.5,.5]:
				var y=n*30.9
				var lo=maxf(-230.,minf((-98.-y)/a,(54.-y)/a))
				var hi=minf(165.,maxf((-98.-y)/a,(54.-y)/a))
				if hi>lo:v.draw_line(pos+Vector2(lo,y+lo*a),pos+Vector2(hi,y+hi*a),Color("85b1c12a"),1.,true)
		v.draw_line(hero-Vector2(42,0),pos+Vector2(137,0),Color("7dd7cb77"),1.,true)
		v.draw_texture_rect(v.ink.bloom,Rect2(hero-Vector2(33,13),Vector2(66,26)),false,Color("04101ed9"))
		var rig=app.view.rig
		v.draw_texture_rect(rig.get_texture(),Rect2(hero-rig.foot*rig.DISPLAY*w.art_scale,Vector2(rig.size)*rig.DISPLAY*w.art_scale),false)
		var obj={"id":idx+401,"kind":w.cfg.builds[idx][0],"hp":100.,"max":100.}
		Model.draw(v,idx,pos,Model.width(idx),Color.WHITE,obj,true)
		v.txt(top+Vector2(17,28),"%02d"%[idx+1],17,Color("9cb8c8"))
		v.txt(top+Vector2(17,301),w.cfg.builds[idx][1],18,Color("eeffff"))
		v.txt(top+Vector2(190,301),"%.2f × %.2f × %.2f m"%dim,15,Color("84dace"))

