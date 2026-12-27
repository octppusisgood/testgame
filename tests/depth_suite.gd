extends RefCounted
## Compare the packed depth keys with the original per-row draw order.
class Recorder extends "res://painter.gd":
	var sequence=[]
	func draw_enemy(e,body:Vector2):
		sequence.append([e.uid,body])
	func object(e,p:Vector2):
		sequence.append([e.id,p])

func run(a):
	var w=a.scene("swarm")
	var view=Recorder.new()
	view.game=w
	w.look=Vector2(20.25,-13.)
	for x in [0.,-w.City.TOWN+15.,-w.City.TOWN-134.]:
		w.s.player=Vector2(x,300)
		for count in [500,1000,101]:
			var props=[]
			var rows={}
			w.crowd.units.clear()
			for i in 20:
				var p=w.screen(w.s.player+Vector2.ONE*(i*14-140))
				props.append([p.y,{"id":-i-1},p])
				var k=roundi(p.y)
				if not rows.has(k): rows[k]=[]
				rows[k].append([-i-1,p])
			for i in count:
				var p=w.s.player+Vector2.from_angle(i*2.39996)*float(i%655)
				if i%10==0: p=w.s.player
				if i%17==2: p+=Vector2(3200,0)
				var hp=0 if i%19==0 else 50
				w.crowd.units.append({"uid":i,"p":p,"hp":hp})
				var pt=w.screen(p)
				if hp==0 or pt.x< -104 or pt.x>1384 or pt.y< -32 or pt.y>892: continue
				var k=roundi(pt.y)
				if not rows.has(k): rows[k]=[]
				rows[k].append([i,pt])
			var expected=[]
			var keys=rows.keys()
			keys.sort()
			for key in keys: expected.append_array(rows[key])
			view.sequence.clear()
			view._draw_dense(props)
			a.check(view.sequence==expected,"depth, projection, culling and ties x=%s n=%d"%[x,count])
	view.free()

