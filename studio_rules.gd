extends RefCounted
const LocalArt=preload("res://local_art.gd")
const Hooks=preload("res://trait_hooks.gd")
const EVENTS=["shot","contact","hit","kill","reload","equip","hurt","skill"]
const CHECKS=["always","aim","still","moving","low_hp","low_ammo","first","last","elite","near","far","buff"]
const STATS=["damage","rate","range","velocity","spread","pierce","pellets","reload_speed"]
const NOW=["impact_damage","heal","armor","stamina","energy","cooldown","burn","slow"]
const PLAN_IDS=["armor","medkit","food","ammo","energy","serum"]
static var assets=JSON.parse_string(FileAccess.get_file_as_string("res://data/studio_assets.json"))
static func apply(c,pack)->bool:
	if not pack.get("tuning",{}) is Dictionary: return false
	for section in ["traits","npcs","drops","recipes"]:
		if not pack.get(section,[]) is Array: return false
		for entry in pack.get(section,[]):
			if not entry is Dictionary or not entry.has("id"): return false
	c.art_cache={}
	c.hooks=Hooks.handlers()
	c.traits={}
	c.has_contact=false
	c.triggers={}
	var scaled={}
	c.npcs=pack.get("npcs",[])
	c.drops=pack.get("drops",[])
	c.drop_sources={}
	c.enemies={}
	c.studio=pack.get("libraries",{})
	c.ids.recipes=PLAN_IDS.duplicate()
	c.outputs={}
	c.ingredients={}
	c.used_by={}
	for r in pack.get("traits",[]):
		if r.id in c.traits or r.get("trigger","") not in EVENTS or r.get("condition","always") not in CHECKS or r.get("also","always") not in CHECKS: return false
		if not r.has("effect") or (r.trigger=="contact")!=(r.effect=="impact_damage"): return false
		if r.trigger=="contact": c.has_contact=true
		if not r.get("attrs",{}) is Dictionary: return false
		for field in ["amount","threshold","threshold2","duration","interval","stacks","every","chance"]:
			if r.has(field) and (typeof(r[field]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(r[field])): return false
		if r.effect not in STATS and r.effect not in NOW and not c.hooks.has(r.effect): return false
		if r.get("every",1)<1 or r.get("stacks",1)<1: return false
		c.traits[r.id]=r
		c.triggers[r.trigger]=true
		var field=r.get("scale_field","")
		if field!="": scaled.get_or_add(field,[]).append(r.effect)
	var tuning=pack.get("tuning",{})
	for section in ["weapons","items","mods","scopes","ammo"]:
		var table={"weapons":c.guns,"items":c.goods,"mods":c.mods,"scopes":c.scopes,"ammo":c.ammo}[section]
		for row in tuning.get(section,[]):
			var i=c.ids[section].find(row.id)
			if i<0: return false
			var spec=table[i]
			for key in row:
				if key not in ["key","art","kind","item","id","template","melee","rocket","explosive","variant","sprite","trail_tint","art_layers","art_icon"]: spec[key]=row[key]
			if section=="items":
				c.items[i]=spec.name
				c.stack[i]=int(spec.get("stack",c.stack[i]))
				c.sell[i]=int(spec.get("sell",c.sell[i]))
				if i<4: c.shop[i]=[spec.name+" × "+str(c.stack[i]),spec.get("buy",c.shop[i][1])]
		for spec in table:
			# Reserved display data can only come from verified assets.
			for field in ["variant","sprite","art_layers","art_icon","trail_tint"]: spec.erase(field)
			if section=="weapons":
				var skin=spec.get("skin","")
				if skin!="":
					var art=assets.skins.get(skin,{})
					if art.is_empty() or c.ids.weapons[spec.art]!=art.template: return false
					spec.variant=int(art.index)
			else:
				var icon=spec.get("icon_key","")
				if icon!="":
					if not assets.icon_cells.has(icon): return false
					spec.sprite=int(assets.icon_cells[icon])
			if not LocalArt.apply(c.art_cache,spec,section=="weapons"): return false
			if not spec.get("traits",[]) is Array or not spec.get("attrs",{}) is Dictionary: return false
			for key in spec.get("traits",[]):
				if key not in c.traits: return false
	for ammo in c.ammo:
		if ammo.has("trail_color"):
			if not ammo.trail_color.begins_with("#") or ammo.trail_color.length()!=7 or not Color.html_is_valid(ammo.trail_color): return false
			ammo.trail_tint=Color.from_string(ammo.trail_color,Color.WHITE)
	for g in c.guns:
		if g.cooldown<=0 or g.cooldown_skill<=0 or g.get("mag",1)<1 or g.get("reload",1)<=0: return false
		for key in g.get("attrs",{}):
			if not scaled.has(key): continue
			var v=g.attrs[key]
			if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(v): return false
			for effect in scaled[key]:
				if effect in ["pierce","pellets","surplus"] and int(v)!=v: return false
				if effect!="impact_damage" and (effect in NOW or effect=="surplus") and v<0: return false
		if g.pool=="grenades" and g.kind!="grenade": return false
		if g.pool in c.ids.items and c.goods[c.ids.items.find(g.pool)].get("effect","")=="gear": return false
		if g.pool not in ["","grenades"] and not g.pool in c.ids.items: return false
	for r in tuning.get("buildings",[]):
		for b in c.builds:
			if b[0]==r.id:
				b[1]=r.name
				b[2]=int(r.cost)
				b[3]=int(r.hp)
	for r in tuning.get("cars",[]):
		for b in c.cars:
			if b[0]==r.id:
				b[1]=r.name
				b[2]=int(r.capacity)
	for r in tuning.get("skills",[]):
		if r.pool.size()<3: return false
		for key in r.pool:
			if key not in c.effects: return false
		c.skills[int(r.id)]=[r.name,r.description,r.pool]
	for r in tuning.get("enemies",[]): c.enemies[int(r.id)-1]=r
	for r in tuning.get("recipes",[]):
		var k=PLAN_IDS.find(r.id)
		if k<0: return false
		c.plans[k]=[r.station,r.name,r.seconds,int(r.cost)]
	for r in pack.get("recipes",[]):
		if r.id in c.ids.recipes or r.output not in c.ids.items or r.count<1 or r.seconds<=0: return false
		c.outputs[c.plans.size()]={"item":c.ids.items.find(r.output),"count":int(r.count)}
		c.ids.recipes.append(r.id)
		c.plans.append([r.station,r.name,r.seconds,int(r.cost)])
	for r in tuning.get("recipes",[])+pack.get("recipes",[]):
		var index=c.ids.recipes.find(r.id)
		for raw in r.get("ingredients",[]):
			var item=c.ids.items.find(raw.get_slice("*",0))
			if index<0 or item<0:return false
			var qty=int(raw.get_slice("*",1)) if raw.contains("*") else 1
			c.ingredients.get_or_add(index,{})[item]=qty
			c.used_by.get_or_add(item,[]).append(index)
	for r in c.drops:
		if r.item not in c.ids.items: return false
		c.drop_sources.get_or_add(r.source,[]).append(r)
	return true

static func allowed(f,i,r,ctx)->bool:
	if not test(f,i,ctx,r.get("condition","always"),r.get("threshold",.3)): return false
	return not r.has("also") or test(f,i,ctx,r.also,r.get("threshold2",.3))

static func test(f,i,ctx,condition,n)->bool:
	match condition:
		"always": return true
		"aim": return f.s.get("focus_aim",false)
		"still": return f.s.vel.length()<10.
		"moving": return f.s.vel.length()>=10.
		"low_hp": return f.s.hp<=f.w.life()*n
		"low_ammo": return f.loaded(i)<=f.mag_for(i)*n
		"first": return f.loaded(i)>=f.mag_for(i)
		"last": return f.loaded(i)==1
		"buff": return f.d.weapon==i and f.d.buff>0
		"elite": return ctx.get("target",{}).get("tier",0)>=2
		"near": return ctx.has("distance") and ctx.distance<=n
		"far": return ctx.has("distance") and ctx.distance>=n
	return false

static func event(f,i:int,trigger:String,ctx:Dictionary={}):
	if not f.cfg.triggers.has(trigger): return
	var gun=f.cfg.guns[i]
	var keys=gun.get("traits",[]).duplicate()
	var ammo=int(ctx.get("ammo",f.d.types[i]))
	ctx.ammo=ammo
	if f.is_firearm(i):
		keys.append_array(f.cfg.ammo[ammo].get("traits",[]))
		keys.append_array(f.cfg.scopes[f.d.scopes[i]].get("traits",[]))
		for j in f.installed(i): keys.append_array(f.cfg.mods[j].get("traits",[]))
	for gear in f.d.worn.values(): keys.append_array(f.cfg.goods[f.cfg.index.items[gear]].get("traits",[]))
	var history=f.d.get_or_add("trigger_state",{}).get_or_add(gun.key,{})
	var seen={}
	var now=f.s.time
	for key in keys:
		if seen.has(key): continue
		seen[key]=true
		var r=f.cfg.traits[key]
		if r.trigger!=trigger or not allowed(f,i,r,ctx): continue
		var state=history.get_or_add(key,{"expiry":-1.,"next":0.,"count":0,"stacks":0})
		if state.get("effect",r.effect)!=r.effect:
			state={"expiry":-1.,"next":0.,"count":0,"stacks":0}
			history[key]=state
		state.effect=r.effect
		if now<state.next: continue
		state.count+=1
		if state.count%int(r.get("every",1))!=0: continue
		if r.get("chance",1.)<1. and f.w.rng.randf()>=r.chance: continue
		state.next=now+r.get("interval",0.)
		state.stacks=mini(int(r.get("stacks",1)),1+(state.stacks if now<state.expiry else 0))
		state.expiry=now+r.get("duration",0.)
		var field=r.get("scale_field","")
		var amount=(gun.get("attrs",{}).get(field,r.amount) if field!="" else r.amount)*state.stacks
		if r.has("name") and f.d.weapon==i:
			f.d.proc_note=r.name+(" ×%d"%state.stacks if state.stacks>1 else "")
			f.d.proc_until=now+.9
		if r.effect in STATS:
			state.value=amount
			state.tick=f.s.tick
			continue
		match r.effect:
			"impact_damage": ctx.multiplier=ctx.get("multiplier",1.)+amount
			"heal":
				if f.s.hp>0: f.s.hp=minf(f.w.life(),f.s.hp+amount)
			"armor": f.d.armor=minf(100.,f.d.armor+amount)
			"energy": f.Stock.energy(f,amount)
			"stamina": f.s.stamina=minf(f.endurance(),f.s.stamina+amount)
			"cooldown":
				if f.d.weapon==i: f.d.special=maxf(0.,f.d.special-amount)
				f.d.times[i].special=maxf(0.,f.d.times[i].special-amount)
			"burn","slow":
				var target=ctx.get("target",{})
				if target.has("uid") and target.hp>0:
					if r.effect=="burn":
						target.burn=maxf(target.get("burn",0.),amount)
						if f.w.party:target.burn_owner=f.w.active_player
					else: target.slow=maxf(target.get("slow",0.),amount)
			_: f.cfg.hooks[r.effect].call(f,i,r,amount,ctx)

static func stat(f,i:int,key:String)->float:
	if f.cfg.traits.is_empty(): return 0.
	var history=f.d.get("trigger_state",{}).get(f.cfg.guns[i].key,{})
	var value=0.
	for id in history:
		var state=history[id]
		if not state.has("value") or state.get("effect",key)!=key or f.cfg.traits.get(id,{}).get("effect","")!=key: continue
		if f.s.time<state.expiry or state.tick==f.s.tick: value+=state.value
	return value

static func drops(w,source:String,p:Vector2,goods:Array=[],rng=null):
	if not w.cfg.drop_sources.has(source): return
	if rng==null: rng=w.rng
	var awarded={}
	for rule in w.cfg.drop_sources[source]:
		if rule.chance<=0. or (rule.chance<1. and rng.randf()>=rule.chance): continue
		var i=w.cfg.index.items[rule.item]
		var qty=rng.randi_range(int(rule.minimum),int(rule.maximum))
		if not goods.is_empty(): goods[i]+=qty
		else: awarded[i]=awarded.get(i,0)+qty
	if not awarded.is_empty(): w.cache_loot(p,awarded)

