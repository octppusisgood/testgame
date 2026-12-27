extends SceneTree
const World=preload("res://world.gd")
var failures:=0
var total:=0
func check(condition:bool,msg:String):
	total+=1
	if not condition:
		failures+=1
		push_error(msg)

func tick(w,n:int):
	for i in n:
		w.s.tick+=1
		w.s.time=w.s.tick/60.
		w.pickups(1./60.)

func earned(a)->int:
	var value=a.xp
	for level in range(1,a.level): value+=25+level*5
	return value

func _initialize():
	var w=World.new()
	w.start(541,[0,1,2],[0,0,0,0])
	var s=w.s
	var at=s.player
	var p=at+Vector2(0,-140)
	w.crowd.units.clear()
	for i in 27:
		var before=s.drops.size()
		w.rift.spawn(w,p,i,false)
		var u=w.crowd.units.back()
		u.open=1.
		w.crowd.hit(u,999999.,w)
		w.crowd.hit(u,999999.,w)
		check(s.drops.size()-before==[1,1,2,2,2,3,3,4,5][i/3] and s.kills==i+1,"species "+str(i))
	check(s.drops.filter(func(e):return e.has("gun")).size()==2,"gun count")
	check(s.drops.filter(func(e):return e.get("ammo",0)>0).size()==27,"ammo count")
	var expected:=0
	for e in s.drops: expected+=e.xp
	tick(w,12)
	check(earned(w.actor())==0 and w.energy.flight.is_empty(),"delayed")
	tick(w,11)
	check(not w.energy.flight.is_empty() and earned(w.actor())==0,"in flight")
	var copy=World.new()
	copy.restore(w.snapshot())
	for q in [w,copy]:
		tick(q,120)
		check(q.s.drops.is_empty() and q.energy.flight.is_empty() and q.energy.cells.is_empty(),"cleanup")
		check(earned(q.actor())==expected and q.actor().bag[0]==54,"rewards once")
		check(q.field.charge(q.s.field.weapon)==expected and q.field.charge(0)==0,"imprint once after collection")
	check(copy.s.field.guns==w.s.field.guns,"weapon retained")
	w.field.deal(s.boss,99999)
	check(s.drops.size()==5,"gate guardian")
	w.start(542,[],[0,0,0,0])
	s=w.s
	w.blocks.append(Rect2(at+Vector2(-55,-89),Vector2(110,3)))
	w.energy.spill(s,at+Vector2(0,-42),0)
	for i in 500: w.energy.spill(s,p,0)
	# Equal ages put the accessible drop behind 500 blocked requests.
	for drop in s.drops: drop.born=-1.
	tick(w,120)
	check(earned(w.actor())==6,"wall cannot starve a reachable neighbour")
	check(w.energy.flight.is_empty() and s.drops.size()==500,"blocked")
	w.blocks.pop_back()
	tick(w,150)
	check(earned(w.actor())==3006 and s.drops.is_empty(),"all 500 collected")
	var far=at+Vector2(720,0)
	for i in 5000: w.energy.spill(s,far+Vector2(i%24,0),0)
	s.drops.append({"p":p,"xp":4,"ammo":2,"born":0.})
	tick(w,90)
	check(s.drops.size()==5000 and earned(w.actor())==3010,"legacy and far")
	var pick=w.energy.nearest(s,far)
	w.energy.take_ground(s,pick)
	check(s.drops.size()==4999 and not pick.has("slot"),"worker pickup")
	w.start(543,[],[0,0,0,0])
	s=w.s
	var wall=Rect2(at+Vector2(-60,-80),Vector2(120,3))
	w.blocks.append(wall)
	w.cover_version+=1
	s.player=at+Vector2(0,-235)
	w.energy.spill(s,at+Vector2(0,-115),0)
	tick(w,17)
	check(w.energy.flight.size()==1,"launch on same side")
	s.player=at
	tick(w,55)
	check(w.energy.flight.is_empty() and s.drops.size()==1 and s.drops[0].p.y<wall.position.y and earned(w.actor())==0,"no homing through a wall after a turn")
	var restored=World.new()
	restored.restore(w.snapshot())
	restored.blocks.append(wall)
	restored.cover_version+=1
	restored.s.player=at+Vector2(0,-130)
	tick(restored,55)
	check(earned(restored.actor())==6 and restored.s.drops.is_empty(),"turn back to collect after restore")
	w.blocks[w.blocks.size()-1]=Rect2(at+Vector2(480,0),Vector2(5,80))
	w.cover_version+=1
	tick(w,65)
	check(earned(w.actor())==6 and s.drops.is_empty(),"wall revision invalidates the flight cache")
	w.blocks.append(Rect2(at+Vector2(-7,-5),Vector2(14,1)))
	w.cover_version+=1
	w.energy.add(s,{"p":at+Vector2(0,-9),"xp":7,"magnet":s.time-.3})
	tick(w,1)
	check(earned(w.actor())==6 and s.drops.size()==1 and w.energy.flight.is_empty(),"last step respects thin walls")
	print("ENERGY ",total," failures ",failures)
	quit(1 if failures>0 else 0)

