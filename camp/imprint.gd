extends RefCounted
## Hardware and charge are independent. Old saves keep dormant charge below the unlock.
const MAX_LEVEL:=5
const UNLOCK:=3
const MATERIALS:=15
const HP_PER_LEVEL:=80
const Rules=preload("res://void_weapon.gd")
const RANGE:=375.
const TRANSFER:=20
const YIELD:=5
const EFFECT={
	"core":"核心供电","barricade":"伤害减免","wall":"伤害减免","spikes":"地刺伤害",
	"tower":"覆盖半径","radar":"信号增益","lamp":"照明半径","containment":"异能容量","storage":"仓库扩容量",
	"generator":"发电量","solar":"发电量","windmill":"发电量","anomaly_gen":"发电量",
	"gun":"炮塔伤害","mortar":"炮击伤害","cannon":"炮击伤害","hmg":"机枪伤害",
	"lab":"工人产速","workbench":"制弹速度","converter":"转换速度","fabricator":"制造速度",
	"food_synth":"生产速度","med_station":"制药速度","potion_brewer":"血清产速"
}

static func level(b:Dictionary)->int:
	return clampi(b.get("up",0),0,MAX_LEVEL)

static func unlocked(b:Dictionary)->bool:
	return level(b)>=UNLOCK

static func phase(b:Dictionary)->int:
	return Rules.stage(b.imprint) if b.has("imprint") and unlocked(b) else 0

static func factor(level:int)->float:
	return 1.+level*.05

static func bonus(b:Dictionary)->float:
	return factor(phase(b))

static func tag(b:Dictionary)->String:
	var n:=phase(b)
	return (" Lv.%d"%level(b) if level(b)>0 else "")+(" · "+Rules.LABEL[n]+"异化" if n>0 else "")

static func nearby(b:Dictionary,pos:Vector2)->bool:
	return b.hp>0 and b.p.distance_squared_to(pos)<=RANGE*RANGE

static func add(b:Dictionary,amount:int)->bool:
	if amount<=0 or b.hp<=0 or not unlocked(b):return false
	var old:=phase(b)
	if old==4:return false
	b.imprint=mini(b.get("imprint",0)+amount,Rules.rules.thresholds[4])
	return phase(b)!=old

static func absorb(field,amount:int):
	if amount<=0:return
	var changed:=false
	for b in field.s.buildings:
		if unlocked(b) and nearby(b,field.s.player) and add(b,amount):changed=true
	if changed:field.power_grid(0.)

static func cost(b:Dictionary,available:float)->int:
	if not unlocked(b):return 0
	var n:=phase(b)
	if n>=4:return 0
	var gap:int=int(Rules.rules.thresholds[n+1])-b.get("imprint",0)
	return clampi(floori(available),0,mini(TRANSFER,ceili(float(gap)/YIELD)))

static func transfer(field,index:int)->bool:
	if index<0 or index>=field.s.buildings.size():return false
	var b:Dictionary=field.s.buildings[index]
	if not nearby(b,field.s.player):return field.w.fail("请靠近完好的设施")
	if not unlocked(b):return field.w.fail("设施升至 3 级后才能异化")
	if phase(b)==4:return field.w.fail("已完全异化")
	var spend:=cost(b,field.d.energy)
	if spend<=0:return field.w.fail("需要至少 1 点库存异能")
	field.d.energy-=spend
	var changed:=add(b,spend*YIELD)
	if changed or field.d.energy<=0:field.power_grid(0.)
	if changed:
		field.w.info(Rules.LABEL[phase(b)]+"异化   ·   "+effect(b))
	return true

static func progress(b:Dictionary)->String:
	if not unlocked(b):return "3 级恢复异化" if b.get("imprint",0)>0 else "3 级解锁异化"
	var n:=phase(b)
	if n==4:return "完全异化"
	return "%s  %d/%d"%[Rules.LABEL[n],b.get("imprint",0),Rules.rules.thresholds[n+1]]

static func effect(b:Dictionary)->String:
	return "%s +%d%%"%[EFFECT.get(b.kind,"效能"),phase(b)*5]

