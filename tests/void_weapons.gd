extends SceneTree
const Rules=preload("res://void_weapon.gd")
var count:=0
var errors:=0
func check(value,reason:String):
	count+=1
	if not value:
		if errors<10:push_error(reason)
		errors+=1

func _initialize():call_deferred("run")
func run():
	var w=preload("res://world.gd").new()
	w.start(540,[0,1,2],[600,0,0,0])
	var f=w.field
	var d=w.s.field
	var old=w.snapshot()
	old.state.field.erase("imprint")
	w.restore(old)
	d=w.s.field
	check(f.phase(1)==0,"legacy")
	for n in range(1,5):
		var cap:int=Rules.rules.thresholds[n]
		check(Rules.stage(cap-1)==n-1 and Rules.stage(cap)==n,"threshold "+str(n))
	d.unarmed=true
	f.collect({"xp":900})
	check(f.charge(1)==0,"empty hands")
	d.unarmed=false
	f.collect({"xp":Rules.rules.thresholds[1]})
	check(f.phase(1)==1 and f.phase(0)==0 and d.energy>0,"equipped only")
	f.arm()
	var rig=preload("res://hero/rig.gd").new()
	root.add_child(rig)
	var view=preload("res://hero/display.gd").new()
	root.add_child(view)
	d.endless=true
	d.free=true
	var forms:={}
	for i in w.cfg.guns.size():
		var spec=w.cfg.guns[i]
		check(f.equip(i),spec.key+" equip")
		d.imprint.erase(spec.key)
		var original_power:=0.
		for n in 5:
			f.imbue(int(Rules.rules.thresholds[n])-f.charge(i))
			check(f.phase(i)==n,spec.key+" charge")
			check(view.show_weapon(w,i) and view.mounts.phase==n,spec.key+" preview")
			for j in 8:
				w.s.face=j*PI/4.
				rig.update_character(w)
				var body=rig.pieces.weapon if spec.art not in [6,8] else (rig.actions.props.grenade if spec.art==6 else rig.actions.props.blade)
				var part=body.get_node_or_null("VoidForm")
				check((part!=null and part.visible)==(n>0),spec.key+" form "+str(n))
				if spec.art not in [6,8]:
					var grip:Transform3D=rig.poses[rig.ids.weapon]
					check(rig.muzzle.distance_to(rig.camera.unproject_position(grip*view.info.Muzzle)-rig.foot)<.001,"muzzle")
				if n>0 and part!=null:forms[part.mesh.get_instance_id()]=true
			f.shot(Vector2(300,0),false)
			check(d.fired_phase==n,"fire phase")
			var power:=0.
			if f.is_tool(i):
				var state:Dictionary=w.actor().instrument
				power=f.Instruments.strength(w,i)
				check(d.rounds.is_empty() and state.primary.id==spec.owner and state.primary.phase==n,"instrument snapshot "+spec.key)
				if state.has("pending"):
					w.s.time+=.54
					f.Instruments.step(w)
					check(state.strike.phase==n,"delayed phase snapshot")
			elif spec.art<6:
				power=d.rounds.back().power
				check(d.rounds.back().phase==n,"round snapshot")
			elif spec.art!=8:
				power=d.blasts.back().damage
				check(d.blasts.back().phase==n,"blast snapshot")
			if n==0:original_power=power
			if spec.get("crit",0)==0:check(is_equal_approx(power,original_power*Rules.multiplier(n)),"damage "+spec.key)
			d.melee=0.
			d.cast_at=-100.
			d.rounds.clear()
			d.blasts.clear()
		view.show_weapon(w,i,0)
		check(f.phase(i)==4,"preview cannot change weapon")
	check(forms.size()==4*w.cfg.guns.size(),"unique meshes")
	f.equip(3)
	f.modify(w.cfg.index.mods.suppressor+1)
	f.fit_scope(1)
	rig.update_character(w)
	view.show_weapon(w,3)
	check(view.parts.weapon.get_node("VoidForm").visible and rig.attachments.pool.sight.visible and rig.attachments.pool.suppressor.visible,"modified")
	check(rig.weapon.Muzzle==view.info.Muzzle and rig.weapon.Muzzle.z>preload("res://hero/armory.gd").get_model("rifle").Muzzle.z,"silenced muzzle")
	f.recruit(w.s.player)
	var m=d.members.back()
	var j:int=d.members.size()-1
	m.gun=-1
	check(f.outfit(j,0) and f.charge(3)==0 and Rules.stage(m.imprint)==4,"give weapon")
	check(f.outfit(j,2) and f.phase(3)==4,"take weapon")
	f.equip(3)
	f.outfit(j,0)
	f.leave_gear(m)
	f.collect(w.s.drops.back())
	check(f.phase(3)==4,"recover equipment")
	var snap=w.snapshot()
	w.restore(snap)
	check(f.phase(3)==4 and f.phase(8)==4,"restore")
	w.start(541,[],[0,0,0,0])
	check(f.phase(3)==0,"new run")
	print("VOID checks=",count," errors=",errors," unique=",forms.size())
	quit(1 if errors else 0)

