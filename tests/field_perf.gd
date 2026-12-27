## Launch res://tests/field_perf.tscn with --disable-vsync --resolution 1920x1080.
## Pass -- --full-draw for the same redraw policy as --bench.
## Add --camp for a core siege, --quick to shorten the timed window.
## --mixed includes 20% tier 3–7 invasion units and six armed teammates.
extends Node
@onready var root:Window=get_tree().root
var app
var last=0
var times:Array[float]=[]
var ticks=0
var total_units=500
var low=500
var mode="player"
var until=1860
var full_draw:=false
var step_cost=[]
var hero_dmg=0
var camp_dmg=0
var mixed=false
var refilled=0
var active_high=0
var initial_high=0
var squad_size=0
var squad_alive=0
var equipped=""
var section_stats={}
var count_before_draw=0
var floor_after_refill=0
var shots=false
func stress_type(i:int)->int:
	# Interleave the elite group across the entire ring. The remaining 80%
	# keep the same six basic enemy variants as the standard benchmark.
	if i%5!=0: return i%6
	if i%100==0: return 18+int(i/100)%3
	if i%25==0: return 12+int(i/25)%6
	return 6+int(i/5)%6
func add_pressure(w):
	for i in w.crowd.units.size():
		if i%5!=0: continue
		var u=w.crowd.units[i]
		var id=stress_type(i)
		u.kind=1 if id>=12 else 0
		w.rift.setup(w,u,id)
		initial_high+=1
	var center=w.s.player if mode=="player" else w.core().p
	for j in 6:
		var p=center+Vector2.from_angle(j*TAU/6.)*86
		w.field.recruit(w.walkable(p))
	w.field.order(range(6),5 if mode=="player" else 1,center)
	squad_size=w.s.field.members.size()
	if mode=="player" and w.cfg.index.weapons.has("thorn_crown"):
		w.field.equip(w.cfg.index.weapons.thorn_crown)
		app.pressed_mouse=[MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]
	w.s.supply=6000
func _ready():
	call_deferred("start")
func start():
	if "--camp" in OS.get_cmdline_user_args(): mode="camp"
	if "--1000" in OS.get_cmdline_user_args(): total_units=1000
	mixed="--mixed" in OS.get_cmdline_user_args()
	low=total_units
	floor_after_refill=total_units
	shots="--capture-perf" in OS.get_cmdline_user_args()
	full_draw="--full-draw" in OS.get_cmdline_user_args()
	if "--quick" in OS.get_cmdline_user_args(): until=420
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.test_root="user://field_perf/"+str(OS.get_process_id())+"/"
	app.load_sample("swarm" if total_units==500 else "stress")
	var w=app.sim
	app.view.profile_render="--profile-render" in OS.get_cmdline_user_args()
	w.s.field.safe=false
	w.s.field.endless=true
	w.s.hp=w.life()
	w.core().hp=10000.
	w.core().max=10000.
	app.view.muted=false
	if mode=="camp":
		w.crowd.units.clear()
		app.Cases.group(w,total_units,-1,true)
		app.Cases.place(w,Vector2(210,340))
		app.pressed_keys=[KEY_CTRL]
	else:
		app.point(Vector2(450,338))
		app.pressed_mouse=[MOUSE_BUTTON_LEFT]
		app.hold_fire=false
	if mixed: add_pressure(w)
	equipped=w.field.gun().key
	print("TEST ",mode," mixed=",mixed," initial_elites=",initial_high," squad=",squad_size," weapon=",equipped," core=",w.core().p," player=",w.s.player," count=",w.crowd.units.size()," resolution=",root.size," v-sync=",DisplayServer.window_get_vsync_mode())
func _physics_process(_dt):
	if not app: return
	ticks+=1
	var w=app.sim
	if mode=="player": app.pressed_keys=[[KEY_A],[KEY_W],[KEY_D],[KEY_S]][int(ticks/42)%4]
	w.s.hp=w.life()
	w.core().hp=10000.
	w.s.ammo=w.mag()
	var t=Time.get_ticks_usec()
	app.step()
	var cost=Time.get_ticks_usec()-t
	if ticks>60: step_cost.append(cost*.001)
	hero_dmg+=w.life()-w.s.hp
	camp_dmg+=10000.-w.core().hp
	low=mini(low,w.crowd.units.size())
	while w.crowd.units.size()<total_units:
		w.rift.spawn(w,Vector2(150,330),stress_type(refilled) if mixed else ticks%6,mode=="camp")
		refilled+=1
		if mode=="player": w.crowd.units.back().alert=99999.
	floor_after_refill=mini(floor_after_refill,w.crowd.units.size())
	return
func _process(_dt):
	if app and full_draw:
		app.queue_redraw()
		app.view.queue_redraw()
	if ticks<60: return
	if shots and ticks>=178:
		root.get_texture().get_image().save_png("user://profile_"+mode+str(total_units)+".png")
		shots=false
	if app.view.profile_render:
		var row=app.view.draw_stats
		row.calls=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		row.primitives=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		row.field_ms=row.get("terrain",0)+row.get("skill_zones",0)+row.get("actors",0)+row.get("scenery",0)+row.get("skill_effects",0)+row.get("weapons_ui",0)
		for key in row: section_stats.get_or_add(key,[]).append(row[key])
	var now=Time.get_ticks_usec()
	if last: times.append((now-last)*.001)
	last=now
	if ticks>=until:
		times.sort()
		step_cost.sort()
		var n=times.size()
		var total=times.reduce(func(x,y):return x+y)
		var slow=times.filter(func(x):return x>1000./60.).size()
		if app.view.profile_render:
			var summary={}
			for key in section_stats:
				var values=section_stats[key]
				values.sort()
				summary[key]=[values[values.size()/2],values[int(values.size()*.95)],values.back()]
			print("SECTION_MEDIAN_P95_MAX ",JSON.stringify(summary))
		if mixed:
			active_high=app.sim.crowd.units.filter(func(u):return u.get("tier",0)>=2 and u.hp>0).size()
			squad_alive=app.sim.s.field.members.filter(func(m):return m.hp>0).size()
		print("FIELD_RESULT ",JSON.stringify({"mode":mode,"units":total_units,"mixed":mixed,"min_after_refill":floor_after_refill,"elite_start":initial_high,"elite_end":active_high,"squad":squad_size,"squad_alive":squad_alive,"respawns":refilled,"weapon":equipped,"physics99":step_cost[int(step_cost.size()*.99)],"fps":snappedf(1000*n/total,.1),"samples":n,"seconds":snappedf(total*.001,.01),"p50":times[n/2],"p95":times[int(n*.95)],"p99":times[int(n*.99)],"max":times.back(),"slow":snappedf(100.*slow/n,.1),"physics95":step_cost[int(step_cost.size()*.95)],"hero_dmg":hero_dmg,"camp_dmg":camp_dmg,"kills":app.sim.s.kills,"low":low,"ticks":app.sim.s.tick,"screen":str(root.size),"vsync":DisplayServer.window_get_vsync_mode(),"gpu":RenderingServer.get_video_adapter_name(),"vram_mb":snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576,.1)}))
		print("RESULT ",mode," fps=",snappedf(1000*n/total,.1)," samples=",n," sec=",snappedf(total*.001,.01)," p50=",times[n/2]," p95=",times[int(n*.95)]," p99=",times[int(n*.99)]," max=",times.back()," slow%=",snappedf(100.*slow/n,.1)," physics95=",step_cost[int(step_cost.size()*.95)]," hero_dmg=",hero_dmg," camp_dmg=",camp_dmg," kills=",app.sim.s.kills," min_before_refill=",low," tick=",app.sim.s.tick)
		get_tree().quit(0 if app.sim.s.tick>=until and floor_after_refill>=total_units and (mixed or low>=total_units-10) and (camp_dmg>0 if mode=="camp" else app.sim.s.kills>0) else 1)
	return
