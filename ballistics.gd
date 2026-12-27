extends RefCounted
## Gameplay owns travel, pierce and impact timing. The painter samples these same
## rounds. Their save data contains numbers, target IDs and world positions only.
const Art=preload("res://armament.gd")
const Driving=preload("res://city/driving.gd")

static func obstruction(w,start:Vector2,heading:Vector2,limit:float)->float:
	# Intersect the ray with solid footprints, once at launch rather than per frame.
	var result=limit
	for rect:Rect2 in w.nearby_cover(start,limit):
		var lo=0.
		var hi=result
		for axis in 2:
			if absf(heading[axis])<.000001:
				if start[axis]<rect.position[axis] or start[axis]>rect.end[axis]:
					hi=-1.
					break
			else:
				var enter=(rect.position[axis]-start[axis])/heading[axis]
				var leave=(rect.end[axis]-start[axis])/heading[axis]
				lo=maxf(lo,minf(enter,leave))
				hi=minf(hi,maxf(enter,leave))
		if lo<=hi: result=lo
	return result

static func launch(w,i:int,aim:Vector2,dir:Vector2,reach:float,power:float,buff:bool):
	var s=w.s
	var d=s.field
	var spec=w.cfg.guns[i]
	var pellets=maxi(1,int(spec.get("pellets",1))+roundi(w.field.bonus(i,"pellets")))
	var type=int(d.types[i])
	var pierce=maxi(1,int(spec.get("penetrate",1))+(2 if buff and spec.art==3 else 0)+roundi(w.field.bonus(i,"pierce")))
	var speed=spec.get("velocity",Art.SPEED[spec.art])*w.cfg.ammo[type].get("speed",1.)
	var spread=spec.get("spread",.0)*(.90 if d.mastery>=1 else 1.)*(1.-w.field.mut("accuracy")*.01)
	speed*=maxf(.1,1.+w.field.mod_stat(i,"velocity")+w.field.bonus(i,"velocity"))
	spread*=maxf(0.,1.+w.field.mod_stat(i,"spread")+w.field.bonus(i,"spread"))
	var stride:bool=spec.get("owner","")=="sparrow" and d.riding<0 and s.vel.length_squared()>25.*25.
	if stride:spread*=.5
	var cursor=aim+w.aim_offset
	# Pick against the original on-screen crosshair, before the minimum
	# aim distance, character height correction or weapon spread.
	var picking:bool=w.pick_enemy.is_valid()
	var target:Dictionary=w.shot_pick if picking else {}
	var assisted:=false
	var stop:=0.
	if not target.is_empty():
		stop=s.player.distance_to(target.unit.p)
		assisted=stop<=reach and stop>.001 and w.clear_line(s.player,target.unit.p)
		if assisted:dir=s.player.direction_to(target.unit.p)
	# A portal, source or boss may be clicked anywhere on its silhouette.
	var special=-1
	var designated=Vector2.ZERO
	for e in ([] if assisted else [s.portal]+s.nests+([] if picking else [s.boss])):
		if e.hp<=0: continue
		var r=88. if e.has("regen") else 60.
		var difference=aim-w.iso(e.p-s.player)
		if not Rect2(-r,-r*2,r*2,r*2+12).has_point(difference): continue
		if s.player.distance_to(e.p)>reach or not w.clear_line(s.player,e.p): continue
		designated=e.p
		dir=s.player.direction_to(e.p)
		special=-2 if e.has("regen") else (-3 if e.has("revive") else e.id)
		break
	# Resolve height only. Rounds still collide with intervening cover.
	if special==-1 and not picking:
		var best=INF
		for enemy in w.crowd.units:
			var t=enemy.get("tier",0)
			if t<4 or enemy.hp<=0: continue
			var h=w.rift.HEIGHT[t]
			var offset=aim-(w.screen(enemy.p)-w.screen(s.player))
			if absf(offset.x)>h*.46 or offset.y>4. or offset.y< -h: continue
			var score=offset.distance_squared_to(Vector2(0,-h*.5))
			if score<best:
				best=score
				dir=s.player.direction_to(enemy.p)
	for j in pellets:
		var offset=0.
		if pellets>1: offset=spread*((2.*j/(pellets-1))-1.+w.rng.randf_range(-.055,.055))
		elif spread>0: offset=w.rng.randf_range(-spread,spread)*(.4 if s.aiming else 1.)
		# Correct only one projectile. Scattershot keeps its other pellets.
		var guide:bool=assisted and j==floori(pellets*.5)
		var heading=dir if guide else dir.rotated(offset)
		var limit=obstruction(w,s.player,heading,reach)
		var travel=speed*([.78,1.04,.94,1.1,.84,1.16,1.,.88][j] if pellets==8 else 1.)
		var ray={"cover":w.cover_version,"reach":reach,"start":s.player,"p":s.player,"length":0.,"limit":limit,"wall":limit<reach-.01,"dir":heading,"speed":travel,
			"phase":d.get("fired_phase",0),"precision":s.get("focus_aim",false),"age":0.,"born":s.tick,"height":s.height,"gun":i,"type":type,"power":power,"pierce":pierce,"hit":[],"cursor":cursor,"source_car":d.riding,
			"special":special,"point":designated,"boost":buff,"seed":j,"residual":0.}
		if stride:ray.stride=true
		if guide:
			ray.assist_id=target.unit.get("uid",-3)
			ray.assist_stop=stop
			ray.assist_offset=target.offset+w.aim_offset
			ray.cursor=w.iso(target.unit.p-s.player)+ray.assist_offset
		d.rounds.append(ray)
	d.fire_vec=w.iso(dir).normalized()
	w.fx.emit("shot",s.player,d.fire_vec)

static func damage(w,q,e:Dictionary,distance:float):
	var previous_focus:bool=w.s.get("focus_aim",false)
	w.s.focus_aim=q.get("precision",previous_focus)
	var f=w.field
	var d=f.d
	var i=f.model(q.gun)
	var style=f.ammo_style(q.type)
	var amount=q.power*w.cfg.ammo[q.type].get("damage",1.)
	if f.mut("crit")>0 and w.rng.randf()*100.<f.mut("crit"): amount*=f.mut("crit",1)
	if i==2: amount*=lerpf(.78,.32,clampf(distance/360.,0.,1.))
	var gun=w.cfg.guns[q.gun]
	if absf(q.cursor.y-w.iso(e.p-q.start).y+34)<17: amount*=gun.get("headshot",3. if i==4 else 1.)
	if gun.has("falloff_start") and gun.has("falloff_end"):
		amount*=lerpf(1.,gun.get("falloff_floor",.5),smoothstep(gun.falloff_start,gun.falloff_end,distance))
	if i==0 and q.boost: amount*=2.
	if e.has("raid"):
		if style==1: amount*=1.5 if e.kind==1 else .9
		elif style==2:
			amount*=.85
			e.burn=3.
			if w.party:e.burn_owner=w.active_player
		if e.has("tier"): amount*=1.-w.rift.ARMOR[e.tier]
	if e.get("designated",0.)>w.s.time:amount*=1.2
	amount=f.contact_damage(q.gun,e,distance,q.type,amount)
	var prior=e.hp
	if e.has("uid") and amount>0.:
		e.wound_from=q.start
		e.wound_at=w.s.time
	f.deal(e,amount)
	f.on_impact(q.gun,e,distance,q.type,prior)
	w.Duty.impact(w,q,e,distance,prior)
	if e.hp>0 and e.hp<prior and e.has("uid") and gun.get("burn_time",0)>0:
		e.burn=maxf(e.get("burn",0.),gun.burn_time)
		if w.party:e.burn_owner=w.active_player
	if e.hp<=0:
		d.kill_timer=f.mut("combat_regen")
		w.s.hp=minf(w.life(),w.s.hp+f.mut("lifesteal"))
	w.fx.emit("hit",e.p,w.iso(q.dir))
	w.impact_object=e
	w.impact.emit(e.p,q.gun,q.type,q.dir)
	w.impact_object={}
	w.s.focus_aim=previous_focus

# Resolve at normal bullet arrival time, on the original monster only.
# A new wall, vehicle or a target moving behind cover still blocks the hit.
static func resolve_assist(w,q)->Dictionary:
	var e:Dictionary={}
	if q.assist_id==-3:e=w.s.boss
	else:
		for unit in w.crowd.units:
			if unit.uid==q.assist_id:
				e=unit
				break
	if e.is_empty() or e.hp<=0 or not w.clear_line(q.start,e.p):return {}
	return e

static func advance(w,dt:float):
	var s=w.s
	var d=s.field
	if d.rounds.is_empty(): return
	for j in range(d.rounds.size()-1,-1,-1):
		var q=d.rounds[j]
		if q.residual>0:
			q.residual-=dt
			if q.residual<=0: d.rounds.remove_at(j)
			continue
		if q.get("cover",-1)!=w.cover_version and q.has("reach"):
			q.limit=obstruction(w,q.start,q.dir,q.reach)
			q.wall=q.limit<q.reach-.01
			q.cover=w.cover_version
		q.age+=dt
		var last=q.length
		var end=minf(q.limit,last+dt*q.speed)
		# Vehicles can move or be destroyed during flight. Only clip this
		# tick's swept segment, excluding the vehicle that fired the shot.
		var vehicle=Driving.first_hit(w,q.p,q.dir,end-last,q.get("source_car",-1))
		if not vehicle.is_empty(): end=last+vehicle.distance
		var dest=q.start+q.dir*end
		var hits=[]
		var guided:bool=q.has("assist_id")
		var designated:Dictionary={}
		if guided and end>=q.assist_stop:
			designated=resolve_assist(w,q)
			q.erase("assist_id")
			if not designated.is_empty():
				hits.append([q.assist_stop,designated])
			else:
				q.erase("assist_offset")
				guided=false
		# Preserve the selected visible layer through overlapping monsters.
		# Piercing continues normally beyond the selected target.
		var choices=[] if guided and (hits.is_empty() or q.pierce<=1) else w.crowd.near_path(q.p,dest)
		# Swept segment test. Fast rounds cannot skip a target between fixed ticks.
		for e in choices:
			if e.hp<=0 or e.uid in q.hit: continue
			var delta:Vector2=e.p-q.start
			var along=delta.dot(q.dir)
			if guided and (along<=q.assist_stop or is_same(e,designated)):continue
			if along<last-9. or along>end or along<0: continue
			var side=absf(delta.cross(q.dir))
			if side>maxf((36. if e.kind==0 else 43.)*maxf(.69,w.art_scale),8.*e.get("tier",0)): continue
			hits.append([along,e])
		if q.special!=-1:
			var distance=q.start.distance_to(q.point)
			if distance<=end and distance>=last-.1:
				var obj={}
				if q.special==-2: obj=s.portal
				elif q.special==-3: obj=s.boss
				else:
					for n in s.nests:
						if n.id==q.special: obj=n;break
				if not obj.is_empty() and obj.hp>0 and obj.p.distance_to(q.point)<70 and absf(q.dir.cross(obj.p-q.start))<67:
					hits.append([distance,obj])
				q.special=-1
		if not hits.is_empty():
			hits.sort_custom(func(a,b): return a[0]<b[0])
			for pair in hits:
				var obj=pair[1]
				if obj.hp<=0: continue
				if obj.has("uid"): q.hit.append(obj.uid)
				if is_same(obj,designated):w.impact_offset=q.assist_offset
				else:q.erase("assist_offset")
				damage(w,q,obj,pair[0])
				w.impact_offset=Vector2.ZERO
				q.pierce-=1
				if q.pierce<=0:
					end=pair[0]
					dest=obj.p
					q.residual=.046
					break
		q.length=end
		q.p=dest
		if q.residual==0 and (not vehicle.is_empty() or end>=q.limit or not q.has("assist_id")):
			q.erase("assist_offset")
		if not vehicle.is_empty() and q.residual==0:
			q.residual=.04
			w.field.damage_car(vehicle.car,q.power*(.48 if w.field.model(q.gun)==2 else 1.))
			w.impact_object=vehicle.car
			w.impact.emit(dest,q.gun,q.type,q.dir)
			w.impact_object={}
		elif end>=q.limit and q.residual==0:
			q.residual=.04
			if q.wall:
				w.field.strike_cover(dest,q.power*(.48 if w.field.model(q.gun)==2 else 1.),q.dir)
				w.impact.emit(dest,q.gun,q.type,q.dir)
