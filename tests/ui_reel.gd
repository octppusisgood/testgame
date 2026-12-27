extends SceneTree
## Recorded through the actual event path. Only the subtle cursor halo is added.
class Film extends "res://tests/field_driver.gd":
	var pulse=0
	var pulse_pos=Vector2.ZERO
	var callout=""
	var duration=0
	func hud():
		super.hud()
		var pt=cursor_pos
		if field_ui.over(pt):
			var poly=PackedVector2Array([pt,pt+Vector2(2,21),pt+Vector2(7,16),pt+Vector2(12,24),pt+Vector2(16,21),pt+Vector2(11,13),pt+Vector2(20,11),pt])
			draw_colored_polygon(poly,Color.WHITE)
			draw_polyline(poly,Color("071626"),1.8,true)
		if pulse>0:
			draw_arc(pulse_pos,9+(25-pulse)*.87,0,TAU,32,Color(GOLD,pulse/25.),3.,true)
		if duration>0:
			var box=Rect2(319,103,142,35)
			field_ui.plate(box)
			field_ui.center(321,126,138,callout,15,GOLD,true)
	func ripple():
		pulse=25
		pulse_pos=cursor_pos
	func caption_key(message):
		callout=message
		duration=59
var app
var w
var frame=0
var stills=false
var photo=false
var plan=[
	[0,799,380],[40,353,663],[65,353,663],
	[111,304,621],[127,304,621],[171,428,362],[195,428,362],
	[237,424,691],[250,424,691],[313,994,691],[346,994,691],
	[381,285,566],[397,285,566],[425,317,621],[438,317,621],
	[483,625,450],[509,625,450],[537,563,481],[583,563,481],
	[610,631,628],[624,631,628],[668,525,419],[704,525,419],
	[739,1228,566],[754,1228,566],[785,632,669],[815,632,669],
	[861,947,346],[893,947,346],[924,789,352],[1035,781,357],
	[1071,1236,677],[1097,1236,677],[1132,814,334]]
func _initialize():
	call_deferred("start")
func start():
	app=Film.new()
	root.add_child(app)
	app.set_process(false)
	app.load_sample("base")
	stills=OS.get_cmdline_user_args().has("--frames")
	app.view.muted=stills
	app.running=""
	w=app.sim
	w.s.field.safe=true
	w.s.field.free=false
	w.s.field.parts=16
	w.s.field.armor=70
	w.actor().bag=[120,42,4,2]
	for box in w.s.boxes:
		if box.p.distance_to(w.s.player)<280: box.used=true
	w.s.field.grenades=1
	w.s.supply=40
	w.s.hunger=83
	w.s.hp=87
	app.go("play")
func wave(count,x):
	for i in count:
		var p=w.s.player+w.ground(Vector2(x+37*i,(-1 if i%2 else 1)*(8+i*6)))
		if not w.blocked(p):
			w.crowd.spawn(p,i%2,false)
			w.crowd.units.back().alert=9999.
func cursor(t):
	for i in range(1,plan.size()):
		var b=plan[i]
		if t<=b[0]:
			var prev=plan[i-1]
			return Vector2(prev[1],prev[2]).lerp(Vector2(b[1],b[2]),smoothstep(float(prev[0]),float(b[0]),float(t)))
	return Vector2(803,335)
func focus(only_left=false):
	var dist=INF
	var result=Vector2(812,325)
	for enemy in w.crowd.units:
		if enemy.hp<=0: continue
		var pt=w.screen(enemy.p)-Vector2(0,45)
		if pt.x<33 or pt.y<45 or pt.y>586 or (only_left and pt.x>856) or app.field_ui.over(pt): continue
		if dist>enemy.p.distance_to(w.s.player):
			result=pt
			dist=enemy.p.distance_to(w.s.player)
	return result
func _process(_dt):
	if not app: return false
	var t=frame
	frame+=1
	app.duration-=1
	app.pulse-=1
	var at=cursor(t)
	if t>=925 and t<1035: at=focus(true)
	if t>=1133: at=focus()
	app.point(at)
	if t in [53,122,188,389,433,502,554,618,686,747,805,877,1084]:
		app.ripple()
		app.click_at(at)
		print("click ",t," ",app.page," ",app.tab," ",app.view.placing," structures ",w.s.buildings.size()," ",w.note)
	if t==244: app.mouse(MOUSE_BUTTON_LEFT,true,at);app.ripple()
	if t==326: app.mouse(MOUSE_BUTTON_LEFT,false,at)
	if t==575:
		app.click_at(at,MOUSE_BUTTON_RIGHT)
		app.caption_key("右键    取消放置")
	if t==777: wave(4,356)
	if t in [925,1133]: app.mouse(MOUSE_BUTTON_LEFT,true,at)
	if t in [1035,1328]: app.mouse(MOUSE_BUTTON_LEFT,false,at)
	if t==1040: app.press_key(KEY_K);app.caption_key("K    收起武器")
	if t==1111: wave(9,369)
	if t==1220: wave(5,312)
	app.pressed_keys=[]
	if t>=773 and t<805: app.pressed_keys=[KEY_D]
	if t>=834 and t<866: app.pressed_keys=[KEY_S]
	if t>=903 and t<947: app.pressed_keys=[KEY_A]
	if t>=971 and t<1013: app.pressed_keys=[KEY_D]
	if t>=1112 and t<1161: app.pressed_keys=[KEY_W]
	if t>=1182 and t<1230: app.pressed_keys=[KEY_D]
	if t>=1250 and t<1303: app.pressed_keys=[KEY_S]
	if t==1153: app.press_key(KEY_SPACE)
	if t==1240: app.press_key(KEY_Z)
	app.step()
	if t==688: print("BUILD_RESULT ",w.s.buildings.map(func(b):return b.kind))
	if t==940: print("FIRE ",app.page," ",w.s.field.weapon," ",w.s.ammo," ",w.s.motion)
	if t==1086: print("COMPACT ",app.field_ui.collapsed)
	if t==1351: print("FINAL ",w.s.kills," ",app.page," ",w.s.field.weapon)
	if stills and t in [34,102,171,215,289,479,536,566,668,722,849,931,958,992,1165,1230,1265]: photo_after_draw(t)
	return t>=1352
func photo_after_draw(t):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://ui_demo_%d.png"%t)
