extends RefCounted
## Resolve inputs, free space and output together. An order carries no prepaid resources.
const Stock=preload("res://supply/resources.gd")

static func output(f,i:int,gun:int,ammo:int)->Array:
	var cfg=f.cfg
	if cfg.outputs.has(i):return [cfg.outputs[i].item,int(cfg.outputs[i].count)]
	match i:
		0:return ["armor",50]
		1:return [3,1]
		2:return [2,2]
		3:
			if not f.uses_ammo(gun):return ["",0]
			var spec=cfg.guns[gun]
			if spec.item>=0 and ammo==0:return [spec.item,30]
			if spec.pool=="grenades":return ["grenades",2]
			return ["reserve",30 if f.is_firearm(gun) else 2]
		4:return ["energy",10]
		5:return ["serum",1]
	return ["",0]

static func obstruction(f,task:Dictionary,out:Array,local:bool,space:int)->String:
	var cfg=f.cfg
	var d=f.d
	if out[1]<=0:return "无需弹药"
	if not d.free:
		if d.parts<cfg.plans[task.id][3]:return "缺料"
		for i in cfg.ingredients.get(task.id,{}):
			var qty:int=cfg.ingredients[task.id][i]
			var stored:=mini(qty,d.warehouse[i])
			if qty>stored:
				if f.a.bag[i]+stored<qty:return "缺"+cfg.items[i]
				if not local:return "原料未入库"
			space+=stored
	if out[0] is int or out[0] is float:
		if space<out[1]:return "满仓"
	elif out[0]=="armor" and d.armor>=Stock.ARMOR_MAX:return "护甲已满"
	elif out[0]=="energy" and d.energy+out[1]>f.energy_limit()+.00001:return "异能仓已满"
	return ""

static func finish_batch(f,task:Dictionary,out:Array):
	var d=f.d
	if out[1]<=0:return
	if not d.free:
		d.parts-=int(f.cfg.plans[task.id][3])
		for i in f.cfg.ingredients.get(task.id,{}):
			var qty:int=f.cfg.ingredients[task.id][i]
			var stored:=mini(qty,d.warehouse[i])
			d.warehouse[i]-=stored
			if qty>stored:f.a.bag[i]-=qty-stored
	match out[0]:
		"armor":d.armor=minf(Stock.ARMOR_MAX,d.armor+out[1])
		"energy":Stock.energy(f,out[1])
		"serum","grenades":d[out[0]]+=out[1]
		"reserve":d.reserve[task.gun][task.ammo]+=out[1]
		_:d.warehouse[int(out[0])]+=out[1]

static func tick(f,dt:float):
	var d=f.d
	if d.orders.is_empty():return
	var seats:={}
	for site in f.base_nodes:
		if site.hp>0:seats[site.kind]=seats.get(site.kind,0)+1
	var local:bool=f.w.near_base()
	var free:int=f.capacity()-f.used_space()
	var completed:=[]
	var party=f.w.party
	var first:int=f.w.active_player
	for task in d.orders:
		if party:
			var owner:int=task.get("owner",first)
			if not party.alive(owner):
				task.state="委托人离场"
				continue
			party.focus(owner)
			local=f.w.near_base()
		var plan:Array=f.cfg.plans[task.id]
		var kind:String=plan[0]
		if not seats.has(kind):task.state="缺工作台"
		elif d.power<d.load:task.state="缺电"
		elif seats[kind]<=0:task.state="排队"
		else:
			var out:=output(f,task.id,task.gun,task.ammo)
			var blocked:=obstruction(f,task,out,local,free)
			if not blocked.is_empty():
				task.state=blocked
				continue
			seats[kind]-=1
			task.state="生产中"
			task.elapsed+=dt*(2. if f.s.get("command_until",0.)>f.s.time else 1.)*(1.+.25*f.a.stats.machine+.08*f.s.workers)*f.station_factor(kind)
			if task.elapsed<plan[2]:continue
			finish_batch(f,task,out)
			task.elapsed-=plan[2]
			task.count-=1
			free=f.capacity()-f.used_space()
			if task.count==0:completed.append(task)
	if party:party.focus(first)
	for task in completed:d.orders.erase(task)

static func result_label(f,i:int,gun:int,ammo:int)->String:
	if i==3 and not f.uses_ammo(gun):return "切换到枪械"
	var out:=output(f,i,gun,ammo)
	match out[0]:
		"armor":return "护甲 +50"
		"grenades":return "手雷 ×2"
		"energy":return "库存异能 +10"
		"serum":return "血清 ×1"
		"reserve":return (f.cfg.ammo[ammo].name if f.is_firearm(gun) else "火箭弹")+" ×"+str(out[1])
		_:return f.cfg.items[int(out[0])]+" ×"+str(out[1])

static func recipe_hint(f,i:int,gun:int,ammo:int,batches:int)->String:
	if i==3 and not f.uses_ammo(gun):return "当前装备无需弹药，切换武器后可安排生产。"
	var cfg=f.cfg
	var out:=output(f,i,gun,ammo)
	var label:=result_label(f,i,gun,ammo)
	var source:String=cfg.plans[i][0]
	for spec in cfg.builds:
		if spec[0]==source:
			source=spec[1]
			break
	var destination:String="入库" if out[0] is int or out[0] is float else "直接补充"
	var lines:=[TIER[grade(cfg,cfg.ingredients.get(i,{}))]+"   "+label+"  ·  "+destination+"  ·  "+source]
	lines.append("共 %d 批   制造材料 %d / %d"%[batches,f.d.parts,int(cfg.plans[i][3])*batches])
	for j in cfg.ingredients.get(i,{}):
		var need:int=cfg.ingredients[i][j]*batches
		var have:int=f.d.warehouse[j]+(f.a.bag[j] if f.w.near_base() else 0)
		var line:String="%s   %d / %d"%[cfg.items[j],have,need]
		if need>have:line+="   缺 %d   ·   %s"%[need-have,source_hint(f,j)]
		lines.append(line)
	if not f.w.near_base():lines.append("离开核心后只使用仓库中的原料")
	if i==3:lines.append("锁定下单时的武器与弹种")
	return "\n".join(lines)

static func source_hint(f,i:int)->String:
	var places:Array=f.cfg.origins.get(i,[])
	if places.is_empty():return "探索获取"
	return "、".join(places.slice(0,3))

static func item_hint(f,i:int)->String:
	var spec:Dictionary=f.cfg.goods[i]
	var result:=[spec.name+"   ·   每格 %d   ·   单价 %d 点"%[f.cfg.stack[i],f.cfg.sell[i]]]
	var effect:String=spec.get("effect","")
	if Stock.NAMES.has(effect):
		result.append(Stock.NAMES[effect]+" "+Stock.number(spec.get("power",1))+("   ·   同类间隔 %s 秒"%Stock.number(spec.lockout) if spec.get("lockout",0)>0 else ""))
	if spec.get("after","")!="":
		result.append("%s 秒内合计%s +%s"%[Stock.number(spec.duration),Stock.NAMES[spec.after],Stock.number(spec.after_power)])
	if spec.get("description","")!="" and (effect in ["gear",""] or i<4):result.append(spec.description)
	if f.cfg.used_by.has(i):
		var plans=[]
		for j in f.cfg.used_by[i]:plans.append(f.cfg.plans[j][1])
		result.append("用于 "+"、".join(plans.slice(0,3))+(" 等 %d 项"%plans.size() if plans.size()>3 else ""))
	if f.cfg.arm_uses.has(i):
		var names=[]
		for k in f.cfg.arm_uses[i]:names.append(f.cfg.guns[k].name)
		result.append("可造 "+"、".join(names.slice(0,3))+(" 等 %d 款"%names.size() if names.size()>3 else ""))
	if not f.cfg.origins.get(i,[]).is_empty():result.append("来源 "+source_hint(f,i))
	return "\n".join(result)


const TIER:=[
	"基础","进阶","高阶"
]
static func grade(cfg,need:Dictionary)->int:
	if need.is_empty():return 0
	if need.size()>1:return 2
	var row:Dictionary=cfg.goods[need.keys()[0]]
	return 2 if "加工材料" in row.get("tags",[]) or row.get("rarity","") in ["rare","epic"] else 1

static func gunsmith(f,index:int,slot:int)->bool:
	var cfg=f.cfg
	var d=f.d
	if index<0 or index>=cfg.guns.size() or slot<0 or slot>=d.slots.size():return false
	if cfg.guns[index].has("owner") and index not in d.guns:
		return f.w.fail("基金会配发武器   ·   "+preload("res://hero/roster.gd").read(cfg.guns[index].owner).call+" 专属")
	if index in d.guns:return f.assign_slot(slot,index)
	if f.s.hp<=0 or f.s.outcome!="":return false
	var need:Dictionary=cfg.arm_inputs.get(index,{})
	var local:bool=f.w.near_base()
	if not d.free:
		var cost:int=cfg.guns[index].cost
		if d.parts<cost:return f.w.fail("还缺 %d 制造材料，搜刮建筑或拆解多余建材"%(cost-d.parts))
		# Check the entire bill first, including the last rare part. No partial debit.
		for j in need:
			var count:int=f.a.bag[j]+(d.warehouse[j] if local else 0)
			if count<need[j]:
				if count+d.warehouse[j]>=need[j] and not local:return f.w.fail("靠近营地核心后可使用仓库的"+cfg.items[j])
				return f.w.fail("还缺 %d %s   ·   %s"%[need[j]-count,cfg.items[j],source_hint(f,j)])
		d.parts-=cost
		for j in need:
			var stored:=mini(need[j],d.warehouse[j]) if local else 0
			d.warehouse[j]-=stored
			f.a.bag[j]-=need[j]-stored
	f.find_gun(index)
	return f.assign_slot(slot,index)

static func gun_hint(f,index:int)->String:
	var cfg=f.cfg
	if cfg.guns[index].has("owner"):return "基金会配发   ·   选择 "+preload("res://hero/roster.gd").read(cfg.guns[index].owner).call+" 出战时获得"
	var need:Dictionary=cfg.arm_inputs.get(index,{})
	var lines:=[TIER[grade(cfg,need)]+"制造   ·   制造材料 %d / %d"%[f.d.parts,cfg.guns[index].cost]]
	var local:bool=f.w.near_base()
	for j in need:
		var count:int=f.a.bag[j]+(f.d.warehouse[j] if local else 0)
		var line:String="%s   %d / %d"%[cfg.items[j],count,need[j]]
		if count<need[j]:
			line+="   ·   "+("仓库中有 %d 件"%f.d.warehouse[j] if not local and f.d.warehouse[j]>0 else source_hint(f,j))
		lines.append(line)
	if not need.is_empty():lines.append("仅首次制造扣料，靠近核心可直接使用仓库库存")
	return "\n".join(lines)

