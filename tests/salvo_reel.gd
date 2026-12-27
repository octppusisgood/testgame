extends SceneTree
## Offline visual check. Pose the same game renderer at a constant scale, including live muzzle math.
const Model=preload("res://camp/render.gd")
const Growth=preload("res://camp/imprint.gd")
const Names=preload("res://camp/upgrades.gd")
const IDS:=[2,8,5,22]
const INK:=Color("0a1620")
const PALE:=Color("e7f1f0")
const GOLD:=Color("ffcd68")
const ICE:=Color("77e1de")
const MUT:=Color("c494ff")
class Plate extends "res://painter.gd":
	func _draw():pass
var board
var app
var cursor:=0
func _initialize():call_deferred("run")
func run():
	var dir:String=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	DirAccess.make_dir_recursive_absolute(dir)
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.profile_root="user://salvo_reel/"+str(OS.get_process_id())
	app.load_mode("normal")
	app.action("enter")
	app.action("new")
	app.go("play")
	app.sim.s.field.freeze=true
	board=Plate.new()
	root.add_child(board)
	board.game=app.sim
	board.z_index=4010
	board.draw.connect(redraw)
	for j in 5:await RenderingServer.frame_post_draw
	for j in frame_count():
		cursor=j
		board.queue_redraw()
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		if keep_frame(j):img.save_png(dir+"/frame%d.png"%j)
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(dir+"/%03d.jpg"%j,.971)
	print("SALVO_REEL ",frame_count())
	quit()
func frame_count():return 420
func keep_frame(j):return j in [16,192,318,388]
func redraw():
	var v=board
	var w=app.sim
	var level:=mini(5,cursor/60)
	var phase:=4 if cursor>=360 else 0
	var elapsed:=cursor%60
	var accent:=MUT if phase else GOLD
	w.s.time=4.+cursor/30.
	v.draw_rect(Rect2(0,0,1280,720),INK)
	v.draw_rect(Rect2(26,23,7,47),accent)
	v.txt(Vector2(49,49),"位面入侵保卫战",29,PALE)
	v.txt(Vector2(50,71),"营 地 防 线     /     火 力 装 备",14,ICE)
	for i in 6:
		var x:=478+i*95
		v.draw_rect(Rect2(x,30,87,34),accent if level==i else Color("233847"))
		v.txt(Vector2(x+19,54),"初 始" if i==0 else "%d  级"%i,18,INK if i==level else PALE)
	v.txt(Vector2(1076,54),"完全异化" if phase else "常规形态",19,accent)
	for i in 4:
		var left:=26+(i%2)*619
		var top:=92+(i/2)*284
		v.draw_rect(Rect2(left,top,609,274),Color("1b3447") if not phase else Color("28284a"))
		for j in range(-4,9):
			var x:=left+j*74
			for sign in [-1,1]:
				var a:=maxf(left,x-244.)
				var b:=minf(left+609,x+244.)
				if b>a:
					v.draw_line(Vector2(a,top+137+(a-x)*.5*sign),Vector2(b,top+137+(b-x)*.5*sign),Color(.48,.78,.94,.062),1.,true)
		var id:int=IDS[i]
		var key=w.cfg.builds[id][0]
		var obj={"id":id,"kind":key,"up":level,"imprint":Growth.Rules.rules.thresholds[phase]}
		var pos:=Vector2(left+312,top+196)
		var heading:=4
		if elapsed<10:heading=roundi(1+3.*elapsed/10.)
		elif elapsed>49:heading=roundi(4.-3.*(elapsed-49)/10.)
		var facing:=Model.Salvo.forward(heading)
		var pulse:=elapsed-13
		if id==8 and pulse>=0:pulse%=7
		elif id==2 and pulse>=0:pulse%=15
		var age:=clampf(pulse/30.,0.,2.) if pulse>=0 and elapsed<50 else 3.
		w.defense_shots[id]=[w.s.time-age,facing.normalized(),facing.normalized()*244.]
		v.draw_rect(Rect2(left+18,top+20,41,25),accent)
		v.txt(Vector2(left+27,top+39),"%02d"%(i+1),16,INK)
		v.txt(Vector2(left+18,top+84),w.cfg.builds[id][1],25,PALE)
		v.txt(Vector2(left+18,top+112),Names.STYLES[key][level],17,ICE)
		var count=Model.Salvo.Ports.OUTLETS[id][level].size()
		v.txt(Vector2(left+18,top+228),"%02d"%count,34,accent)
		v.txt(Vector2(left+75,top+228),"发射筒" if id==5 else "炮管" if id==22 else "枪管",16,PALE)
		for j in count:
			var t=age-j*Model.Salvo.STEP[id]
			v.draw_rect(Rect2(left+18+j*17,top+240,13,6),accent if t>=0. and t<.112 else Color("4d7187"))
		Model.draw(v,id,pos,Model.width(id)*77./Model.PPM,Color.WHITE,obj,true)
	v.draw_rect(Rect2(26,670,1228,3),Color("233746"))
	v.draw_rect(Rect2(26,670,1228.*(cursor+1)/420,3),accent)
	v.txt(Vector2(26,700),"结构升级  /  各级使用同一比例     ·     炮口分组轮射",16,PALE)
	v.txt(Vector2(960,700),"3 级解锁异化    /    5 级满级",16,ICE)

