extends RefCounted
## Public IDs belong to the catalog. Numeric positions are per-session caches.
## The legacy prefixes are compatibility keys for R5.1 snapshots and artwork.
const Guard=preload("res://content_guard.gd")
const Studio=preload("res://studio_rules.gd")
const LEGACY={
	"recipes":["armor","medkit","food","ammo","energy","serum"],
	"slots":["主槽","副槽"],
	"items":["ammo","wood","food","medkit"],
	"weapons":["pistol","smg","shotgun","rifle","sniper","lmg","grenade","rpg","melee"],
	"mods":["mag","sight","suppressor","power"],
	"scopes":["none","red","2x","4x","8x"],
	"ammo":["standard","ap","fire"]}
const BASE_MODS=["扩容","瞄具","消音","异能"]
const BASE_SCOPES=["卸下","红点","二倍","四倍","八倍"]
const BASE_AMMO=["普通弹","穿甲弹","燃烧弹"]
static var cache:Dictionary={}
static var valid=true
static var diagnostic=""
static func preview_key()->String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--studio-pack="):
			var slug=arg.trim_prefix("--studio-pack=")
			if slug.is_valid_identifier(): return slug
	return ""

const Roster=preload("res://hero/roster.gd")
static func rules(signatures:=true)->Dictionary:
	if cache.is_empty():
		var path="res://data/content.json"
		if OS.has_feature("template"):
			var external=OS.get_executable_path().get_base_dir().path_join("content.json")
			if FileAccess.file_exists(external): path=external
		var args=OS.get_cmdline_user_args()
		var key=preview_key()
		if key!="":
			var base=OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
			path=base.path_join("Studio/cache/"+key+".json")
		if "--content-demo" in args: path="res://data/content_demo.json"
		var builtin="--builtin" in args
		var pack={} if builtin else JSON.parse_string(FileAccess.get_file_as_string(path))
		cache=build(pack) if pack is Dictionary else {}
		if cache.is_empty():
			valid=false
			diagnostic="配置读取失败。请在内容工作台检查 content.json  ·  "+Guard.failure
			push_error(diagnostic)
			cache=build({})
	var resolved:Dictionary=cache.duplicate(true)
	if signatures:Roster.extend(resolved)
	return resolved

static func build(pack:Dictionary)->Dictionary:
	if not Guard.validate(pack): return {}
	var c=JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json"))
	c.ids=LEGACY.duplicate(true)
	c.slot_names=c.ids.slots
	c.mods=[]
	c.scopes=[]
	c.ammo=[]
	c.goods=[]
	c.loot=[]
	c.extra_items=[]
	c.crate_pool=[]
	for i in c.items.size():
		c.goods.append({"id":LEGACY.items[i],"name":c.items[i],"buy":int(c.shop[i][1]),"icon":24+i,"effect":["","","food","heal"][i],"power":[0,0,56,45][i]})
	for i in BASE_MODS.size(): c.mods.append({"id":LEGACY.mods[i],"name":BASE_MODS[i],"cost":4})
	for i in BASE_SCOPES.size(): c.scopes.append({"id":LEGACY.scopes[i],"name":BASE_SCOPES[i],"reach":.06*i,"zoom":i})
	for i in BASE_AMMO.size(): c.ammo.append({"id":LEGACY.ammo[i],"name":BASE_AMMO[i],"style":i,"speed":[1.,1.19,.91][i],"damage":1.})
	# Art templates describe nine existing poses, not the number of weapons.
	var source=c.guns
	c.guns=[]
	for i in LEGACY.weapons.size():
		var proto=source.filter(func(g):return g.key==LEGACY.weapons[i])
		if proto.size()!=1: return {}
		var gun=proto[0]
		gun.art=i
		gun.kind="melee" if gun.get("melee",false) else ("rocket" if gun.get("rocket",false) else ("grenade" if gun.get("explosive",false) else "gun"))
		gun.cooldown_skill=[8.,14.,12.,12.,15.,18.,12.,20.,8.][i]
		gun.cost=8
		gun.loot=gun.kind=="gun"
		gun.pool="ammo" if gun.key=="smg" else ("grenades" if gun.kind=="grenade" else "")
		c.guns.append(gun)
	if not pack.get("slots",[]) is Array: return {}
	for name in pack.get("slots",[]):
		if not name is String or name.strip_edges().is_empty() or name in c.slot_names: return {}
		c.slot_names.append(name)
	for section in ["items","mods","scopes","ammo","weapons"]:
		if not pack.get(section,[]) is Array: return {}
		for entry in pack.get(section,[]):
			if not entry is Dictionary or not entry.get("id","") is String or not entry.get("name","") is String: return {}
			var id=entry.get("id","")
			if id.strip_edges().is_empty() or entry.get("name","").strip_edges().is_empty() or id in c.ids[section]: return {}
			for key in ["stack","sell","buy","cost","power","damage","mag","range","reload","cooldown","speed","cooldown_skill","spread","pellets","penetrate","radius","reach","zoom","rate","armor","capacity","style","icon","velocity","noise"]:
				if not entry.has(key): continue
				if typeof(entry[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(entry[key]): return {}
				if (section=="mods" and key in ["damage","rate","reload","mag","spread","noise","velocity"]) or (section=="items" and key in ["speed","armor","damage"]):
					if entry[key]< -1.: return {}
					continue
				if entry[key]<0: return {}
				if key in ["stack","sell","buy","cost","mag","pellets","penetrate","style","icon"] and int(entry[key])!=entry[key]: return {}
			match section:
				"items":
					if id=="grenades" or entry.get("stack",0)<1 or entry.get("sell",-1)<0: return {}
					if entry.get("effect","") not in ["","heal","food","stamina","gear","armor","energy","fuel","parts","serum","grenades","shells","cash"]: return {}
					if entry.get("effect","")=="gear" and (not entry.get("slot","") is String or entry.get("slot","").strip_edges().is_empty()): return {}
					if not entry.has("icon"): entry.icon=28
					if entry.icon>55: return {}
					if entry.get("crate",true): c.crate_pool.append(c.items.size())
					c.extra_items.append(c.items.size())
					c.goods.append(entry)
					c.items.append(entry.name)
					c.stack.append(int(entry.stack))
					c.sell.append(int(entry.sell))
				"weapons":
					if id.begins_with(Roster.PREFIX) and id.trim_prefix(Roster.PREFIX) in Roster.IDS:
						Guard.failure="该武器编号属于基金会专武，请更换编号 "+id
						return {}
					var art=LEGACY.weapons.find(entry.get("template",""))
					if art<0 or not entry.get("loot",false) is bool or not entry.get("pool","") is String: return {}
					var g=c.guns[art].duplicate(true)
					# Only override gameplay values. Pose, animation and fire mode
					# must still agree with the template.
					for key in ["name","mag","damage","reload","cooldown","spread","range","pellets","penetrate","radius","velocity","noise","cost","cooldown_skill","loot","pool","traits","attrs","ingredients","skin","body_png","action_png","magazine_png","description","rarity","tags","tint","size","muzzle","kick","crit","critical","headshot","falloff_start","falloff_end","falloff_floor","knockback","burn_time","flash_size","reach_melee"]:
						if entry.has(key): g[key]=entry[key]
					if not entry.has("pool") and g.kind=="gun": g.pool=""
					if g.pool=="grenades" and g.kind!="grenade": return {}
					if g.pool not in ["","grenades"] and not g.pool in c.ids.items: return {}
					if g.get("mag",1)<1 or g.cooldown<=0 or g.cooldown_skill<=0 or g.get("reload",1)<=0 or g.get("pellets",1)<1 or g.get("velocity",1)<=0: return {}
					g.key=id
					c.guns.append(g)
				"mods": c.mods.append(entry)
				"scopes": c.scopes.append(entry)
				"ammo":
					if entry.get("style",0)>=BASE_AMMO.size() or entry.get("speed",1.)<=0: return {}
					c.ammo.append(entry)
			c.ids[section].append(id)
	if not Studio.apply(c,pack): return {}
	for j in c.goods.size():
		var spec=c.goods[j]
		if spec.has("buy") and spec.buy<c.stack[j]*c.sell[j]: return {}
	c.index={}
	for section in c.ids:
		c.index[section]={}
		for i in c.ids[section].size(): c.index[section][c.ids[section][i]]=i
	c.origins={}
	for index in c.goods.size():
		var row:Dictionary=c.goods[index]
		var places:=[]
		for drop in c.drops:
			if drop.item!=row.id or drop.chance<=0:continue
			var key:String=drop.source
			var text:String={"crate":"补给箱","kill":"入侵者","house":"城区建筑"}.get(key,"")
			if key.begins_with("house_"):
				var h:=int(key.trim_prefix("house_"))
				if h>=0 and h<preload("res://city/layout.gd").NAMES.size():text=preload("res://city/layout.gd").NAMES[h]
			if text!="" and text not in places:places.append(text)
		if index<4:places.append("野外补给")
		for plan in c.outputs:
			if c.outputs[plan].item==index:
				for site in c.builds:
					if site[0]==c.plans[plan][0] and site[1] not in places:places.push_front(site[1])
		if index in c.crate_pool and "补给箱" not in places:places.append("补给箱")
		if row.has("buy"):places.append("局外商店")
		c.origins[index]=places
	c.arm_inputs={}
	c.arm_uses={}
	for i in c.guns.size():
		var gun=c.guns[i]
		for raw in gun.get("ingredients",[]):
			var j:int=c.index.items[raw.get_slice("*",0)]
			var qty=int(raw.get_slice("*",1)) if raw.contains("*") else 1
			c.arm_inputs.get_or_add(i,{})[j]=qty
			c.arm_uses.get_or_add(j,[]).append(i)
		gun.item=c.index.items.get(gun.pool,-1)
		if gun.loot: c.loot.append(i)
	return c

static func sized(n:int,value=0)->Array:
	var a=[]
	a.resize(n)
	a.fill(value)
	return a

static func goods(c,values:Array=[])->Array:
	var out=sized(c.items.size())
	for i in mini(out.size(),values.size()): out[i]=values[i]
	return out

static func compatible(c,old:Dictionary)->bool:
	for section in LEGACY:
		for key in old.get(section,LEGACY[section]):
			if not c.index[section].has(key): return false
	return true

static func align_values(row:Array,old:Array,ids:Dictionary,empty=0)->Array:
	var out=sized(ids.size(),empty)
	for i in mini(old.size(),row.size()):
		var pos=ids.get(old[i],-1)
		if pos>=0: out[pos]=row[i]
	return out

static func profile(p,c)->bool:
	var old=p.get("catalog",LEGACY)
	if not compatible(c,old): return false
	for field in ["manual","active"]:
		if not compatible(c,p.get(field,{}).get("catalog",LEGACY)): return false
	p.stock=align_values(p.stock,old.items,c.index.items)
	if not p.pending.is_empty():
		for k in ["cargo","left"]: p.pending[k]=align_values(p.pending[k],old.items,c.index.items)
	p.catalog=c.ids.duplicate(true)
	return true

static func lookup(old:Array,ids:Dictionary,index:int)->int:
	if index<0 or index>=old.size(): return -1
	return ids.get(old[index],-1)

static func migrate(s,c,old:Dictionary):
	var ids=c.index
	for player in s.players.values(): player.bag=align_values(player.bag,old.items,ids.items)
	if not s.has("field"): return
	var d=s.field
	d.warehouse=align_values(d.warehouse,old.items,ids.items)
	for e in s.boxes+[s.pad]+d.members:
		if e.has("goods") and not e.goods.is_empty(): e.goods=align_values(e.goods,old.items,ids.items)
	for job in d.orders: job.id=lookup(old.get("recipes",LEGACY.recipes),ids.recipes,job.id)
	for e in s.drops+d.members+d.orders+d.get("rounds",[])+d.get("blasts",[]):
		for key in ["gun","handoff"]:
			if e.has(key): e[key]=lookup(old.weapons,ids.weapons,e[key])
		if e.has("drop"):
			for key in ["gun","handoff"]:
				if e.drop.has(key): e.drop[key]=lookup(old.weapons,ids.weapons,e.drop[key])
		if e.has("ammo") and e.has("elapsed"): e.ammo=lookup(old.ammo,ids.ammo,e.ammo)
		if e.has("type") and e.has("born"): e.type=lookup(old.ammo,ids.ammo,e.type)
	for key in ["weapon","fired_id"]:
		if d.has(key): d[key]=lookup(old.weapons,ids.weapons,d[key])
	if d.has("fire_type"): d.fire_type=lookup(old.ammo,ids.ammo,d.fire_type)
	for key in ["guns","slots"]:
		for i in d[key].size(): d[key][i]=lookup(old.weapons,ids.weapons,d[key][i])
	for key in ["clip","level","types","scopes","mods","reserve","times"]:
		if d.has(key): d[key]=align_values(d[key],old.weapons,ids.weapons,null)
	for i in c.guns.size():
		for key in ["clip","level"]:
			if d[key][i]==null: d[key][i]=0
		if d.has("times") and d.times[i]==null: d.times[i]={"buff":0.,"special":0.}
		d.types[i]=0 if d.types[i]==null else lookup(old.ammo,ids.ammo,d.types[i])
		if d.has("scopes"): d.scopes[i]=0 if d.scopes[i]==null else lookup(old.scopes,ids.scopes,d.scopes[i])
		d.mods[i]=align_values(d.mods[i] if d.mods[i]!=null else [],old.mods,ids.mods,false)
		d.reserve[i]=align_values(d.reserve[i] if d.reserve[i]!=null else [],old.ammo,ids.ammo)
	var previous=old.get("slots",LEGACY.slots)
	d.slots=align_values(d.slots,previous,ids.slots,-1)
	if d.has("active_slot"): d.active_slot=maxi(0,lookup(previous,ids.slots,d.active_slot))


