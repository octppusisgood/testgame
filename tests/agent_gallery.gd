extends SceneTree
## Offscreen quality inspection and turntables of the real player skeleton.
const Cast=preload("res://hero/roster.gd")
var w=preload("res://world.gd").new()
var rig=preload("res://hero/rig.gd").new()
var output=""
var dest=""
var full=false
var captures:=0
func _initialize():call_deferred("run")
func run():
	output=OS.get_cmdline_user_args()[0].get_basename()
	dest=output+"/"
	DirAccess.make_dir_recursive_absolute(dest)
	w.start(11,[0],[0,0,0,0])
	var d=w.s.field
	d.free=true
	d.armor=0
	d.worn={}
	w.field.equip(1)
	d.swap_at=-5.
	root.add_child(rig)
	rig.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	full=output.ends_with("export_agents")
	var sheets:={}
	for key in ["face","profile","ops","body","back","caps"]:
		var body=key in ["body","ops","back"]
		var pic:=Image.create(6*250,440 if body else 284,false,Image.FORMAT_RGBA8)
		pic.fill(Color("315067"))
		sheets[key]=pic
	for j in 6:
		var a=w.actor()
		a.agent_id=Cast.IDS[j]
		a.agent_suit=false
		var z:float=Cast.HEIGHT[j]
		if w.cfg.index.weapons.has("fa_"+a.agent_id):
			var num=w.cfg.index.weapons["fa_"+a.agent_id]
			d.guns.append(num)
			d.clip[num]=w.field.mag_for(num)
			w.field.equip(num)
			d.swap_at=-8.
		for key in sheets:
			var face=key in ["face","profile","caps"]
			a.agent_suit=key=="ops" or key=="back"
			d.worn={"head":"helmet","back":"pack"} if key=="caps" else {}
			var yaw:float={"face":0.,"profile":1.21,"body":-.43,"ops":.44,"back":3.5,"caps":.39}[key]
			var pic=await snap(yaw,z,face)
			var area:=Rect2i(65,61,638,645) if face else Rect2i(170,11,428,748)
			var sub:Image=pic.get_region(area)
			sub.resize(250,250 if face else 437,Image.INTERPOLATE_LANCZOS)
			sheets[key].blend_rect(sub,Rect2i(Vector2i.ZERO,sub.get_size()),Vector2i(250*j,14 if face else 0))
		if full:
			d.worn={}
			for mode in 2:
				a.agent_suit=mode>0
				var stem=a.agent_id+("-ops" if mode else "")
				for k in 8:
					var pic=await snap(.4+TAU*k/8.,z,false)
					var bounds:Rect2i=pic.get_used_rect()
					if not Rect2i(3,3,pic.get_width()-6,pic.get_height()-6).encloses(bounds):push_error("Frame cropped: "+stem+str(k)+str(bounds))
					pic.save_webp(dest+stem+"-"+str(k)+".webp",true)
				var face_photo=await snap(.12,z,true)
				face_photo.save_webp(dest+stem+"-face.webp",true)
	for key in sheets:sheets[key].save_png(output+"_"+key+".png")
	print("AGENT_GALLERY_OK  ",captures)
	quit()

func snap(yaw:float,z:float,face:bool):
	w.s.face=PI*.25-yaw
	w.s.time=3.1
	var center:Vector3
	rig.update_character(w)
	center=rig.poses[rig.ids.head].origin*z+Vector3.UP*.026
	rig.camera.position=center+Vector3(0,1.5,7.4) if face else Vector3(0,1.87,7.4)
	rig.camera.look_at(center if face else Vector3(0,.911,0.))
	rig.camera.size=.60*z if face else 2.21
	for i in 2:await RenderingServer.frame_post_draw
	captures+=1
	return rig.get_texture().get_image()

