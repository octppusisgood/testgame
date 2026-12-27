extends SceneTree
const Archive=preload("res://coop/archive.gd")
const Orders=preload("res://coop/orders.gd")
var errors:=0
var checks:=0
func _initialize():call_deferred("test")
func check(ok:bool,what:String):
	checks+=1
	if not ok:errors+=1;push_error(what)

func test():
	var seats:=[1,2,3,4,5]
	var world=Archive.start(87440,1,seats,1)
	var other=Archive.start(87440,1,seats,5)
	var join=null
	var bytes:=0
	var at:=Time.get_ticks_msec()
	for i in 1150:
		var commands:={}
		var orders:=[]
		for id in seats:
			var ctl:Dictionary={"move":Vector2.from_angle(float(i/130)*1.57+id),"aim":Vector2.from_angle(i*.035+id)*385.,"fire":i%70<20,"sprint":i%80<29,"jump":i%130==0}
			commands[id]=Orders.input(Orders.encode(ctl))
			if i%116==0:orders.append(Orders.accept(id,Orders.request("grenade",0,0,Vector2(id*93,300)),world.cfg.items.size()))
			if i%500==0:orders.append(Orders.accept(id,Orders.request("pull"),world.cfg.items.size()))
			if i%400==0:orders.append(Orders.accept(id,Orders.request("switch"),world.cfg.items.size()))
			if i%267==0:orders.append(Orders.accept(id,Orders.request("dash",0,0,Vector2.LEFT),world.cfg.items.size()))
		world.party.advance(commands,orders)
		other.party.advance(commands,orders)
		if join:join.party.advance(commands,orders)
		if i==129 or i==387 or i==876:
			var payload:=Archive.serialize(Archive.checkpoint(world))
			bytes=payload.size()
			var data:=Archive.decode(payload)
			join=Archive.restore(data,3)
			check(join!=null,"join at %d"%i)
			if not join:break
		if i%24==0 or i==129 or i==387 or i==876 or i==1149:
			var target:int=world.party.imprint()
			check(target==other.party.imprint(),"sim at %d"%i)
			if join:check(target==join.party.imprint(),"join at %d"%i)
			if errors:
				if join:explain(world,join)
				break
	print("COOP REPLAY checks=",checks," errors=",errors," tick=",world.s.tick," bytes=",bytes," ms=",Time.get_ticks_msec()-at," batch=",Archive.fingerprint())
	quit(int(errors>0))

func explain(w,q):
	var a=Archive.checkpoint(w)
	var b=Archive.checkpoint(q)
	for k in a:
		if a[k]==b.get(k):continue
		if a[k] is Dictionary:
			for j in a[k]:
				if a[k][j]!=b[k].get(j):print("differ ",k,".",j," ",str(a[k][j]).left(75)," ",str(b[k].get(j)).left(75))
		elif a[k] is Array:print("differ ",k,"[] ",a[k].size()," ",b[k].size())
		else:print("differ ",k," ",a[k]," ",b[k])

