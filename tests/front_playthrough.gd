extends SceneTree
## Count every physics tick with a stationary test defender. Remove enemies
## within the perimeter and simulate rations so the fixture reaches day 3.
func _initialize():
	var w=preload("res://world.gd").new()
	w.configure(false,true)
	var intercepted=0
	var first=0.
	var next=1
	var profile=preload("res://progress.gd").new()
	var folder="user://test_front/"+str(OS.get_process_id())
	if not profile.open("normal",folder) or not profile.start(w,[0,1,2],w.Catalog.goods(w.cfg)):
		quit(2)
		return
	for i in 86400:
		w.advance(1./60.,{})
		if w.s.hunger<42: w.s.hunger+=56
		if w.s.hp<60: w.s.hp+=40
		if i%6==0:
			for u in w.crowd.units:
				if u.hp>0 and u.p.distance_to(w.s.player)<210:
					if first==0: first=w.s.time
					intercepted+=1
					u.hp=0.
		if w.s.wave==next:
			print(w.s.time," wave ",next," active ",w.crowd.units.size()," intercepted ",intercepted," hp ",w.s.hp)
			next+=1
		if i==45599:
			if not profile.save(w,true) or not profile.open("normal",folder):
				quit(3)
				return
			w=preload("res://world.gd").new()
			w.restore(profile.data.active)
		if w.s.outcome!="": break
	if not profile.seal(w) or profile.data.pending.get("epilogue","")=="" or w.s.radio.seen.size()<12:
		quit(4)
		return
	print("COMPLETE ",w.s.outcome," tick ",w.s.tick," first contact ",first," reached perimeter ",intercepted)
	quit(int(w.s.outcome!="survive" or w.s.tick!=86400 or w.s.wave!=21 or first<70 or first>100))
