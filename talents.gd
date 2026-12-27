extends RefCounted
static func fresh(ids:Array,bag:Array,seed_num:int)->Dictionary:
	var base={"damage":0,"mag":0,"reload":0,"speed":0,"energy":0,"heal":0,"turret":0,"repair":0,"machine":0,"life":0,"ration":0,"quiet":0}
	for i in ids: base[["damage","speed","turret","life","heal","quiet","machine","mag"][i]]+=1
	return {"bag":bag,"skills":ids.duplicate(),"stats":base,"xp":0,"picks":{},"level":1,"credits":0,"options":[],"selected":-1,"seed":seed_num,"earned":{}}

static func grant(a:Dictionary,amount:int,key:String=""):
	if key!="":
		if a.earned.has(key): return
		a.earned[key]=true
	a.xp+=amount
	while a.xp>=25+5*a.level:
		a.xp-=25+5*a.level
		a.level+=1
		a.credits+=1

static func roll(a:Dictionary,id:int,cfg:Dictionary)->bool:
	if a.credits<1 or id not in a.skills or not a.options.is_empty(): return false
	var pool=cfg.skills[id][2].duplicate()
	var rng=RandomNumberGenerator.new()
	rng.seed=a.seed
	for i in 3: a.options.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	a.seed=rng.randi()
	a.selected=id
	return true

static func choose(a:Dictionary,i:int)->bool:
	if i<0 or i>=a.options.size() or a.credits<=0: return false
	a.stats[a.options[i]]+=1
	if not a.has("picks"): a.picks={}
	a.picks[a.selected]=a.picks.get(a.selected,0)+1
	a.options=[]
	a.selected=-1
	a.credits-=1
	return true
