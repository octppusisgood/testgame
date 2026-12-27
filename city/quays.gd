extends Node2D
## Permanent riverside barriers. Cache the ink once in 2D map coordinates.
## The ground already moves with the camera; post caps keep a circular outline.
const L=preload("res://city/layout.gd")
class Span extends Node2D:
	var direction:=Vector2.ZERO
	var steps:=0
	var mesh
	func beam(a:Vector2,b:Vector2,w:float,col:Color):
		mesh.draw_line(a,b,Color(.085,.13,.19,col.a),w+2.5,true)
		mesh.draw_line(a,b,col,w,true)
		if w>4:
			var up:=Vector2(0,w*.29)
			mesh.draw_line(a-up,b-up,col.lightened(.3),w*.21,true)
	func _draw():
		mesh=preload("res://city/pavement.gd").new()
		var up:=Vector2(0,22)
		var body:=Color("8b9da7")
		beam(Vector2.ZERO,direction,10.,body)
		beam(-up,direction-up,3.2,Color("ccdee2"))
		for i in steps:
			var p:=Vector2(-.70710678,.35355339)*float(i*64)
			beam(p,p-up,5.,body)
			mesh.draw_circle(p-up-Vector2(0,3),3.,Color("ffce72"))
		mesh.finish(self)
		mesh=null

func bind(city,projection:Transform2D):
	name="QuayRails"
	transform=projection.affine_inverse()
	for bank in [L.WEST,L.EAST]:
		for strip:Rect2 in city.water:
			var el:=Span.new()
			el.position=projection*Vector2(bank,strip.position.y)
			el.direction=projection*Vector2(0,strip.size.y)
			el.steps=floori(strip.size.y/64.)+1
			add_child(el)

