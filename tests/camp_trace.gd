extends SceneTree
## Development-only profile of real frame submissions. Use -- --bench 500 --camp-bench.
class ProfileBoard extends "res://painter.gd":
	var samples={}
	func clock(tag:String,t:int):
		samples[tag]=samples.get(tag,0)+Time.get_ticks_usec()-t
	func _draw():
		samples.clear()
		super._draw()
		for label in samples:draw_stats["sum_"+label]=samples[label]
	func object(e,p:Vector2):
		var t=Time.get_ticks_usec()
		super.object(e,p)
		clock("ally" if e.has("job") else "shelter" if e.has("cost") else "hero" if e.size()==1 else "env",t)
	func draw_pickups_to(y:float):
		var t=Time.get_ticks_usec()
		super.draw_pickups_to(y)
		clock("pickup",t)
	func prepare_pickups():
		var t=Time.get_ticks_usec()
		super.prepare_pickups()
		clock("queue",t)
class TraceApp extends "res://check.gd":
	var counters={}
	func _ready():
		if OS.get_cmdline_user_args().has("--detail-trace"):
			view.free()
			view=ProfileBoard.new()
		super._ready()
		view.profile_render=true
	func measure(label:String,t:int):
		if step_id<60:return
		counters.get_or_add(label,[]).append(Time.get_ticks_usec()-t)
	func _physics_process(dt):
		var t=Time.get_ticks_usec()
		super._physics_process(dt)
		measure("physics",t)
		measure("physics_"+str(step_id%3),t)
	func _draw():
		var t=Time.get_ticks_usec()
		super._draw()
		measure("HUD",t)
	func _process(dt):
		if step_id>=60:
			var fields=view.draw_stats
			var all=0.
			for section in fields:
				if not section.begins_with("sum_"):all+=fields[section]
				counters.get_or_add(section,[]).append(fields[section])
			counters.get_or_add("field",[]).append(all)
			counters.get_or_add("draw_calls",[]).append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			counters.get_or_add("primitives",[]).append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		super._process(dt)
		if step_id>=bench_duration:
			print("TRACE µs mean/median/p95/p99/max")
			for k in counters:
				var vals:Array=counters[k]
				vals.sort()
				var n:=vals.size()
				if n:print("TRACE ",k," ",roundi(vals.reduce(func(a,b):return a+b,0.)/n)," ",vals[n>>1]," ",vals[int(n*.95)]," ",vals[int(n*.99)]," ",vals.back())
func _initialize():call_deferred("begin")
func begin():
	if not OS.get_cmdline_user_args().has("--bench"):quit(2);return
	root.add_child(TraceApp.new())

