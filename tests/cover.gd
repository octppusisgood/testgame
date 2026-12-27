extends SceneTree
const World=preload("res://world.gd")
const Damage=preload("res://city/damage.gd")
const Shot=preload("res://ballistics.gd")
var errors=0
var checks=0
func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)
func _initialize():
	var w=World.new()
	w.start(318,[],[0,0,0,0])
	w.s.field.free=true
	w.s.field.pause_spawn=true
	w.s.field.safe=true
	w.crowd.units.clear()
	for e in w.scenery:
		var h=e.house
		var from=w.field.base_entry({"p":h.p,"footprint":e.bounds})
		var dir=from.direction_to(h.p)
		w.s.player=from
		var aim=w.iso(h.p-from)-w.aim_offset
		var maxhp=h.get("max",1000.)
		expect(not w.blocked(from),"entry "+h.title)
		expect(w.blocked(h.p),"solid "+h.title)
		for amount in [15.,335.,350.]:
			Shot.launch(w,0,aim,dir,610.,amount,false)
			Shot.advance(w,.1)
			Shot.advance(w,.2)
		expect(is_equal_approx(h.hp,300.),"bullet contact "+h.title)
		expect(Damage.state(h)==3,"burning "+h.title)
		w.field.claim_house(h.id)
		expect(w.core().get("hp",0.)==300. and h.claimed,"take "+h.title)
		var copy=World.new()
		copy.restore(w.snapshot())
		var house=copy.s.field.houses[h.id]
		expect(house.claimed and Damage.state(house)==3 and copy.core().hp==300.,"restore "+h.title)
		w.field.blast_cover(from,190.,900.)
		expect(h.hp==0 and not h.claimed and w.core().is_empty(),"collapse "+h.title)
		expect(not w.blocked(h.p) and w.clear_line(from,h.p),"open "+h.title)
		expect(not w.field.claim_house(h.id),"cannot claim "+h.title)
	var after=World.new()
	after.restore(w.snapshot())
	for e in after.scenery:
		expect(not after.blocked(e.p) and Damage.state(e.house)==4,"restore ruins "+e.title)
	print("Cover checks ",checks," failures ",errors)
	quit(errors)
