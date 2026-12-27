extends SceneTree
## Read back the actual end of each weapon. Socket positions alone cannot catch
## a front-facing bore painted on an otherwise correct rear-facing barrel.
const World=preload("res://world.gd")
const Art=preload("res://armament.gd")
const FOOT=Vector2(640,390)
const SETS=[
	["背身","正面",6,2,"idle",false,false],
	["左后方","右后方",5,7,"idle",false,false],
	["背身消音器","正面消音器",6,2,"walk",true,false],
	["背身开火","正面开火",6,2,"idle",false,true],
	["起跳","落地",6,6,"air",false,false],
]
class Actor extends "res://painter.gd":
	var shooting=false
	func _draw():
		draw_hero()
		if shooting: ink.draw_ink(self)
class Board extends Node2D:
	var group
	var font=SystemFont.new()
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("101d29"))
		font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei"])
		for row in 2:
			var y=12+row*354
			draw_string(font,Vector2(23,y+26),group[row],HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("ffca51"))
			draw_line(Vector2(161,y+20),Vector2(1255,y+20),Color("38505f"),1.)
			for j in 6:
				var x=12+j*210
				draw_rect(Rect2(x,y+41,205,300),Color("334559") if j%2==0 else Color("2a3c50"))
				draw_string(font,Vector2(x,y+326),["手枪","冲锋枪","霰弹枪","步枪","狙击枪","重机枪"][j],HORIZONTAL_ALIGNMENT_CENTER,205,17,Color("edf3e8"))
func _initialize(): call_deferred("run")
func has_bore(pixels:Image,pt:Vector2)->bool:
	# The front plate has a dark center enclosed by the bright metal rim.
	var rim=0
	var inner=0
	var scale=Vector2(pixels.get_size())/Vector2(1280,720)
	for j in 24:
		var ray=Vector2.from_angle(TAU*j/24.)
		var c=pixels.get_pixelv(Vector2i((pt+ray*4.7)*scale))
		var center=pixels.get_pixelv(Vector2i((pt+ray*2.)*scale))
		if c.r>.25 and c.g>.30 and c.b>.36 and c.b-c.r>.06: rim+=1
		if center.r<.12 and center.g<.14 and center.b<.21: inner+=1
	return rim>=10 and inner>=16
func run():
	var board=Board.new()
	board.group=SETS[0]
	root.add_child(board)
	var actors=[]
	for j in 12:
		var w=World.new()
		w.start(1,[0,1,2],[90,20,5,5])
		w.field.arm()
		w.field.equip(j%6)
		w.s.field.armor=0
		w.s.field.swap_at=-100.
		var actor=Actor.new()
		actor.scale=Vector2(2,2)
		actor.position=Vector2(115+210*(j%6),299+354*int(j/6))-FOOT*2.
		root.add_child(actor)
		actor.mode(false)
		actor.attach(w)
		actors.append(actor)
	var failures=0
	var count=0
	for k in SETS.size():
		var setup=SETS[k]
		board.group=setup
		board.queue_redraw()
		for j in 12:
			var v=actors[j]
			var w=v.game
			var s=w.s
			var d=s.field
			var index=j%6
			var row=int(j/6)
			var ray=Vector2.from_angle(setup[2+row]*PI*.25)
			s.face=w.ground(ray).angle()
			s.aiming=true
			s.motion=setup[4] if setup[4]!="air" else "idle"
			s.phase=1.7
			s.air=.1 if k==4 and row==0 else 0.
			s.land=.13 if k==4 and row==1 else 0.
			s.time=2.
			s.height=0.
			d.mods[index][2]=setup[5]
			v.shooting=setup[6]
			v.ink.reset()
			d.fired_id=-1
			if v.shooting:
				d.fired_id=index
				d.fired_at=s.time-Art.DELAY[index]*.6
				d.fire_vec=ray
				v.ink.bang(w,false)
			v.queue_redraw()
		await RenderingServer.frame_post_draw
		var pixels=root.get_texture().get_image()
		var suffix="_before" if OS.get_cmdline_user_args().has("--baseline") else ""
		pixels.save_png("user://muzzle_%d%s.png"%[k,suffix])
		for j in 12:
			var v=actors[j]
			var row=int(j/6)
			var direction=setup[2+row]
			var look=Vector2.from_angle(direction*PI*.25)
			if v.gun_axis.dot(look)<.9:
				print("axis mismatch ",k," ",j)
				failures+=1
			var tip=v.to_global(v.barrel)
			# The front pistol is partly covered by the gripping hand.
			var inspect=not v.shooting and (direction!=2 or j%6>=2 or k==2)
			if inspect and has_bore(pixels,tip)!=(direction==2):
				print("bore mismatch ",k," ",j)
				failures+=1
			count+=1
	print("muzzle samples ",count," failures ",failures)
	quit(1 if failures else 0)
