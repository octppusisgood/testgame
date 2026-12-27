extends SceneTree
# Deterministic turntable with ground lines in metres. Each frame is one physics tick.
func _initialize():call_deferred("run")
func run():
	var path:String=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var w=preload("res://world.gd").new()
	w.configure(false,true)
	w.start(1,[0,1,2],[])
	w.art_scale=w.City.FIGURE
	var rig=preload("res://hero/rig.gd").new()
	root.add_child(rig)
	rig.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var position=Vector2.ZERO
	var board=Image.create_empty(1200,540,false,Image.FORMAT_RGB8)
	var duration=256
	var scale=768./rig.S
	var max_span=0.
	var contact_error=0.
	var points={}
	var samples=0
	for frame in duration:
		var angle=0.
		if frame>=94: angle=lerpf(0.,PI/2.,smoothstep(94.,118.,float(frame)))
		if frame>=150: angle=lerpf(PI/2.,-PI/4.,smoothstep(150.,186.,float(frame)))
		var ray=Vector2.from_angle(angle)
		var move=Vector2(ray.x,ray.y*.5)
		w.s.player=Vector2.ZERO
		w.s.tick+=1
		w._move(1./60.,{"sprint":frame>=11 and frame<221,"move":move.normalized() if frame>=5 and frame<227 else Vector2.ZERO,"aim":move*300.-w.aim_offset,"fire":frame in [234,244]})
		position+=w.iso(w.s.player)*Vector2(1,2)/(76.*w.art_scale)
		w.s.time=w.s.tick/60.
		rig.update_character(w)
		for i in [-1,1]:
			var ankle=rig.poses[rig.ids["boot"+str(i)]].origin
			var hip=rig.poses[rig.ids["thigh"+str(i)]].origin
			max_span=maxf(max_span,ankle.distance_to(hip))
			if frame>38 and frame<93 and ankle.y<.126:
				var pt=Vector2(ankle.x,ankle.z)+position
				if points.has(i):
					contact_error+=pt.distance_to(points[i])
					samples+=1
				points[i]=pt
			else:points.erase(i)
		await RenderingServer.frame_post_draw
		var img=rig.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var card=Image.create_empty(640,600,false,Image.FORMAT_RGBA8)
		card.fill(Color("253644"))
		var center=Vector2i(320,489)
		card.fill_rect(Rect2i(0,307,640,293),Color("304652"))
		for x in 4:
			var xx=floori(fposmod(center.x-position.x*scale,scale)+x*scale)
			card.fill_rect(Rect2i(xx,307,1,293),Color("425965"))
		for y in 4:
			var yy=floori(fposmod(center.y-position.y*scale*.5-307,scale*.5)+y*scale*.5+307)
			card.fill_rect(Rect2i(0,yy,640,1),Color("425965"))
		for k in 16:
			for yy in range(-17+k,18-k):
				var dx=floori(sqrt(1.-pow(float(yy)/(18-k),2))*(108-k*4))
				card.fill_rect(Rect2i(center+Vector2i(-dx,yy),Vector2i(dx*2,1)),Color("243944").darkened(.017*k))
		card.blend_rect(img,Rect2i(Vector2i(rig.foot)-center,Vector2i(640,600)),Vector2i.ZERO)
		card.convert(Image.FORMAT_RGB8)
		card.save_jpg(path+"%03d.jpg"%frame,.976)
		if frame>=42 and frame<72 and frame%3==0:
			card.resize(288,270,Image.INTERPOLATE_LANCZOS)
			var index=int((frame-42)/3)
			board.blit_rect(card,Rect2i(24,0,240,270),Vector2i(index%5*240,int(index/5)*270))
	board.save_png(path+".png")
	print("max leg span ",max_span," mean contact slide per frame ",contact_error/maxi(1,samples)," samples ",samples)
	quit()
