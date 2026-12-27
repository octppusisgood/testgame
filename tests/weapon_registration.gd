extends SceneTree
## Measure painted silhouettes at actual play scale and verify the muzzle in
## every view, including locomotion, jumping and the three slide cels.
const Art=preload("res://armament.gd")
class Plate extends Node2D:
	const A=preload("res://armament.gd")
	func _draw():
		for i in 9:
			var p=Vector2(200.+420.*(i%3),120.+int(i/3)*240.)
			var mat=Transform2D(0.,p).scaled_local(Vector2.ONE*A.held_scale(i)).translated_local(-A.CENTER[i])
			A.draw(self,i,mat)
class Sockets extends "res://painter.gd":
	var frames=0
	var issues=0
	var scale_id=0
	var motion=0
	func _draw():
		var s=game.s
		var d=s.field
		var stances=["idle","walk","side","back","run","sneak"]
		for y in 3:
			var i=scale_id*3+y
			game.field.equip(i)
			s.ammo=game.mag()
			d.swap_at=-1000.
			s.motion=stances[motion] if motion<6 else "idle"
			s.phase=1.34
			s.air=.45 if motion==6 else 0.
			s.land=.1 if motion==7 else 0.
			s.height=42. if motion==6 else 0.
			s.duck=1. if motion==5 else .0
			d.dash=[.34,.18,.05][motion-8] if motion>=8 else 0.
			for x in 8:
				var dir=Vector2.from_angle(x*PI/4)
				s.face=game.ground(dir).angle()
				d.dash_dir=Vector2.from_angle(s.face)
				var foot=Vector2(x*160+78,y*240+187)
				draw_hero(foot)
				if i<6 or i==7:
					var offset=barrel-foot+Vector2(0,s.height)
					if not offset.is_finite() or offset.length()>178. or absf(offset.x)>102 or gun_axis.dot(dir)<.91:
						issues+=1
						print("socket alert ",i," ",x," ",motion," ",offset)
				frames+=1
func _initialize(): call_deferred("measure")
func measure():
	root.transparent_bg=true
	var plate=Plate.new()
	root.add_child(plate)
	plate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var issues=0
	for i in 9:
		var region=image.get_region(Rect2i(i%3*420,int(i/3)*240,414,234))
		region.convert(Image.FORMAT_RGBA8)
		var mask=BitMap.new()
		mask.create_from_image_alpha(region,.35)
		var lo=region.get_width()
		var hi=-1
		for y in range(77,166):
			for x in range(100,303):
				if mask.get_bit(x,y):
					lo=mini(lo,x)
					hi=maxi(hi,x)
		var size=hi+1-lo
		var target=Art.STATURE*Art.LENGTH_RATIO[i]
		print("item ",i," side silhouette ",size," px / target ",snappedf(target,.1)," px")
		if absf(size-target)>2.5: issues+=1
	plate.queue_free()
	var v=Sockets.new()
	var w=preload("res://world.gd").new()
	w.start(1,[0,1,2],[0,0,0,0])
	w.field.arm()
	w.s.field.armor=0
	root.add_child(v)
	v.mode(false)
	v.attach(w)
	for i in 3:
		for motion in 11:
			v.scale_id=i
			v.motion=motion
			v.queue_redraw()
			await RenderingServer.frame_post_draw
	print("view samples ",v.frames," socket errors ",v.issues," scale errors ",issues)
	quit(1 if issues+v.issues else 0)
