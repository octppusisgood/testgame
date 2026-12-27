extends SceneTree
func _initialize():
	var w=preload("res://world.gd").new()
	w.configure(false,true)
	w.start(5,[0],[])
	w.crowd.units.clear()
	var dist={}
	var hit={}
	for n in w.s.nests:
		dist[n.id]=1e6
		for i in 3: w.Front.send(w,n,n.p,true,0)
	for i in 90*20:
		w.s.time=i*.05
		w.crowd.tick(.05,w)
		for u in w.crowd.units:
			dist[u.source]=minf(dist[u.source],u.p.distance_to(w.s.player))
			if dist[u.source]<105 and not hit.has(u.source): hit[u.source]=w.s.time
			if u.p.distance_to(w.s.player)<105: u.hp=0
		if w.crowd.units.is_empty(): break
	print("arrivals ",hit)
	print("stragglers ",w.crowd.units.map(func(u):return [u.source,u.p]))
	quit(int(hit.size()<10))
