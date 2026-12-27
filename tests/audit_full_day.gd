extends "res://tests/audit_base.gd"
func _initialize():
	var w=preload("res://world.gd").new()
	w.configure(true)
	w.start(89,[0,2,3],[180,16,4,3])
	w.s.nests.clear()
	w.crowd.units.clear()
	w.build(0,Vector2(-130,300))
	w.build(3,Vector2(5,115))
	w.field.recruit(Vector2.ZERO)
	w.field.order([0],2,w.s.player)
	for tick in 864000:
		w.advance(1./60,{})
		if tick==295000:
			var copy=w.snapshot()
			w=preload("res://world.gd").new()
			w.restore(copy)
		if w.s.outcome!="": break
	var ok=w.s.outcome=="survive" and w.s.tick==864000 and w.s.time==14400 and w.day()==15
	print("LONG checkpoint and end ",w.s.outcome," tick=",w.s.tick," time=",w.s.time," day=",w.day()," HP=",w.s.hp," stock=",w.s.ration," ok=",ok)
	quit(0 if ok else 1)
