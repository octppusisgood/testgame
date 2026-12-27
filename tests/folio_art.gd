extends SceneTree
## Render catalog views from the live facade and comic actor painters, with transparent margins.
const City=preload("res://city/ink.gd")
const Citizens=preload("res://city/civilians.gd")
class Plate extends "res://painter.gd":
	var entity:Dictionary={}
	var focus:=Vector2.ZERO
	var gallery_city=City.new()
	var gallery_people=Citizens.new()
	var actor_plate:=false
	func tag(_p:Vector2,_msg:String,_color:Color,_ratio:float=-1,_important:=false):pass
	func _draw():
		if entity.is_empty():return
		if actor_plate:
			gallery_people.draw(self,entity,focus)
		else:
			gallery_city.building(entity,focus)
var output:String
var port:SubViewport
var board:Plate
var count:=0
func _initialize():call_deferred("run")

func run():
	output=OS.get_cmdline_user_args()[0].get_basename()+"/"
	DirAccess.make_dir_recursive_absolute(output)
	var w=preload("res://world.gd").new()
	w.configure(false,true)
	w.start(182,[0,1,2],[0,0,0,0])
	port=SubViewport.new()
	port.disable_3d=false
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	port.size=Vector2i(760,800)
	root.add_child(port)
	board=Plate.new()
	port.add_child(board)
	board.attach(w)
	w.s.time=7.75
	board.gallery_city.init_for_frame(board)
	for id in w.scenery.size():
		var e=w.scenery[id].duplicate(true)
		board.entity=e
		var rect:Rect2=City.SOURCES[e.art][1]
		var heavy:Rect2=City.Damage.FACE[City.SOURCES[e.art][0]][City.Damage.CELLS[e.art]]
		var ratio:=maxf(1./rect.size.aspect(),1./heavy.size.aspect())
		var width:=minf(510.,518./ratio)
		e.width=width
		w.s.field.inside=e.house.id
		e.bounds=Rect2(Vector2.ZERO,Vector2.ONE*width*.635)
		for j in 6:
			board.focus=Vector2(358.,400. if j==4 else 422.+width*(ratio*.5-City.SILL[e.art]))
			e.house.claimed=j==5
			e.house.hit=-100.
			e.house.hp=e.house.get("max",1000.)*[1.,.78,.46,.19,0.,1.][j]
			await snap("house-%02d-%d"%[id,j],1)
	board.entity={}
	board.actor_plate=true
	port.size=Vector2i(640,640)
	board.mode(true)
	var atlas:=Citizens.Humans.new()
	atlas.cell_size=640
	atlas.name="HumanAtlas55"
	board.add_child(atlas)
	w.s.time=.073
	w.art_scale=2.81
	for id in 6:
		for j in 6:
			var theta:float=[.502,.91,.68,-.803,1.05,.6][j]
			board.entity={"citizen":id,"preview":j,"name":"sample","p":Vector2.ZERO,"heading":Vector2.from_angle(PI*.25-theta),"walk":6.,"moving":bool(j==0),"prev":Vector2.ZERO,"frame":0,"alarm":0.,"hp":100.}
			board.focus=Vector2(302 if j!=5 else 242,331 if j==4 else (413 if j==3 else 492))
			await snap("human-%d-%d"%[id,j],4)
	print("FOLIO plates ",count)
	port.queue_free()
	await process_frame
	quit()

func snap(key:String,frames:int):
	for i in frames:
		board.queue_redraw()
		await RenderingServer.frame_post_draw
	var capture=port.get_texture().get_image()
	var used:Rect2i=capture.get_used_rect()
	if not used.has_area() or used.position.y<1 or used.end.y>=port.size.y-1 or used.position.x<=0 or used.end.x>=port.size.x-1:
		print("margin ",key," ",used)
	if capture.save_webp(output+key+".webp",true,.94)!=OK:push_error("cannot save "+key)
	count+=1
