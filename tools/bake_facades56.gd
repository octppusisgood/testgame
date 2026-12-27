extends SceneTree
## Two transparent material passes per address. All geometry is applied
## in survey space, so flipping the building also flips every fragment.
const City=preload("res://city/ink.gd")
const MeshPass=preload("res://tools/fracture56.gd")
const L=preload("res://city/layout.gd")
class Source extends Node2D:
	var art:=0
	func _draw():
		var data=City.SOURCES[art]
		var src:Rect2=data[1]
		draw_set_transform(MeshPass.O*2.,0,Vector2.ONE*2.)
		var foot:=Vector2(150,300+300*City.SILL[art]+3.)
		City.Facade.draw(self,City.BLOCKS[data[0]],src,foot,300.,300./src.size.aspect(),false,Color.WHITE,art,0,false)
func viewport(layer):
	var vp:=SubViewport.new()
	vp.size=Vector2i(MeshPass.EXTENT*2.)
	vp.transparent_bg=true
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(layer)
	return vp
func _initialize():call_deferred("run")
func run():
	var parent=Source.new()
	var source=viewport(parent)
	var layer=MeshPass.new()
	var paint=viewport(layer)
	layer.source=source.get_texture()
	var dir="res://sprites/city/facades56/"
	var meta="extends RefCounted\n# From tools/bake_facades56.gd. Local upper left, fire origin and scale.\nconst PARTS=[\n"
	var total=0
	for id in L.HOUSES.size():
		parent.art=L.HOUSES[id][0]
		parent.queue_redraw()
		layer.slot=id
		layer.level=1
		layer.queue_redraw()
		await RenderingServer.frame_post_draw
		var entry="\t["
		for level in [1,2]:
			layer.level=level
			layer.queue_redraw()
			await RenderingServer.frame_post_draw
			var im:Image=paint.get_texture().get_image()
			var rect:=im.get_used_rect()
			if rect.size.x<3:push_error("Empty "+str(id));quit(1);return
			if rect.position.x==0 or rect.position.y==0 or rect.end.x==im.get_width() or rect.end.y==im.get_height():print("EDGE ",id," ",level)
			var cut:=im.get_region(rect.grow(2))
			cut.fix_alpha_edges()
			var key:="%02d_%d"%[id,level]
			if cut.save_png(dir+key+".png")!=OK:quit(1);return
			var offset:Vector2=Vector2(rect.position-Vector2i(2,2))*.5-MeshPass.O-Vector2(150,300)
			entry+="Vector2(%.1f,%.1f),"%[offset.x,offset.y]
			total+=1
		meta+=entry+"Vector2(%s,%s),%s],\n"%[layer.hearth.x-150,layer.hearth.y-300,layer.fuel]
	var file=FileAccess.open("res://city/facade_parts56.gd",FileAccess.WRITE)
	file.store_string(meta+"]\n")
	file.close()
	print("Baked ",total)
	quit()
