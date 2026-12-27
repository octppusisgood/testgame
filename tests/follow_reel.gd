extends SceneTree
## Replays the same commands over the central bridge on both builds.
var app
var frame:=0
var steps:=0
var moving:=0
var peak:=0.
var max_gap:=0.
var prev=Vector2.ZERO
func _initialize(): call_deferred("begin")
func begin():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.set_process(false)
	app.tour.start(app,false,false,true)
	var w=app.sim
	app.field_ui.toast("")
	app.point(Vector2(910,510))
	prev=w.s.field.members[2].p

func _process(_dt):
	if app==null: return false
	frame+=1
	match frame:
		18: app.pressed_keys=[KEY_S,KEY_D]
		199: app.pressed_keys=[]
		246:
			app.point(Vector2(300,213))
			app.pressed_keys=[KEY_W,KEY_A,KEY_SHIFT]
		347: app.pressed_keys=[]
		407: app.pressed_keys=[KEY_S,KEY_D,KEY_CTRL]
		495: app.pressed_keys=[]
	app.step()
	var w=app.sim
	var m=w.s.field.members[2]
	var distance:float=m.p.distance_to(prev)
	if frame>=42 and frame<162:
		steps+=int(distance>.001)
		peak=maxf(peak,distance)
		moving+=int(m.get("moving",false))
	max_gap=maxf(max_gap,m.p.distance_to(w.s.player))
	if frame in [18,90,199,238,347,406,495]:
		print("FOLLOW ",frame," player=",w.s.player," member=",m.p," gap=",snappedf(m.p.distance_to(w.s.player),.01))
	prev=m.p
	if frame==540:
		print("FOLLOW_REEL 120 straight ticks: movement=",steps," gait=",moving," largest_step=",peak," max_gap=",max_gap)
		quit(0 if steps==120 and moving==120 and peak<4. and max_gap<100. else 1)
	return false
