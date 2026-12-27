extends SceneTree
## Captured from the live rig without opening any user profile.
const R=preload("res://hero/roster.gd")
const World=preload("res://world.gd")
const Rig=preload("res://hero/rig.gd")
var dest:=""
var n:=0
var margins:=0
func _initialize():call_deferred("run")
func run():
	dest=OS.get_cmdline_user_args()[0].get_basename()+"/"
	DirAccess.make_dir_recursive_absolute(dest)
	var rig=Rig.new()
	root.add_child(rig)
	rig.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for id in R.IDS:
		for suit in [false,true]:
			var w=World.new()
			w.start(318,[],[])
			R.issue(w,R.chosen(id,suit))
			var s:Dictionary=w.s
			var d:Dictionary=s.field
			var start:String=dest+id+("-ops" if suit else "")+"-"
			for key in ["fire","run","quiet","jump","fists","reload","pickup","heal","roll","hurt","dead"]:
				rig.last_time=-1.
				var tool_active:bool=w.field.is_tool(d.weapon)
				s["reload"]=w.field.reload_time()*.56 if key=="reload" and not tool_active else 0.
				d.dash=.17 if key=="roll" else 0.
				d.dash_dir=w.ground(Vector2.RIGHT).normalized()
				s.hurt=.4 if key=="hurt" else 0.
				s.outcome="dead" if key=="dead" else ""
				w.presentation_time=1.25 if key=="dead" else 0.
				s.face=PI*.25-.94
				s.vel=Vector2.from_angle(s.face)*([263.,78.][int(key=="quiet")] if key in ["run","quiet"] else 0.)
				s.motion="run" if key=="run" else ("sneak" if key=="quiet" else "idle")
				s.phase=.79
				s.duck=1. if key=="quiet" else 0.
				s.height=50. if key=="jump" else 0.
				s.air=.36 if key=="jump" else 0.
				d.unarmed=key=="fists"
				d.stow_at=-10.
				w.gesture("treat" if key=="heal" else key,.6)
				s.time+=.31
				s.attack=.08 if key=="fire" else 0.
				d.fired_id=d.weapon if key=="fire" else -1
				d.fired_at=s.time-(.165 if tool_active else .051) if key=="fire" else -1.
				w.actor().instrument={"special_at":s.time-.2 if key=="reload" and tool_active else -10.}
				rig.update_character(w)
				var mid:=Vector3(0,.38 if key in ["dead","roll"] else .922,0)
				rig.camera.position=mid+Vector3(0,1.32,7.4)
				rig.camera.look_at(mid)
				rig.camera.size=2.62 if key in ["roll","dead","jump"] else 2.36
				var img:Image
				for attempt in 3:
					for _i in 2:await RenderingServer.frame_post_draw
					img=rig.get_texture().get_image()
					var used:=img.get_used_rect()
					if used.has_area() and Rect2i(3,3,762,762).encloses(used):break
					rig.camera.size*=1.14
					if attempt==2:
						push_error("frame boundary "+id+" "+key+str(used))
						margins+=1
				if img.save_webp(start+key+".webp",true,.967)!=OK:push_error(start+key)
				n+=1
	print("OPERATIVE POSES ",n," frames ",margins," cropped")
	quit(int(margins>0))
