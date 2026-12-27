extends SceneTree
## Headless checks. No player session, save path or renderer required.
const Pose=preload("res://city/vehicle_pose.gd")
const Fleet=preload("res://city/fleet.gd")
var errors:=0

class PilotView extends Node:
	var game=self
	var s:Dictionary={"field":{"members":[{"job":9,"seat":0,"hp":20.}],"cars":[{"model":0,"dir":Vector2.RIGHT,"hp":175.,"p":Vector2.ZERO}],"riding":-1}}
	func screen(p:Vector2)->Vector2: return p

class Receiver:
	var bulbs:=0
	func draw_texture_rect(_tex,_rect,_tile,_color): pass
	func draw_circle(_pos,_radius,_color,_fill,_width,_aa): bulbs+=1

func check(ok:bool,why:String):
	if not ok:
		push_error(why)
		errors+=1

func _initialize(): call_deferred("run")

func run():
	var layer:=Pose.new()
	root.add_child(layer)
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/wear.json"))
	var lights:=Receiver.new()
	for id in 22:
		var car:={"model":id,"dir":Vector2.RIGHT,"p":Vector2.ZERO,"fly":id>=20}
		layer.update_pose(car,0,0.)
		var mesh:Mesh=layer.models[0].mesh
		var data:=mesh.surface_get_arrays(0)
		var tags:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		check(tags.size()==data[Mesh.ARRAY_VERTEX].size(),"metadata "+str(id))
		var rotating:=false
		var glass:=false
		for tag in tags:
			if tag.y>0.: rotating=true
			if tag.y== -1.: glass=true
		check(rotating==(id<20),"rotating assemblies "+str(id))
		check(glass==(id not in [12,13,14,17,18]),"cutaway "+str(id))
		car.p+=car.dir*Fleet.PPM[id]
		check(layer.matches(car,0,0.)==(id>=20),"ground displacement invalidates pose")
		layer.update_pose(car,0,0.)
		check(layer.travel.is_equal_approx(Vector2.ONE if id<20 else Vector2.ZERO),"metres "+str(id))
		for body in layer.models:
			check(body.mesh==mesh and body.material_override.get_shader_parameter("travel")==layer.travel,"colour and ink agree")
		car.p=Vector2.ZERO
		layer.update_pose(car,0,0.)
		check(layer.travel.is_zero_approx(),"reverse")
		car.dir=Vector2.DOWN
		layer.update_pose(car,0,0.)
		check(layer.travel.is_zero_approx(),"stationary")
		car.dir=car.dir.rotated(.18)
		car.p=car.dir*12.
		layer.update_pose(car,0,0.)
		check((layer.travel.x>layer.travel.y)==(id<20),"different inner wheel distance")
		var prev:=layer.travel
		layer.update_pose(car,2,.02)
		check(layer.travel==prev,"damage keeps roll")
		var before:=lights.bulbs
		Fleet.running_lights(lights,car,Vector2.ZERO,Vector2.DOWN,0.,1,true,false,0.)
		Fleet.running_lights(lights,car,Vector2.ZERO,Vector2.UP,0.,1,true,true,0.)
		check(lights.bulbs-before==6,"night, reverse and navigation lamps "+str(id))
		for stage in 5:
			var path:=Fleet.Wear.PATH%[id,stage] if stage else Fleet.ATLAS%id
			var image:=Image.new()
			check(image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK,"read atlas "+path)
			if not stage:
				check(image.get_size()==Fleet.CELL*Vector2i(8,1),"parked atlas "+str(id))
				continue
			var n:=0
			for rect in manifest[path]:
				check(int(rect[0])==n and rect[4]<=image.get_height(),"crop "+path)
				n+=int(rect[3])
			check(manifest[path].size()==8 and n==image.get_width(),"atlas width "+path)
	check(Fleet.power(3,1,0.)==0. and Fleet.power(2,-1,0.)<Fleet.power(2,1,0.),"damaged lights")
	var view:=PilotView.new()
	root.add_child(view)
	var fleet:=Fleet.new()
	fleet.prepare_pilots(view,Pose)
	var crew_car:Dictionary=view.s.field.cars[0]
	crew_car.p.x=43.
	fleet.prepare_pilots(view,Pose)
	check(fleet.pilot_views[0].travel.is_equal_approx(Vector2.ONE),"pilot wheel travel")
	crew_car.p.x=4086.
	fleet.last_visible[0]-=92
	fleet.prepare_pilots(view,Pose)
	check(fleet.pilot_views.is_empty(),"release off-screen pilot viewport")
	view.queue_free()
	layer.queue_free()
	await process_frame
	print("CARS55 models=22 ground=20 air=2 parked_cels=176 damage_cels=704 errors=",errors)
	quit(1 if errors else 0)

