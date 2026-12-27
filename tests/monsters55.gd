extends SceneTree
const Cast=preload("res://rift/cast55.gd")
class Stage extends "res://painter.gd":
	var done=false
	var picked=0
	func sample(u,p:Vector2):
		reticle.begin(Transform2D.IDENTITY)
		draw_enemy(u,p)
		assert(reticle.count==1)
		var f=reticle.frames[0]
		assert(f.feet==p)
		var found=false
		for j in range(1,16):
			for k in range(1,16):
				var cursor:Vector2=f.dst.position+f.dst.size*Vector2(j,k)/16.
				var hit=reticle.pick(cursor)
				if hit.is_empty():continue
				assert(hit.unit.uid==u.uid)
				assert(hit.offset==cursor-p)
				found=true
				break
			if found:break
		assert(found)
		picked+=1
	func tag(_p:Vector2,_msg:String,_color:Color,_ratio:float=-1,_important:=false):pass
	func _draw():
		picked=0
		draw_rect(Rect2(0,0,1280,1010),Color("1b2534"))
		for col in [[0,480,"移动   /   06"],[480,320,"攻击   /   04"],[800,160,"受击   /   02"],[960,320,"死亡   /   04"]]:
			draw_string(font,Vector2(col[0],24),col[2],HORIZONTAL_ALIGNMENT_CENTER,col[1],16,Color("9ddce5"))
		for n in 7:
			var u=game.crowd.units[n]
			var y=104+n*63
			if n%2==1:draw_rect(Rect2(0,y-49,1280,63),Color("273447"))
			for j in 16:
				var p=Vector2(42+j*80,y)
				if j>=12:
					reticle.begin(Transform2D.IDENTITY)
					var corpse=game.s.field.fallen[n]
					corpse.left=.78-(j-12)*.112
					rift_ink.body(self,corpse,p,true)
					assert(reticle.count==0)
					continue
				u.step=(j+.1)/1.5
				u.attack=.28-(j-6)*.07-.01 if j>=6 and j<10 else 0.
				u.flash=[.09,.03][j-10] if j>=10 else 0.
				sample(u,p)
				assert(int(reticle.frames[0].src.position.x/224.)==j)
		for j in [6,10,12]:draw_line(Vector2(j*80,0),Vector2(j*80,516),Color("63768b"))
		for j in 21:
			var u=game.crowd.units[7+j]
			u.wind=1.
			u.cast=.28
			u.dir=Vector2.LEFT if j%2 else Vector2.RIGHT
			var p=Vector2(-1000,0) if j<12 else Vector2(126+(j-12)%5*250,704+int((j-12)/5)*250)
			if j>=12:
				draw_string(font,p+Vector2(-120,28),game.rift.book[j+6].name+"  /  "+game.rift.book[j+6].skill,HORIZONTAL_ALIGNMENT_CENTER,240,16,Color("9ddce5"))
			sample(u,p)
		done=true
func _initialize():call_deferred("run")
func run():
	var mask:BitMap=load("res://hero/masks/cast55.res")
	assert(mask.get_size()==Vector2i(3584,2288))
	for row in 11:
		for j in 16:
			var p:=Vector2i(Cast.cell(row,j).position)
			var found=false
			for y in range(0,208,7):
				for x in range(0,224,7):
					if mask.get_bitv(p+Vector2i(x,y)):found=true
			assert(found)
	var w=preload("res://world.gd").new()
	w.start(715,[0,1,2],[600,0,0,0])
	w.crowd.units.clear()
	w.s.field.fallen.clear()
	w.crowd.spawn(Vector2.ZERO,0,false)
	w.crowd.units[0].dir=Vector2(1,-1)
	w.rift.die(w,w.crowd.units[0])
	for i in 27:
		w.rift.spawn(w,Vector2.ZERO,i,false)
		var u=w.crowd.units.back()
		u.dir=Vector2.LEFT if i%2 else Vector2.RIGHT
		if i<6:w.rift.die(w,u)
	var vp=SubViewport.new()
	vp.size=Vector2i(1280,1010)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var v=Stage.new()
	v.reticle=preload("res://hero/reticle.gd").new()
	vp.add_child(v)
	v.attach(w)
	v.invader_fx.charge_bounds.size.y=1160.
	v.queue_redraw()
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("MASK 176, SAMPLES ",v.picked," DONE ",v.done)
	quit(0 if v.done and v.picked==105 else 1)

