extends RefCounted
## People send requests only. Every purchase, cooldown, distance and capacity
## goes through the same campaign services, in the host's order for this tick.
const KNOWN=["interact","seal","dash","grenade","holster","pull","duty","light","lure","switch","build","use","move_item","recycle","deposit_all","drop","mod","ammo_type","skill_now","vest","serum","convert","scope","arm_slot","forge","house_act","operate","car","order_make","skip_order","dispatch","give_eq","job_act","fortify","extend_store","expand","remove","infuse","support","guard","job","take","load","meal","repair","roll","apply","engrave","fine","launch","cancel","ping","clear_pin","leave"]
const NUM_LIMIT:=16777215
const INPUT_BITS=["fire","jump","quiet","sprint","melee","reload"]

static func integer(v,low:int,high:int)->bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and v>=low and v<=high and v==int(v)

static func encode(cmd:Dictionary)->Array:
	var flags:=0
	for i in INPUT_BITS.size():
		if cmd.get(INPUT_BITS[i],false):flags|=1<<i
	if cmd.has("aim"):flags|=64
	var move:Vector2=cmd.get("move",Vector2.ZERO)
	var aim:Vector2=cmd.get("aim",Vector2.ZERO)
	var delta:Vector2=cmd.get("offset",Vector2.ZERO)
	return [flags,roundi(move.x),roundi(move.y),roundi(aim.x),roundi(aim.y),int(cmd.get("pick",0)),roundi(delta.x),roundi(delta.y)]

static func input(raw:Variant)->Dictionary:
	if not raw is Array or raw.size()!=8:return {}
	for i in 8:
		var cap:int=[127,1,1,2400,1800,NUM_LIMIT,250,250][i]
		if not integer(raw[i],0 if i in [0,5] else -cap,cap):return {}
	var flags:=int(raw[0])
	var data:={"move":Vector2(raw[1],raw[2])}
	for j in INPUT_BITS.size():
		if flags&(1<<j):data[INPUT_BITS[j]]=true
	if flags&64:data.aim=Vector2(raw[3],raw[4])
	if flags&1 and raw[5]>0:
		data.pick=int(raw[5])
		data.offset=Vector2(raw[6],raw[7])
	return data

static func request(key:String,n:=0,aux:=0,pt:=Vector2.ZERO,ids:=[])->Array:
	return [key,n,aux,roundi(pt.x*16.),roundi(pt.y*16.),ids.duplicate()]

static func accept(seat:int,raw:Variant,nitems:int)->Array:
	if not raw is Array or raw.size()!=6 or not raw[0] is String or raw[0] not in KNOWN:return []
	var kind:String=raw[0]
	if not integer(raw[1],0,NUM_LIMIT) or not integer(raw[2],-1,NUM_LIMIT):return []
	if not integer(raw[3],-87040,87040) or not integer(raw[4],-87040,87040) or not raw[5] is Array:return []
	var nums:Array=raw[5]
	if kind=="launch":
		if nums.size()!=nitems:return []
	elif kind in ["dispatch","job_act","give_eq"]:
		if nums.is_empty() or nums.size()>256:return []
	elif not nums.is_empty():return []
	var names:=[]
	var seen:={}
	for n in nums:
		if not integer(n,0,NUM_LIMIT):return []
		if kind!="launch":
			if seen.has(int(n)):return []
			seen[int(n)]=true
		names.append(int(n))
	var pos:=Vector2(raw[3],raw[4])/16.
	if kind in ["ping","dispatch"] and maxf(absf(pos.x),absf(pos.y))>4200.:return []
	return [seat,kind,int(raw[1]),int(raw[2]),pos,names]

static func apply(team,op:Array):
	var w=team.world
	var s:Dictionary=w.s
	var f=w.field
	var d:Dictionary=s.field
	var cfg:Dictionary=w.cfg
	var a:Dictionary=w.actor()
	var key:String=op[1]
	var n:int=op[2]
	var aux:int=op[3]
	var at:Vector2=op[4]
	var ids:Array=op[5]
	var count:int=cfg.items.size()
	if key in ["use","recycle","drop"] and n>=count:return
	if key in ["job_act","give_eq","dispatch"]:
		for j in ids:
			if j>=d.members.size():return
	if key in ["fortify","infuse","remove"]:
		if n>=s.buildings.size() or s.buildings[n].id!=aux:
			w.fail("该设施已变化，请重新选择")
			return
	match key:
		"interact":
			var nearby:Dictionary=w.nearest()
			if aux>=0 and nearby.get("id",-1)!=aux:
				w.fail("附近物品已被取走或已改变")
				return
			w.interact()
		"seal":w.rift.interact(w)
		"dash":f.dodge(at)
		"grenade":f.grenade(at)
		"holster":f.holster(not d.unarmed)
		"pull":w.energy.trigger(s)
		"duty":w.Duty.activate(w)
		"light":w.senses.toggle(w)
		"lure":w.senses.lure(w,at)
		"switch":f.switch_weapon()
		"build":
			if n<cfg.builds.size():w.build(n,at)
		"use":w.item(n)
		"move_item":
			if n>=count*2:return
			var j:=n%count
			if not w.near_base():w.fail("请在营地核心附近存取")
			elif f.Stock.move(w,j,n<count,int(cfg.stack[j]) if aux==1 else 1)==0:w.fail("物资不足或仓库已满")
		"recycle":f.Stock.salvage(w,n)
		"deposit_all":f.Stock.deposit_materials(w)
		"convert":f.Stock.salvage(w,1)
		"drop":
			if a.bag[n]<=0:return
			var goods:Array=w.Catalog.goods(cfg)
			goods[n]=mini(cfg.stack[n],a.bag[n])
			a.bag[n]-=goods[n]
			w.add_box(s.player,"cache",goods)
		"mod":f.modify(n)
		"scope":f.fit_scope(n)
		"ammo_type":f.swap_ammo()
		"skill_now":f.special()
		"vest":
			if d.armor>=100:w.fail("护甲已满")
			elif f.spend(6):d.armor=100
		"serum":
			if d.serum>0 and d.exposure>0:
				d.serum-=1
				d.exposure=maxf(0.,d.exposure-70.)
			else:w.fail("无血清或当前未感染")
		"arm_slot":
			if n<d.slots.size() and d.slots[n]>=0:f.select_slot(n)
		"forge":
			if n<cfg.guns.size() and aux>=0 and aux<d.slots.size():f.Production.gunsmith(f,n,aux)
		"house_act":
			if aux<0 or aux>=d.houses.size() or n>8 or f.nearby_house()!=aux:w.fail("请重新靠近这栋建筑")
			else:f.house_action(aux,n)
		"operate":
			if n/3<d.stations.size():f.operate_station(n/3,n%3)
		"car":
			if n>5:return
			var id:int=d.riding if d.riding>=0 else f.nearest_car()
			if id<0 or id!=aux:w.fail("附近车辆已改变，请重新选择")
			else:f.vehicle(n)
		"order_make":
			if aux>=1 and aux<=NUM_LIMIT and d.orders.size()<256:f.enqueue(n,aux)
			elif d.orders.size()>=256:w.fail("制作队列已满")
		"skip_order":
			var i:int=d.orders.find_custom(func(row):return row.get("ticket",-1)==aux)
			if i<0:w.fail("订单已完成或已取消")
			elif d.orders[i].get("owner",0)!=op[0] and op[0]!=1:w.fail("只有委托人或房主可以取消该订单")
			else:d.orders.remove_at(i)
		"dispatch":
			w.civilians.dispatch(w,ids,at)
			d.mark=at
		"give_eq":
			if n<4 and ids.size()==1:f.outfit(ids[0],n)
		"job_act":
			if n<f.JOBS.size():
				if n==9:d.mark=at if aux==1 else null
				f.order(ids,n,s.player)
		"fortify":f.fortify(n)
		"extend_store":f.extend_storage()
		"expand":f.expand()
		"remove":f.dismantle(n)
		"infuse":f.Resonance.transfer(f,n)
		"support":
			if n in [0,1,2]:f.support(n,at if n!=2 else s.player)
			elif n==3 and f.spend(5):d.shells+=1
		"guard","job","take","load","meal","repair":w.manage(key)
		"roll":w.Skills.roll(a,n,cfg)
		"apply":
			var before:float=w.life()
			if w.Skills.choose(a,n):s.hp+=w.life()-before
		"engrave":
			if n<cfg.mutations.size():f.engrave(cfg.mutations.keys()[n])
		"fine":
			if d.cash>=30:
				d.cash-=30
				d.bounty=0
			else:w.fail("需要 30 现金")
		"launch":
			if not w.project(ids):w.fail("请核对背包、信号和投影格数")
		"cancel":w.cancel_pad()
		"ping":
			team.markers[op[0]]={"p":at,"tick":s.tick}
			d.mark=at
		"clear_pin":
			team.markers.erase(op[0])
			d.mark=null

