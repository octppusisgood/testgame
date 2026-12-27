extends SceneTree
# Render every view against a transparent background. Ignore drop shadows so
# they cannot hide a floating boot or inflate the measured sprite height.
class Sheet extends "res://painter.gd":
	var frame:=0
	var airborne:=false
	var actions=["idle","walk","run","side","back","sneak"]
	func shadow(_p:Vector2,_size:float,_alt:float=0.0):
		pass
	func _draw():
		var s=game.s
		s.phase=(frame+.01)*PI*.5
		for row in 4:
			var id:=row+(4 if airborne else 0)
			s.air=.36 if id==6 else .0
			s.land=.1 if id==7 else .0
			s.height=40. if id==6 else .0
			s.motion=actions[id] if id<6 else "idle"
			s.duck=1. if id==5 else 0.
			s.aiming=id in [0,3,4,6]
			for i in 8:
				s.face=game.ground(Vector2.from_angle(i*PI/4)).angle()
				draw_hero(Vector2(80+i*160,160+row*180+s.height))

func _initialize():
	call_deferred("run")

func run():
	root.transparent_bg=true
	var v=Sheet.new()
	var sim=preload("res://world.gd").new()
	sim.start(1,[0,1,2],[0,0,0,0])
	root.add_child(v)
	v.mode(false)
	v.attach(sim)
	var heights=[]
	var count:=0
	var errors:=0
	var worst:=0
	var max_change:=0
	for part in 2:
		v.airborne=part==1
		for frame in 4:
			v.frame=frame
			v.queue_redraw()
			await RenderingServer.frame_post_draw
			var screen=root.get_texture().get_image()
			if screen.get_size()!=Vector2i(1280,720):
				push_error("Run this test at 1280x720.")
				quit(1)
				return
			for j in 4:
				var action:=j+4*part
				for i in 8:
					var cell=screen.get_region(Rect2i(i*160,j*180,160,180))
					cell.convert(Image.FORMAT_RGBA8)
					var mask:=BitMap.new()
					mask.create_from_image_alpha(cell,.35)
					var floor_y:=-1
					var top:=180
					for y in 180:
						for x in 160:
							if mask.get_bit(x,y):
								top=mini(top,y)
								floor_y=y+1
								break
					var height:=floor_y-top
					var gap:=absi(floor_y-160)
					worst=maxi(worst,gap)
					if frame==0 and action==0: heights.append(height)
					var difference:=absi(height-heights[i]) if action in [0,1,2] else 0
					max_change=maxi(max_change,difference)
					if gap>3 or difference>10 or height<66:
						print("alert action=",action," facing=",i," frame=",frame," height=",height," baseline=",floor_y," standing=",heights[i])
						errors+=1
					count+=1
	print("renders=",count," worst baseline offset=",worst," max upright height deviation=",max_change," errors=",errors)
	quit(1 if errors else 0)
