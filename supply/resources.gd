extends RefCounted
## One transaction path for campaign play, the content workbench, and cooperative input.
const NAMES={"heal":"生命","stamina":"体力","food":"饱食","armor":"护甲","serum":"降低感染","energy":"库存异能","fuel":"燃料","parts":"制造材料","cash":"现金","shells":"炮弹","grenades":"手雷"}
const GROUPS=["全部","补给","原料","装备","后勤"]
const SURVIVAL=["heal","food","stamina","serum","armor"]
const ARMOR_MAX:=100.
const PARTS_PER_WOOD:=4

static func setup(d:Dictionary):
	if not d.has("supply_ready"):d.supply_ready={}
	if not d.has("recovery"):d.recovery=[]

static func group(spec:Dictionary)->int:
	var effect=spec.get("effect","")
	if effect=="gear":return 3
	if effect in SURVIVAL:return 1
	if effect in ["parts",""] and spec.id!="ammo":return 2
	return 4

static func number(n:float)->String:
	return str(int(n)) if n==int(n) else String.num(n,1)

static func valid_count(v:Variant)->bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(v) and v>=0 and v<=9007199254740991. and v==int(v)

static func ready_in(w,spec:Dictionary)->float:
	return maxf(0.,w.s.field.supply_ready.get(spec.get("effect",""),0.)-w.s.time)

static func energy(f,amount:float)->float:
	if amount<=0.:return 0.
	var old:float=f.d.energy
	var got:=clampf(float(f.energy_limit())-old,0.,amount)
	f.d.energy=old+got
	if old<=0. and got>0.:f.power_grid(0.)
	return got

static func apply(w,kind:String,power:float)->bool:
	var s=w.s
	var d=s.field
	match kind:
		"heal":
			var cap:float=w.life()
			if s.hp>=cap or s.hp<=0:return false
			s.hp=minf(cap,s.hp+power)
		"food":
			if s.hunger>=100.:return false
			s.hunger=minf(100.,s.hunger+power)
		"stamina":
			var cap:float=w.field.endurance()
			if s.stamina>=cap:return false
			s.stamina=minf(cap,s.stamina+power)
		"serum":
			if d.exposure<=0:return false
			d.exposure=maxf(0.,d.exposure-power)
		"armor":
			if d.armor>=ARMOR_MAX:return false
			d.armor=minf(ARMOR_MAX,d.armor+power)
		_:return false
	return true

static func tick(w,dt:float):
	var ongoing:Array=w.s.field.recovery
	for j in range(ongoing.size()-1,-1,-1):
		var effect:Dictionary=ongoing[j]
		var slice:=minf(effect.left,dt)
		apply(w,effect.effect,slice*effect.rate)
		effect.left-=slice
		if effect.left<=.00001:ongoing.remove_at(j)

static func consume(w,i:int)->bool:
	if i<0 or i>=w.cfg.goods.size() or w.s.hp<=0 or w.s.outcome!="":return false
	var a=w.actor()
	var s=w.s
	var f=w.field
	var d=s.field
	var row:Dictionary=w.cfg.goods[i]
	var kind:String=row.get("effect","")
	if kind=="gear":return f.wear(i)
	if a.bag[i]<=0:return w.fail("背包里没有"+row.name)
	if kind=="":return w.fail("原料可以用于生产或回收")
	var wait:=ready_in(w,row)
	if wait>0.:return w.fail("同类补给还需 %.1f 秒"%wait)
	var n:float=row.get("power",{"heal":45.,"food":56.,"stamina":30.}.get(kind,1.))
	if kind in SURVIVAL:
		if kind=="food" and s.hunger>92:return w.fail("饱食度充足")
		if kind=="heal":n+=15*a.stats.heal+d.perks[6]+f.mut("elixir")
		if not apply(w,kind,n):
			return w.fail("没有感染，无需使用" if kind=="serum" else NAMES[kind]+"已满")
		if kind=="heal":
			s.stamina=minf(f.endurance(),s.stamina+f.endurance()*f.mut("field_aid")*.01)
			d.treat=8.
		if not row.get("after","").is_empty():
			d.recovery.append({"effect":row.after,"rate":float(row.after_power)/row.duration,"left":float(row.duration)})
	else:
		match kind:
			"energy":
				if d.energy+n>f.energy_limit()+.00001:return w.fail("异能仓还需 %s 点空间"%number(d.energy+n-f.energy_limit()))
				energy(f,n)
			"fuel":
				var cold:bool=d.fuel<=0
				d.fuel+=n
				if cold:f.power_grid(0.)
			"parts","grenades","shells","cash":d[kind]+=int(n)
			_:return false
	if row.get("lockout",0)>0:d.supply_ready[kind]=s.time+row.lockout
	a.bag[i]-=1
	w.gesture("eat" if kind in ["food","stamina"] else ("treat" if kind in SURVIVAL else "pickup"),.84)
	return true

static func salvage(w,i:int)->bool:
	if i<0 or i>=w.cfg.goods.size() or w.actor().bag[i]<=0:return w.fail("缺少可拆解的随身物资")
	var row:Dictionary=w.cfg.goods[i]
	var gain:int=PARTS_PER_WOOD if i==1 else row.get("salvage",0)
	if gain<=0:return w.fail("该物品不可回收")
	w.actor().bag[i]-=1
	w.s.field.parts+=gain
	w.info("%s 已拆解   ·   制造材料 +%d"%[row.name,gain])
	return true

static func move(w,i:int,to_stock:bool,qty:int)->int:
	if i<0 or i>=w.cfg.items.size() or qty<1 or not w.near_base():return 0
	var src:Array=w.actor().bag if to_stock else w.s.field.warehouse
	var dest:Array=w.s.field.warehouse if to_stock else w.actor().bag
	var n:=mini(qty,src[i])
	if to_stock:n=mini(n,w.field.storage_left())
	if n<1:return 0
	src[i]-=n
	dest[i]+=n
	return n

static func deposit_materials(w)->int:
	if not w.near_base():
		w.fail("请靠近营地核心")
		return 0
	var total:=0
	for i in w.cfg.goods.size():
		if group(w.cfg.goods[i])!=2 or i==1:continue
		total+=move(w,i,true,w.actor().bag[i])
	if total>0:w.info("已入库 %d 件原料，建材仍随身携带"%total)
	else:w.fail("仓库已满" if w.field.storage_left()==0 else "背包中没有原料")
	return total

