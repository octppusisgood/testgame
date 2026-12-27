extends RefCounted
## Overnight stress variant. This stays opt-in, separate from functional
## tests and from the historical steady-state daytime comparison.
const Meter=preload("res://tests/load_marks.gd")
var profile:=false
const L=preload("res://senses/lights.gd")
var checks:=0
var views:=0
var max_burst:=0
var max_fans:=0
var frames:=0
var lamps:=0
var headlights:=0
var fires:=0
var flash:=0
var min_team:=9999
var min_built:=9999
var simulated:=0
var min_count:=9999
var mixed:=false
var min_night:=1.
var dry:=0
var ticks_at_start:=0
var max_candidates:=0
var last_car:Dictionary={}

func setup(w):
	profile=OS.get_cmdline_user_args().has("--measure-senses")
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	ticks_at_start=roundi(w.cfg.day*.683*60.)
	s.tick=ticks_at_start
	s.time=s.tick/60.
	s.camp_level=5
	# Match the squad's sustained-load health buffer. Keep all buildings
	# present even during simultaneous high-tier area damage.
	for b in s.buildings:
		b.max=100000.
		b.hp=b.max
	d.next_refresh=20
	d.weather=2
	d.radius=750.
	w.field.power_grid(0.)
	w.senses.personal(w.actor()).torch=true
	# One of the 50 allies operates an engine while the player is on foot.
	var driver:Dictionary=d.members.back()
	for i in d.cars.size():
		var c:Dictionary=d.cars[i]
		if c.fly or c.p.distance_to(s.player)>810.:continue
		if last_car.is_empty():
			driver.job=9
			driver.dest=c.p
			driver.seat=i
			driver.p=c.p
			last_car=c
			c.fuel=98.
			c.headlights=true
		else:
			c.hp=w.field.Fleet.max_hp(c.model)*.28
			break
	mixed=OS.get_cmdline_user_args().has("--mixed-threat")
	if mixed:
		# Add one of every high-level species to the normal infantry.
		for i in range(6,27):
			var unit:Dictionary=w.crowd.units[i]
			w.rift.setup(w,unit,i)
			unit.raid=true
	w.senses.frame(w)

func stress(w,step:int):
	var s:Dictionary=w.s
	if not last_car.is_empty() and last_car.hp>0.:
		last_car.hp=w.field.Fleet.max_hp(last_car.model)
	if step%147==43:
		var target:Vector2=s.player+Vector2.from_angle(step*.17)*183.
		w.field.blast(target,155.,43.,.16,false,"grenade",s.player)
	if step%450==33:w.senses.lure(w,s.player+Vector2(365,-112))
	if step%279==88:w.senses.power(w)

func sample(w):
	var f=w.senses
	simulated+=1
	if profile and simulated==60:Meter.active=true
	checks+=f.ai_checks
	views+=f.view_count
	max_burst=maxi(max_burst,f.waves.size())
	min_count=mini(min_count,w.crowd.units.size())
	min_night=minf(min_night,1.-f.lights.daylight)
	if w.s.field.weather!=2:dry+=1
	var built:=0
	var live:=0
	for o in w.s.buildings:
		if o.hp>0.:built+=1
	for o in w.s.field.members:
		if o.hp>0. and o.shelter<0:live+=1
	min_team=mini(min_team,live)
	min_built=mini(min_built,built)
	if simulated%60!=1:return
	for item in f.lights.sources:
		match item.kind:
			L.BEACON:lamps+=1
			L.CAR:headlights+=1
			L.FIRE:fires+=1
			L.FLASH,L.BLAST:flash+=1

func collect(view):
	if not view.lighting:return
	frames+=1
	if profile and Meter.active:
		for tag in view.draw_stats:Meter.sample(tag,view.draw_stats[tag])
		Meter.sample("calls",int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		Meter.sample("nodes",int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	max_fans=maxi(max_fans,view.lighting.fans.last_fans)
	max_candidates=maxi(max_candidates,view.lighting.fans.shadow_tests)

func report(app):
	if profile:
		Meter.show()
		print("HULL hit=",app.view.VehiclePose.cache_hits," miss=",app.view.VehiclePose.cache_misses)
	print("NIGHT ticks=",simulated," checks=",checks," LoS=",views," pending_max=",max_burst," min_count=",min_count," structures_min=",min_built," allies_min=",min_team," mixed=",mixed)
	print("LIGHT frames=",frames," fans_peak=",max_fans," rays_peak=",max_candidates," beacon_samples=",lamps," headlights=",headlights," fire=",fires," flashes=",flash," dry=",dry," darkness_min=",min_night)
	var m=app.audio.mixer
	if m:print("SOUND starts=",m.played," filtered=",m.softened," peak_pool=",m.max_active," peak_beds=",m.loop_peak," voice_drops=",m.clipped," events=",m.signals)
