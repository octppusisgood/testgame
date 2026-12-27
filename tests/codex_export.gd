extends SceneTree
## Plain data snapshot for the offline field guide. Uses the game catalog and map generator.
const World=preload("res://world.gd")
const Layout=preload("res://city/layout.gd")
const Road=preload("res://city/fleet.gd")
const Bio=preload("res://city/civilians.gd")
const Art=preload("res://armament.gd")
const Phase=preload("res://camp/imprint.gd")
const Structure=preload("res://camp/sizes.gd")
const Factory=preload("res://supply/production.gd")

func plain(raw:Variant):
	match typeof(raw):
		TYPE_VECTOR2,TYPE_VECTOR2I:return [raw.x,raw.y]
		TYPE_VECTOR3,TYPE_VECTOR3I:return [raw.x,raw.y,raw.z]
		TYPE_RECT2,TYPE_RECT2I:return [raw.position.x,raw.position.y,raw.size.x,raw.size.y]
		TYPE_COLOR:return "#"+raw.to_html(false)
		TYPE_ARRAY,TYPE_PACKED_VECTOR2_ARRAY,TYPE_PACKED_STRING_ARRAY:
			var result=[]
			for value in raw:result.append(plain(value))
			return result
		TYPE_DICTIONARY:
			var result={}
			for key in raw:
				if not raw[key] is Object:result[str(key)]=plain(raw[key])
			return result
		_:return raw

func select(row:Dictionary,names:String):
	var fields={}
	for k in names.split(" "):
		if row.has(k):fields[k]=row[k]
	return fields

func _initialize():
	var w=World.new()
	var c=w.cfg
	if not w.Catalog.valid or OS.get_cmdline_user_args().is_empty():quit(1);return
	var book:Dictionary=select(c,"builds cars guns mods scopes ammo traits goods stack sell plans outputs drops npcs origins ingredients arm_inputs arm_uses used_by ids skills shop tree body tiers effects slot_names day days extraction gate_hp revive")
	book.chapters=[]
	for k in 3:
		var game=World.new()
		game.configure(k==2,k==1)
		game.start(182,[0,1,2],[0,0,0,0])
		var s=game.s
		var chapter=select(game.cfg,"day days gate_hp revive gate")
		chapter.duration=game.max_time
		chapter.nests=s.nests
		chapter.boxes=s.boxes.map(func(r):return select(r,"p kind goods"))
		chapter.enemies=game.crowd.units.map(func(u):return select(u,"p hp species tier region source"))
		chapter.start=s.player
		chapter.stations=s.field.stations
		chapter.houses=s.field.houses.map(func(h):return select(h,"id title name p kind max citizens"))
		chapter.cars=s.field.cars.map(func(a):return select(a,"p model capacity fly armed fuel"))
		book.chapters.append(chapter)
	book.layout={"streets":[Layout.XS,Layout.YS],"town":Layout.TOWN,"limit":Layout.LIMIT,"bridges":Layout.BRIDGES,"river":[Layout.WEST,Layout.EAST],"mouth":Layout.MOUTH,"piers":Layout.PIERS,"parks":Layout.PARKS,"trails":Layout.TRAILS,"names":Layout.NAMES}
	book.season={"sites":w.Front.SITES,"plan":w.Front.PLAN,"phases":w.Front.PHASES,"beats":w.Radio.BEATS}
	book.citizens={"roles":Bio.ROLES,"names":Bio.NAMES,"points":Bio.ENCOUNTER,"jobs":w.field.JOBS}
	book.fleet=[]
	for i in Road.BODY.size():
		book.fleet.append({"length":Road.BODY[i],"width":Road.BEAM[i],"hp":Road.max_hp(i)})
	book.effects=Phase.EFFECT
	book.size=Structure.METRES
	book.unit=Structure.UNITS
	book.labels=preload("res://camp/upgrades.gd").STYLES
	book.matter={"unlock":Phase.UNLOCK,"cost":Phase.MATERIALS,"hp":Phase.HP_PER_LEVEL,"yield":Phase.YIELD,"limit":Phase.TRANSFER,"phase":Phase.Rules.rules,"names":Phase.Rules.LABEL}
	book.mounts={"short":Art.SHORT,"caliber":Art.CALIBER,"skills":Art.SKILL,"details":Art.EXPLAIN}
	book.tier_names=Factory.TIER
	book.arm_grade=[]
	book.recipe_grade=[]
	for i in c.guns.size():book.arm_grade.append(Factory.grade(c,c.arm_inputs.get(i,{})))
	for i in c.plans.size():book.recipe_grade.append(Factory.grade(c,c.ingredients.get(i,{})))
	book.stock=[]
	for i in c.items.size():book.stock.append(Factory.Stock.GROUPS[Factory.Stock.group(c.goods[i])])
	w.start(182,[0,1,2],[0,0,0,0])
	var r=w.rift
	book.armory={"names":r.TITLES,"tools":r.ITEMS,"sequence":r.ORDER,"seals":r.SEALS,"armor":r.ARMOR,"forms":r.SKINS}
	book.monsters=[]
	for i in r.book.size():
		r.spawn(w,w.s.player+Vector2(126.,0),i,false)
		var unit=w.crowd.units.back()
		var model=r.book[i].duplicate(true)
		model.merge(select(unit,"hp speed damage interval tier reach height radius"),true)
		if i>=6:
			unit.p=Vector2(-123,0)
			unit.echo=Vector2(174.,-90)
			if unit.tier>=6:unit.marks=[Vector2(-80,-167),Vector2(-300.,82),Vector2(30,185)]
			model.samples=[]
			for k in (3 if i==20 else 1):
				unit.skin=k
				unit.zones=[]
				r.cast(w,unit,Vector2(121.,0))
				model.samples.append(unit.zones.duplicate(true))
			model.wind=unit.wind
		book.monsters.append(model)
	var out=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if not out:quit(1);return
	out.store_string(JSON.stringify(plain(book),"",false,true))
	out.close()
	print("CODEX weapons=",book.guns.size()," monsters=",book.monsters.size()," buildings=",book.chapters[1].houses.size()," vehicles=",book.fleet.size())
	quit()

