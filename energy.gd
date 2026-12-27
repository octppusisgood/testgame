extends RefCounted

# The save and inventory continue to use s.drops. These two indexes are transient.
# A pickup radius used to cover a 3x3 square with area nearly three times
# the actual disc. Smaller buckets permit rejecting entire diagonal clusters.
const CELL:=160.
const REACH:=320.
const CHECKS:=16
const PULL_TICKS:=150
const RECAST_TICKS:=600
const PULL_REACH:=640.
const SENSE_REACH:=1280.
const SENSE_TICKS:=90
const SECTORS:=12
const MAX_WISPS:=6
var sensed:Array=[]
var scan_tick:=-SENSE_TICKS

func pull_left(s:Dictionary)->int:
	return maxi(0,s.get("pull_tick",-RECAST_TICKS)+PULL_TICKS-s.tick)

func cooldown(s:Dictionary)->int:
	return maxi(0,s.get("pull_tick",-RECAST_TICKS)+RECAST_TICKS-s.tick)

func sense_left(s:Dictionary)->int:
	return maxi(0,scan_tick+SENSE_TICKS-s.tick)

# One spatial query per press. Keep only a representative for each direction.
# This visual pulse never starts a magnet, consumes a drop or changes the cooldown.
func sense(s:Dictionary):
	sync(s)
	scan_tick=s.tick
	sensed.clear()
	var center:=cell(s.player)
	var span:=ceili(SENSE_REACH/CELL)
	var bearings:Dictionary={}
	for y in range(center.y-span,center.y+span+1):
		for x in range(center.x-span,center.x+span+1):
			var key:=Vector2i(x,y)
			if not cells.has(key): continue
			for drop in cells[key]:
				if drop.xp<=0: continue
				var delta:Vector2=drop.p-s.player
				var distance:=delta.length_squared()
				if distance>SENSE_REACH*SENSE_REACH or distance<1.: continue
				var sector:=posmod(roundi(delta.angle()*SECTORS/TAU),SECTORS)
				if not bearings.has(sector):
					bearings[sector]={"orb":drop,"distance":distance,"value":0}
				var group:Dictionary=bearings[sector]
				group.value+=drop.xp
				if distance<group.distance:
					group.distance=distance
					group.orb=drop
	var hits:=bearings.values()
	hits.sort_custom(func(a,b):return a.value>b.value if a.value!=b.value else a.distance<b.distance)
	for i in mini(hits.size(),MAX_WISPS): sensed.append(hits[i].orb)

func trigger(s:Dictionary)->bool:
	if s.hp<=0 or s.outcome!="": return false
	if cooldown(s)>0:
		sense(s)
		return true
	sensed.clear()
	scan_tick=-SENSE_TICKS
	s.pull_tick=s.tick
	return true

var cells:Dictionary={}
var flight:Array=[]
var indexed:=0
var wall_cells:Dictionary={}
var wall_version:=-1
var wall_count:=-1

func reset():
	sensed.clear()
	scan_tick=-SENSE_TICKS
	wall_cells.clear()
	cells.clear()
	flight.clear()
	indexed=0

func cell(p:Vector2)->Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.y/CELL))

func index_drop(drop:Dictionary):
	drop.slot=indexed
	indexed+=1
	if drop.has("magnet"):
		flight.append(drop)
	else:
		var key=cell(drop.p)
		if not cells.has(key): cells[key]=[]
		cells[key].append(drop)

func sync(s:Dictionary):
	if indexed==s.drops.size(): return
	reset()
	for drop in s.drops: index_drop(drop)

func add(s:Dictionary,drop:Dictionary):
	sync(s)
	s.drops.append(drop)
	index_drop(drop)

func spill(s:Dictionary,p:Vector2,rank:int,ammo:=0,gun:=-1):
	# Independent of combat RNG. Ranks are zero based.
	var tier=clampi(rank,0,8)
	var count=1+int(tier>=2)+int(tier>=5)+int(tier>=7)+int(tier>=8)
	for i in count:
		var id:int=s.get("orb_serial",0)+1
		s.orb_serial=id
		var drop={"p":p,"born":s.time,"xp":6+tier if i==0 else 3,"phase":id%256}
		if i==0:
			if ammo>0: drop.ammo=ammo
			if gun>=0: drop.gun=gun
		add(s,drop)

func release(s:Dictionary,drop:Dictionary):
	# Constant-time removal even when hundreds arrive in a single burst.
	var slot:int=drop.slot
	var last:Dictionary=s.drops.pop_back()
	indexed-=1
	if slot<indexed:
		s.drops[slot]=last
		last.slot=slot
	drop.erase("slot")

func take_ground(s:Dictionary,drop:Dictionary):
	sync(s)
	var key=cell(drop.p)
	var bucket:Array=cells[key]
	bucket.erase(drop)
	if bucket.is_empty(): cells.erase(key)
	release(s,drop)

func nearest(s:Dictionary,p:Vector2)->Dictionary:
	# Crew can still fetch distant drops. Skip whole cells beyond the current best.
	sync(s)
	var best=INF
	var pick={}
	for key in cells:
		var delta=(Vector2(key)*CELL+Vector2.ONE*(CELL*.5)-p).abs()-Vector2.ONE*(CELL*.5)
		if delta.max(Vector2.ZERO).length_squared()>=best: continue
		for e in cells[key]:
			var distance=e.p.distance_squared_to(p)
			if distance<best:
				best=distance
				pick=e
	return pick

# A wall full of drops cannot spend the whole sight budget on retries.
# Give the rest of this neighbourhood at least one turn before retrying.
func retry_window(center:Vector2i,span:int)->int:
	var nearby:=0
	for y in range(center.y-span,center.y+span+1):
		for x in range(center.x-span,center.x+span+1):
			var key=Vector2i(x,y)
			if cells.has(key): nearby+=cells[key].size()
	return 1+ceili(float(nearby)/CHECKS)

# Reuse nearby solid footprints across flights. A turn after launch can put a
# corner between an orb and the player. Test the swept segment, not just its end.
const MAX_SPEED:=1930.
const ARRIVAL:=12.
const WALL_MARGIN:=48.
func crosses_wall(w,a:Vector2,b:Vector2)->bool:
	var key=cell(a)
	var walls:Array
	if a.distance_squared_to(b)>WALL_MARGIN*WALL_MARGIN:
		walls=w.blocks
	else:
		if not wall_cells.has(key):
			var zone=Rect2(Vector2(key)*CELL,Vector2.ONE*CELL).grow(WALL_MARGIN)
			var nearby:Array[Rect2]=[]
			for rect:Rect2 in w.blocks:
				if rect.intersects(zone,true): nearby.append(rect)
			wall_cells[key]=nearby
		walls=wall_cells[key]
	if walls.is_empty(): return false
	var bounds=Rect2(a,b-a).abs()
	var normal=(b-a).orthogonal()
	for rect:Rect2 in walls:
		if not rect.intersects(bounds,true): continue
		if absf(normal.dot(rect.get_center()-a))<=normal.abs().dot(rect.size)*.5: return true
	return false

func step(w,dt:float):
	var s:Dictionary=w.s
	sync(s)
	if not sensed.is_empty():
		if sense_left(s)==0: sensed.clear()
		else:
			for i in range(sensed.size()-1,-1,-1):
				if not sensed[i].has("slot") or sensed[i].has("magnet"): sensed.remove_at(i)
	if indexed==0: return
	var center=cell(s.player)
	var reach:=PULL_REACH if pull_left(s)>0 else REACH
	var span:=ceili(reach/CELL)
	var remaining=CHECKS
	var radius2:=reach*reach
	var hero:Vector2=s.player
	var delay:=0
	var retry_key:String="retry" if not w.party else "retry_"+str(w.active_player)
	for y in range(center.y-span,center.y+span+1):
		for x in range(center.x-span,center.x+span+1):
			var key=Vector2i(x,y)
			if not cells.has(key): continue
			var lo:=Vector2(key)*CELL
			if hero.distance_squared_to(hero.clamp(lo,lo+Vector2.ONE*CELL))>radius2:continue
			var bucket:Array=cells[key]
			for j in range(bucket.size()-1,-1,-1):
				var drop:Dictionary=bucket[j]
				if drop.xp>0:
					if remaining==0 or hero.distance_squared_to(drop.p)>radius2:continue
					if s.tick<drop.get(retry_key,0):continue
					var phase:int=drop.get("phase",0)
					if s.time-drop.get("born",-1.)<.23+.017*(phase%8): continue
					remaining-=1
					if not w.clear_line(drop.p,s.player):
						if delay==0: delay=retry_window(center,span)
						drop[retry_key]=s.tick+maxi(delay,13+phase%7)
						continue
					drop.erase(retry_key)
					drop.magnet=s.time
					if w.party:drop.owner=w.active_player
					flight.append(drop)
				else:
					if s.player.distance_squared_to(drop.p)>=110*110: continue
					if s.time-w.performance_cue.get("at",-1.)>.6: w.gesture("pickup",.42,drop.p)
					w.field.collect(drop)
					release(s,drop)
				bucket[j]=bucket.back()
				bucket.pop_back()
			if bucket.is_empty(): cells.erase(key)
	if w.party and w.party.advancing:return
	advance_air(w,dt)

# Each airborne drop has exactly one recipient. Fly the shared list once,
# then issue one pickup receipt per recipient, even for a simultaneous pull.
func advance_air(w,dt:float,group:=false):
	if flight.is_empty(): return
	var s:Dictionary=w.s
	if wall_version!=w.cover_version or wall_count!=w.blocks.size():
		wall_cells.clear()
		wall_version=w.cover_version
		wall_count=w.blocks.size()
	var awards:={}
	var positions:={}
	var original:int=w.active_player
	if group:
		w.party.record()
		for slot in w.party.actors:
			if w.party.alive(slot.id):positions[slot.id]=slot.body.player
	else:positions[original]=s.player
	for i in range(flight.size()-1,-1,-1):
		var drop:Dictionary=flight[i]
		var target:int=drop.get("owner",1) if w.party else original
		if not positions.has(target):continue
		var to:Vector2=positions[target]
		var t:float=s.time-drop.magnet
		var next:Vector2=drop.p.move_toward(to,minf(MAX_SPEED,180.+3900.*t)*dt)
		var arrives:bool=t>=.10 and next.distance_squared_to(to)<=ARRIVAL*ARRIVAL
		if crosses_wall(w,drop.p,to if arrives else next):
			flight[i]=flight.back()
			flight.pop_back()
			drop.erase("magnet")
			drop.erase("owner")
			drop["retry_"+str(target) if w.party else "retry"]=s.tick+6
			var key=cell(drop.p)
			if not cells.has(key): cells[key]=[]
			cells[key].append(drop)
			continue
		drop.p=next
		if not arrives: continue
		if not awards.has(target):awards[target]=[0,0,0,[]]
		var row:Array=awards[target]
		row[0]+=drop.xp
		row[1]+=1
		row[2]+=drop.get("ammo",0)
		if drop.has("gun"):row[3].append(drop.gun)
		release(s,drop)
		flight[i]=flight.back()
		flight.pop_back()
	for id in awards:
		if group:w.party.focus(id)
		var row:Array=awards[id]
		for gun in row[3]:w.field.find_gun(gun)
		w.field.collect({"xp":row[0],"ammo":row[2]})
		w.fx.emit("xp",s.player,Vector2(row[0],row[1]))
	if group:w.party.focus(original)

# An orb in flight belongs to one living adventurer. If they leave the field,
# return it to the spatial index without duplicating its XP or ammunition.
func release_owner(s:Dictionary,id:int):
	for j in range(flight.size()-1,-1,-1):
		var drop:Dictionary=flight[j]
		if drop.get("owner",1)!=id:continue
		flight[j]=flight.back()
		flight.pop_back()
		drop.erase("owner")
		drop.erase("magnet")
		drop.retry=s.tick+2
		cells.get_or_add(cell(drop.p),[]).append(drop)
