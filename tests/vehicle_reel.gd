extends SceneTree
## Replays keyboard and mouse input in the real driving demo, including
## four right-angle turns. Runs headless, or with --write-movie for review.
class Run extends "res://tests/field_driver.gd":
	var instruction=""
	var keys=""
	func hud():
		super.hud()
		if page!="play" or instruction=="": return
		var x=373
		var y=639
		rect(x,y,534,51,Color("0a1928ed"))
		rect(x,y,4,51,MINT)
		txt(x+21,y+33,keys,18,GOLD,true)
		rect(x+109,y+11,1,29,Color("405061"))
		txt(x+131,y+33,instruction,17,PALE,true)

var app
var w
var car
var tick=0
var phase=0
var bend:=-1
var crash=-1
var failures=0
var max_accel=0.
var max_side=0.
var prev_delta=Vector2.ZERO
var before_repair=0.
var was_hit=false

func _initialize(): call_deferred("begin")

func begin():
	app=Run.new()
	root.add_child(app)
	app.set_process(false)
	app.tour.start(app,true)
	app.field_ui.collapsed=true
	app.view.muted=false
	app.field_ui.toast("")
	w=app.sim
	car=w.s.field.cars[w.s.field.riding]
	app.point(Vector2(934,349))

func caption(hotkey:String,note:String,keys:=[]):
	app.keys=hotkey
	app.instruction=note
	app.pressed_keys=keys

func expect(ok:bool,note:String):
	if not ok:
		push_error(note)
		failures+=1

func _process(_delta):
	if app==null or w==null: return false
	tick+=1
	if tick==1: caption("警车","中央大桥    /    驾驶与碰撞测试")
	if tick==45:
		phase=1
		caption("W","沿斜向车道过桥，观察车头和路面标线",[KEY_W])
	if phase>=1 and phase<=4:
		var corners:=[car.p.x>=1120.,car.p.y>=1230.,car.p.x<=80.,car.p.y<=320.]
		if bend<0 and corners[phase-1]: bend=0
		if bend==20:
			var notes:=["沿东岸大道直行","沿东港大桥返回西岸","往北开往下一路口","第二次过桥，测试高速碰撞"]
			caption("W",notes[phase-1],[KEY_W])
			bend=-1
			phase+=1
		elif bend>=0:
			# A player can take a right angle at full throttle without pulsing W.
			caption("W + D","向右转弯，保持油门",[KEY_W,KEY_D])
			bend+=1
	if phase==5 and car.hp<175.:
		phase=6
		crash=tick
		print("CONTACT tick=",tick," p=",car.p," hp=",car.hp," other=",w.s.field.cars.back().hp)
		caption("W","撞车后继续按住油门，检查耐久变化",[KEY_W])
	if crash>=0:
		match tick-crash:
			53:
				expect(car.hp==153. and w.s.field.cars.back().hp==153.,"single impact")
				app.press_key(KEY_V)
				caption("V","下车，从侧面靠近车身")
			82: caption("S + A","步行被车身挡住",[KEY_S,KEY_A])
			131:
				expect(w.s.field.riding<0 and w.Driving.clearance(car,w.s.player)>=19.99,"walk through vehicle")
				caption("W + D","退开准备射击",[KEY_W,KEY_D])
			159: caption("左键","实弹命中车身，观察血条")
			173: app.mouse(MOUSE_BUTTON_LEFT,true,w.screen(car.p)-w.aim_offset)
			209:
				app.mouse(MOUSE_BUTTON_LEFT,false,Vector2(897,308))
				was_hit=car.hp<153. and car.hp>0.
				print("FIRED hp=",car.hp," player ",w.s.player)
			236:
				before_repair=car.hp
				caption("L","就近维修，更换车辆也可在这里操作")
				app.press_key(KEY_L)
			274:
				if DisplayServer.get_name()=="headless": w.field.vehicle(2)
				else: app.click_at(Vector2(1187,211))
			316:
				app.press_key(KEY_L)
				caption("V","维修后重新上车")
				app.press_key(KEY_V)
	var prev:Vector2=car.p
	var origin:Vector2=w.screen(Vector2.ZERO)
	app.step()
	if phase>0 and phase<6:
		var shift:Vector2=origin-w.screen(Vector2.ZERO)
		max_accel=maxf(max_accel,shift.distance_to(prev_delta))
		max_side=maxf(max_side,absf((car.p-prev).cross(car.dir)))
		prev_delta=shift
	if tick%120==0: print("LOOP tick=",tick," phase=",phase," p=",car.p," hp=",car.hp)
	if tick>=1580 or (crash>=0 and tick>=crash+375):
		expect(crash>=0 and phase==6,"loop completion")
		expect(max_side<.001 and max_accel<2.25,"steering slip or camera discontinuity")
		expect(was_hit and car.hp>before_repair and w.s.field.riding>=0,"shoot, repair, re-board")
		print("DRIVE_REEL frames=",tick," slip=",max_side," max camera acceleration=",max_accel," hp=",car.hp," errors=",failures)
		quit(1 if failures else 0)
	return false
