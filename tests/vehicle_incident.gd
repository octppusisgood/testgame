extends SceneTree
## 60 Hz control replay. One continuous run, with F11 used to demonstrate
## the same damage pipeline as ordinary attacks and collisions.
class Demo extends "res://tests/field_driver.gd":
	var label=""
	func hud():
		super.hud()
		if label=="" or page!="play": return
		rect(370,637,540,54,Color("0b1b2bed"))
		rect(370,637,4,54,GOLD)
		txt(394,671,"试驾",18,GOLD,true)
		rect(464,649,1,30,Color("445665"))
		txt(485,671,label,18,PALE,true)
var a
var car
var stopped:=Vector2.ZERO
var tick:=0
var failures:=0
func _initialize(): call_deferred("run")
func run():
	a=Demo.new()
	root.add_child(a)
	a.set_process(false)
	a.action("drive_demo")
	a.press_key(KEY_F12)
	a.field_ui.collapsed=true
	a.view.muted=false
	a.field_ui.toast("")
	a.point(Vector2(960,490))
	car=a.sim.s.field.cars[a.sim.s.field.riding]
func check(ok:bool):
	if not ok:
		failures+=1
		push_error("Incident replay failed at tick %d"%tick)
func _process(_delta):
	if car==null: return false
	tick+=1
	match tick:
		1: a.label="路灯碰撞     按住 W 直行"
		58: a.pressed_keys=[KEY_W]
		135:
			stopped=car.p
			check(car.hp==155.)
			a.label="手动转向     松开 W，按 D 向右转"
			a.pressed_keys=[KEY_D]
		191:
			a.label="驶离路灯     松开 D，按 W 前进"
			a.pressed_keys=[KEY_W]
		246:
			a.pressed_keys=[]
			check(car.p.distance_to(stopped)>100. and car.hp==155.)
			a.label="轻度损坏     玻璃开裂，车头变形"
		300,420,555:
			a.press_key(KEY_F11)
			a.field_ui.toast("")
			if tick==300:
				check(car.hp==84.)
				a.label="中度损坏     护板撕开，引擎起火"
			elif tick==420:
				check(car.hp>0. and car.hp<32.)
				a.label="严重损坏     火势扩大，冒出浓烟"
			else:
				check(car.hp==0. and a.sim.s.field.riding<0)
				a.label="耐久耗尽     车辆爆炸，驾驶员离车"
		624: a.pressed_keys=[KEY_W,KEY_D]
		660: a.pressed_keys=[]
		687: a.label="车辆残骸     余火逐渐熄灭，残骸保留"
	a.step()
	if tick==1035:
		check(car.hp==0. and a.sim.s.field.cars.has(car) and a.sim.s.time-car.wreck_at>7.)
		print("INCIDENT frames=",tick," failures=",failures," wreck=",car.p)
		quit(1 if failures else 0)
	return false

