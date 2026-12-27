extends SceneTree
## Real 2D buses with a dummy device. Stereo is measured from PCM, before
## the driver. Tests bypassing rendering should run perception.gd instead.
const Audio=preload("res://foley.gd")
const World=preload("res://world.gd")
var fx
var mix
var grab:=AudioEffectCapture.new()
var failures:=0
var checks:=0
var w

func _initialize():
	Engine.max_fps=90
	call_deferred("run")

func expect(ok:bool,why:String):
	checks+=1
	if not ok:
		failures+=1
		push_error("FOLEY "+why)

func take(p:Vector2,wall:=false,mode:="pebble")->Vector2:
	mix.silence()
	await create_timer(.072).timeout
	grab.clear_buffer()
	w.s.time+=.82
	w.s.tick+=49
	w.blocks.clear()
	if wall:w.blocks.append(Rect2(47,-313,54,520))
	w.cover_version+=1
	w.senses.frame(w)
	mix.event(w,mode,p,Vector2.ZERO)
	await create_timer(.417).timeout
	var data:=grab.get_buffer(grab.get_frames_available())
	var power:=Vector2.ZERO
	for v:Vector2 in data:power+=v*v
	power/=maxi(1,data.size())
	return Vector2(sqrt(power.x),sqrt(power.y))

func run():
	if DisplayServer.get_name()=="headless":
		print("MIX skipping PCM capture in headless mode")
		quit()
		return
	var original:=AudioServer.bus_count
	fx=Audio.new()
	root.add_child(fx)
	mix=fx.mixer
	expect(mix.buses.size()==3 and AudioServer.bus_count==original+3,"isolated mixer buses")
	w=World.new()
	w.start(42,[0,1,2],[100,4,0,1])
	w.s.player=Vector2.ZERO
	w.s.field.members.clear()
	w.s.field.cars.clear()
	w.s.field.weather=0
	for r in w.rift.book:
		for key in ["call_","strike_"]:
			var file=key+"%02d"%r.id
			expect(mix.bank.has(file) and mix.bank[file].get_length()>.26,file)
	for tag in mix.BED:
		var clip=mix.beds[tag].stream
		expect(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_end>44000,tag)
	grab.buffer_length=1.
	var effect:=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,grab)
	var right:=await take(Vector2(168,-168))
	var left:=await take(Vector2(-168,168))
	var muffled:=await take(Vector2(168,-168),true)
	var far:=await take(Vector2(463,-463))
	var beyond:=await take(Vector2(790,-790))
	print("STEREO rms right=",right," left=",left," cover=",muffled," far=",far," outside=",beyond)
	expect(right.y>right.x*1.22 and right.y>.0001,"right panning")
	expect(left.x>left.y*1.22 and left.x>.0001,"left panning")
	expect(muffled.length()>.00001 and muffled.length()<right.length()*.68,"cover filter")
	expect(far.length()>.00001 and far.length()<right.length()*.41,"distance")
	expect(beyond.length()<.00001,"cutoff")
	expect(mix.softened>0,"low pass routing")
	w.s.field.weather=2
	w.s.time=w.cfg.day*.74
	w.senses.frame(w)
	mix.step(w,.72,true)
	await create_timer(.13).timeout
	expect(mix.beds.rain.playing and mix.beds.wind.playing and not mix.beds.night.playing,"storm")
	w.s.field.weather=0
	w.s.player=Vector2(732,300)
	w.senses.frame(w)
	mix.step(w,1.1,true)
	await create_timer(.13).timeout
	expect(mix.beds.night.playing and mix.beds.water.playing and not mix.beds.rain.playing,"night at bridge")
	for i in 500:
		mix.event(w,"creature",w.s.player+Vector2(i%430,0),Vector2(i%27,0))
		mix.event(w,"defend",w.s.player+Vector2(0,i%430),Vector2.ZERO)
	expect(mix.voices.size()==mix.LIMIT and mix.played<19 and mix.played>6,"bounded saturation")
	mix.step(w,.01,false)
	await create_timer(.12).timeout
	grab.clear_buffer()
	await create_timer(.15).timeout
	var tail:=0.
	for v:Vector2 in grab.get_buffer(grab.get_frames_available()):tail=maxf(tail,v.length())
	expect(tail<.00002,"mute all audio and beds")
	AudioServer.remove_bus_effect(0,effect)
	fx.queue_free()
	await process_frame
	await process_frame
	expect(AudioServer.bus_count==original,"mixer teardown")
	print("MIX checks=",checks," failed=",failures," muted_peak=",tail)
	quit(1 if failures else 0)
