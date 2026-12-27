extends SceneTree
## Offline rendering of the live chassis viewport. Output filename follows --.
class Showcase extends Node2D:
	var game=self
	var s:Dictionary={"field":{"riding":0,"members":[],"cars":[]},"player":Vector2.ZERO,"height":0.,"time":.042,"vel":Vector2.RIGHT*73.}
	var art_scale:=1.
	var kick:=Vector2.ZERO
	var fleet=preload("res://city/fleet.gd").new()
	var layer
	var ink=preload("res://combat_ink.gd").new()
	func screen(p:Vector2)->Vector2: return p
	func iso(p:Vector2)->Vector2: return fleet.axis_on_map(p)
	func night()->bool: return true
	func _draw():
		if s.field.cars.is_empty(): return
		var car:Dictionary=s.field.cars[0]
		fleet.draw(self,car,Vector2(270,288 if car.fly else 227),layer)

func _initialize(): call_deferred("run")

func run():
	var layer:=preload("res://city/vehicle_pose.gd").new()
	root.add_child(layer)
	if OS.get_cmdline_user_args()[0].contains("car_light"):
		await lights(layer)
		return
	var sheet:=Image.create_empty(1440,978,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("151e30"))
	var ids:=[1,6,10,13,14,20,0,0,0]
	for j in ids.size():
		var stage:=maxi(j-6,0)
		layer.update_pose({"model":ids[j],"p":Vector2.ZERO,"dir":Vector2.from_angle(-.08 if j!=3 else -.21)},stage,0.)
		for f in 4: await RenderingServer.frame_post_draw
		var img:=layer.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var clip:=img.get_used_rect()
		if clip.size.x==0: quit(1);return
		img=img.get_region(clip)
		var factor:=minf(448./img.get_width(),290./img.get_height())
		img.resize(roundi(clip.size.x*factor),roundi(clip.size.y*factor),Image.INTERPOLATE_LANCZOS)
		var corner:=Vector2i((j%3)*480,floori(j/3.)*326)
		sheet.fill_rect(Rect2i(corner+Vector2i(3,3),Vector2i(474,320)),Color("354357") if j<6 else Color("46536a"))
		sheet.blend_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),corner+Vector2i(240,163)-img.get_size()/2)
	quit(sheet.save_png(OS.get_cmdline_user_args()[0]))

func lights(layer):
	var sheet:=Image.create_empty(1620,720,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("121d2a"))
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1080,720)
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var view:=Showcase.new()
	view.layer=layer
	view.scale=Vector2.ONE*2
	viewport.add_child(view)
	var ids:=[5,20,17,0,0,0]
	for j in ids.size():
		var stage:=maxi(j-2,0)
		var car:={"model":ids[j],"p":Vector2.ZERO,"dir":Vector2.from_angle(2.98 if j==2 else -.08),"fly":ids[j]==20,"hp":[1.,.8,.5,.1][stage]*view.fleet.max_hp(ids[j])}
		view.s.field.cars=[car]
		if j==2: view.s.vel=-car.dir*57.
		view.s.time=.04+.31*stage
		layer.update_pose(car,stage,0.)
		view.queue_redraw()
		for f in 4: await RenderingServer.frame_post_draw
		var img:=viewport.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(540,360,Image.INTERPOLATE_LANCZOS)
		var corner:=Vector2i((j%3)*540,floori(j/3.)*360)
		sheet.fill_rect(Rect2i(corner+Vector2i(3,3),Vector2i(534,354)),Color("283548"))
		sheet.blend_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),corner)
	quit(sheet.save_png(OS.get_cmdline_user_args()[0]))
