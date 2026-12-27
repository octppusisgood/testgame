extends SceneTree
## Generate the compact fallback from actual poses. Two synchronized rigs are
## sampled at once so the unarmed layer and issued-gun strip agree exactly.
const Flat=preload("res://hero/flat_agent.gd")
const R=preload("res://hero/roster.gd")
const Rig=preload("res://hero/rig.gd")
const W=preload("res://world.gd")
const PADDING=4
const EDGE=1536
var w=W.new()
var frames:Dictionary={}
var group:Image
var x:=0
var y:=0
var row_height:=0
var done:=0
var faults:=0
var armed=Rig.new()
var bare=Rig.new()

func _initialize():call_deferred("bake")

func pack_tile(img:Image,area:Rect2i)->Rect2:
	if x+area.size.x+PADDING*2>=EDGE:
		y+=row_height
		row_height=0
		x=0
	if y+area.size.y+PADDING*2>=group.get_height():
		push_error("atlas overflow")
		faults+=1
		return Rect2()
	var tile:=Rect2i(Vector2i(x+PADDING,y+PADDING),area.size)
	group.blit_rect(img,area.grow(PADDING),Vector2i(x,y))
	x+=tile.size.x+PADDING*2
	row_height=maxi(row_height,tile.size.y+PADDING*2)
	return Rect2(tile)

func stage(action:String,f:int,n:int,direction:int):
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	s.face=w.ground(Vector2.from_angle(direction*PI*.25)).angle()
	s.time=4.31
	s.phase=f*TAU/n
	s.hurt=.383 if action=="hurt" else 0.
	s["reload"]=w.field.reload_time()*(1.-(f+.5)/n) if action=="reload" and not w.field.is_tool(d.weapon) else 0.
	w.actor().instrument={"special_at":s.time-(f+.5)*.154 if action=="reload" and w.field.is_tool(d.weapon) else -10.}
	s.duck=1. if action=="sneak" else 0.
	s.height=[16.,85.,0.][f] if action=="jump" else 0.
	s.air=.38 if s.height>0 else 0.
	s.land=.23 if action=="jump" and f==2 else 0.
	s.attack=.076 if action=="fire" else 0.
	s.motion="walk" if action=="bare" else action if action in ["walk","run","back","side","sneak"] else "idle"
	var heading:float=s.face+PI*.5 if s.motion=="side" else s.face+PI if s.motion=="back" else s.face
	s.vel=Vector2.from_angle(heading)*float({"idle":0,"walk":196,"run":365,"back":160,"side":160,"sneak":95}.get(s.motion,0))
	d.fired_at=s.time-((.035+.073*f) if w.field.is_tool(d.weapon) else (.017+.042*f)) if action=="fire" else -20.
	d.fired_id=d.weapon if action=="fire" else -1
	d.swap_at=-20.
	d.dash=(1.-(f+.5)/n)*w.field.DASH_TIME if action=="roll" else 0.
	d.dash_dir=Vector2.from_angle(s.face)
	d.melee=[.153,.06][f] if action=="blade" else 0.
	d.cut_dir=d.dash_dir
	d.unarmed=action in ["bare","free","punch"]
	d.stow_at=-10.
	d.fist_at=s.time-.13 if action=="punch" else -20.
	d.fist_side=2*f-1
	w.performance_cue={}
	if action in ["pickup","treat"]:
		w.gesture(action,.6)
		w.performance_cue.at-=.29
	for rig in [bare,armed]:
		rig.last_time=-1.
		rig.weight=1. if s.motion!="idle" else 0.
		rig.sprint=1. if s.motion=="run" else 0.
		rig.frames=0
		rig.carry=rig.sprint
		rig.flank=1. if s.motion=="side" else 0.
		rig.retreat=1. if s.motion=="back" else 0.
		rig.spring=0.
		rig.update_character(w)
	for key in ["weapon","bolt","magazine"]:bare.pieces[key].get_parent().visible=false

func frame()->Dictionary:
	var a:Image=bare.get_texture().get_image()
	var b:Image=armed.get_texture().get_image()
	var all:=a.get_used_rect().merge(b.get_used_rect())
	if not all.has_area() or not Rect2i(1,1,Flat.PX-2,Flat.PX-2).encloses(all):
		push_warning("Check body bounds "+str(done)+" "+str(all))
		faults+=1
	all=all.grow(1).intersection(Rect2i(0,0,Flat.PX,Flat.PX))
	var grip:Vector2=bare.camera.unproject_position(bare.poses[bare.ids.weapon].origin*bare.stature)-bare.foot
	var sample:={"grip":grip,"offset":Vector2(all.position)-bare.foot,"src":pack_tile(a,all)}
	sample.axis=armed.bore
	sample.port=armed.port
	sample.muzzle=armed.muzzle
	var plain:=a.get_data()
	var full:=b.get_data()
	if full!=plain:
		var stride:=b.get_width()*4
		var lo:=all.position.y
		var hi:=all.end.y
		while lo<hi and plain.slice(lo*stride,(lo+1)*stride)==full.slice(lo*stride,(lo+1)*stride):lo+=1
		while hi>lo and plain.slice((hi-1)*stride,hi*stride)==full.slice((hi-1)*stride,hi*stride):hi-=1
		if hi>lo:
			sample.gun=pack_tile(b,Rect2i(all.position.x,lo,all.size.x,hi-lo))
			sample.split=lo-all.position.y
	done+=1
	return sample

func bake():
	var name:=OS.get_cmdline_user_args()[0].get_file().get_basename().trim_prefix("flat_")
	var id:=name.trim_suffix("_ops")
	if id not in R.IDS:quit(2);return
	w.start(603,[],[])
	w.art_scale=w.City.FIGURE
	R.issue(w,R.chosen(id,name.ends_with("_ops")))
	for rig in [bare,armed]:
		root.add_child(rig)
		rig.size=Vector2i(Flat.PX,Flat.PX)
		rig.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		rig.foot=rig.camera.unproject_position(Vector3.ZERO)
	await RenderingServer.frame_post_draw
	var sheets:Array=[]
	for group_id in Flat.MOVES.size():
		group=Image.create(EDGE,EDGE*2,false,Image.FORMAT_RGBA8)
		var poses:Dictionary=Flat.MOVES[group_id]
		x=0
		y=0
		row_height=0
		for key in poses:
			var n:int=5 if key=="fire" and w.field.is_tool(w.s.field.weapon) else poses[key]
			var cells:=[]
			for f in n:
				for i in 8:
					stage(key,f,n,i)
					for _frame in 2:await RenderingServer.frame_post_draw
					var sample:=frame()
					if key=="idle" and not sample.has("gun"):
						if i in [0,4]:
							push_error("No weapon in side view "+str(i))
							faults+=1
						else:print("Occluded weapon in view ",i)
					cells.append(sample)
			frames[key]={"n":n,"slot":group_id,"cells":cells}
		group.crop(EDGE,y+row_height)
		sheets.append(group.save_webp_to_buffer(true,.94))
	if faults==0:
		var output:=FileAccess.open(Flat.file_name(id,name.ends_with("_ops")),FileAccess.WRITE)
		output.store_32(Flat.REV)
		output.store_var(frames)
		for sheet in sheets:
			output.store_32(sheet.size())
			output.store_buffer(sheet)
		print("2D ",name," frames=",done," bytes=",output.get_position()," faults=",faults)
		output.close()
	else:push_error(name+" faults "+str(faults))
	quit(int(faults>0))

