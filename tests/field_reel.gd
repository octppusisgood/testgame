extends SceneTree
## Scripted input for a recording in the regular game renderer.
## Nothing is written to live profiles or acceptance data.
class Footage extends "res://check.gd":
	var cursor_at:=Vector2.ZERO
	func hud():
		super.hud()
		draw_arc(cursor_at,10,0,TAU,22,Color("152231"),4.,true)
		draw_arc(cursor_at,10,0,TAU,22,Color.WHITE,2.,true)
		draw_circle(cursor_at,2,GOLD)
var app
var frames=0
var w
var s
var at=Vector2.ZERO
var point=Vector2.ZERO
func _initialize(): call_deferred("start")
func start():
	app=Footage.new()
	app.profile_root="user://trailer/field"
	app.test_root="user://trailer/field/sandbox/"
	root.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.group_id=1
	app.pick=0
	app.start_case()
	w=app.sim
	s=w.s
	w.crowd.units.clear()
	s.field.freeze=false
	s.field.safe=true
	s.field.armor=0
	s.field.riding=-1
	s.field.inside=-1
	for b in s.boxes:
		if b.p.distance_to(s.player)<300: b.used=true
	app.qa_help=0.
	app.running=""
	w.field.assign_slot(1,2)
	w.field.select_slot(0)
	w.note_time=.0
	app.just_saved=0.
	point=s.player+w.ground(Vector2(349.,0))
func wave(n:int,org:Vector2,step:Vector2):
	for i in n:
		var delta=w.ground(org+step*i)
		var pos=s.player+delta
		if w.blocked(pos): continue
		w.crowd.spawn(pos,i%2,false)
		w.crowd.units.back().alert=99.
func _process(_dt):
	if not app: return false
	var f=frames-60
	frames+=1
	app.queue_redraw()
	if f<0: return false
	if f>=900:
		if f==900:
			app.open_lab()
			app.action("bench_layout",3)
		if f in [955,1010,1065]:
			app.action("bench_gait",{955:2,1010:3,1065:6}[f])
			app.action("bench_turn",2)
		app.shooting.advance()
		return f>=1140
	if f==0:
		app.go("play")
		wave(5,Vector2(352,20),Vector2(54,-34))
	if f==170:
		w.field.switch_weapon()
		wave(5,Vector2(-285,-18),Vector2(-53,20))
	if f==300:
		w.field.assign_slot(0,3)
		w.field.swap_ammo()
		wave(6,Vector2(422,-35),Vector2(38,20))
	if f==466:
		w.field.assign_slot(1,4)
		wave(3,Vector2(-413,-62),Vector2(-55,31))
	if f==590:
		w.field.assign_slot(0,5)
		wave(8,Vector2(369,65),Vector2(35,-30))
	if f==716:
		w.field.assign_slot(1,7)
		wave(7,Vector2(-375,30),Vector2(-21,-13))
	if f==836:
		w.field.assign_slot(0,0)
		wave(2,Vector2(255,-8),Vector2(45,54))
	if f==285: w.field.dodge(w.ground(Vector2.RIGHT))
	if f==355: w.field.grenade(s.player+w.ground(Vector2(173,0)))
	var dir=Vector2.ZERO
	if f<44: dir=Vector2.RIGHT
	elif f<94: dir=Vector2.UP
	elif f<144: dir=Vector2.LEFT
	elif f>179 and f<225: dir=Vector2.DOWN
	elif f>225 and f<270: dir=Vector2.RIGHT
	elif f>316 and f<385: dir=Vector2.LEFT
	elif f>470 and f<542: dir=Vector2.DOWN
	elif f>558 and f<629: dir=Vector2.UP
	elif f>835: dir=Vector2.RIGHT
	var aim=Vector2(350 if f<170 or f>=300 and f<466 or f>=590 and f<716 or f>835 else -350,0)
	var nearest=INF
	for u in w.crowd.units:
		var dist=u.p.distance_to(s.player)
		if u.hp>0 and dist<nearest:
			aim=w.iso(u.p-s.player)
			nearest=dist
	var cmd={"move":dir,"jump":f==115 or f==636,"aim":aim-Vector2(0,54),"fire":f>42 and nearest<680. and f not in [170,300,466,590,716,836] and not (f>794 and f<838)}
	app.cursor_at=Vector2(640,390)+cmd.aim
	w.advance(1./60,cmd)
	app.view.animate(1./60)
	if f%60==0: print("field ",f," ",w.field.gun().name," ",s.motion," ",s.kills," ",s.player)
	return false
