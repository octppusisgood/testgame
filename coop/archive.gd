extends RefCounted
## The first frame and any recovery keyframe include the simulation and
## dependent indexes. Per-screen cameras, player credentials and save paths
## are never part of the network state.
const World=preload("res://world.gd")
const Party=preload("res://coop/party.gd")
const Motor=preload("res://city/motor_route.gd")
const MAX_BYTES:=32*1024*1024
const Roster=preload("res://hero/roster.gd")
const PROTOCOL:=9
const LEGACY_SEVEN:="6b51127db172"
const ROUTE_KEYS=["request","expected","expected_origin","target","half","solids","sectors","path","cursor","retry","yield_for","pending","parked","base","stride","width","prev","costs","closed","lanes_x","lanes_y","heap","options","best","best_gap","inspected","revision"]

static func fingerprint()->String:
	# Compare the actual resolved game rules, including sidecar overrides.
	# Launching with built-in tables must not join a room with other recipes.
	var tables:=HashingContext.new()
	tables.start(HashingContext.HASH_SHA256)
	tables.update(var_to_bytes(preload("res://catalog.gd").rules(false)))
	for path in ["res://data/invaders.json","res://data/void_weapons.json"]:
		tables.update(FileAccess.get_file_as_bytes(path))
	var base:=tables.finish().hex_encode().left(16)
	return ("%d/"%PROTOCOL)+base+"/"+FileAccess.get_sha256(Roster.SOURCE).left(12)+"/"+FileAccess.get_sha256("res://data/perception.json").left(12)

static func matches_save(old:String,now:String)->bool:
	if old==now:return true
	if not now.begins_with("9/"):return false
	var base:=now.get_slice("/",1)
	return not base.is_empty() and old in ["6/"+base,"7/"+base+"/"+LEGACY_SEVEN,"8/"+base+"/"+now.get_slice("/",2)]

static func start(serial:int,mode:int,people:Array,seat:int,goods:Dictionary={},skills:Dictionary={},loadouts:Dictionary={}):
	var w=World.new()
	w.configure(mode==2,mode==1)
	w.start(serial,skills.get(1,[0,1,2]),goods.get(1,[]))
	w.art_scale=w.City.FIGURE
	# Capture the neutral spawn template first. Joining players must never
	# inherit the host's signature or ammunition.
	Party.new().bind(w,seat)
	if Roster.valid(loadouts.get(1)):
		Roster.issue(w,loadouts[1])
		w.party.record()
	for n:int in people:
		if n!=1:w.party.join(n,goods.get(n,[]),skills.get(n,[0,1,2]),loadouts.get(n,{}))
	w.party.refresh()
	w.party.focus(seat)
	return w

static func checkpoint(w)->Dictionary:
	var team=w.party
	team.record()
	var people:={}
	for id in team.seat_order:
		var slot:Dictionary=team.personal[id].duplicate()
		for key in ["sensed","look","totals","equipped"]:slot.erase(key)
		people[id]=slot
	var energy:=pack_drops(w)
	var nav:={}
	if w.has_meta(&"_motor_routes"):
		var cache:Dictionary=w.get_meta(&"_motor_routes")
		for index in cache:
			if index<0 or index>=w.s.field.cars.size():continue
			var pilot=cache[index]
			var data:={}
			for key in ROUTE_KEYS:data[key]=pilot.get(key)
			nav[index]=data
	var state:Dictionary=w.s.duplicate()
	state.field=w.s.field.duplicate()
	for key in team.BODY:state.erase(key)
	for key in team.KIT:state.field.erase(key)
	return {"ver":PROTOCOL,"serial":team.party_seed,"mode":2 if w.long_run else 1 if w.front24 else 0,"state":state,"slots":people,"order":team.seat_order,
		"members":team.ends,"ticket":team.next_ticket,"ping":team.markers,"rng":w.rng.state,
		"crowd":w.crowd.units,"remainder":w.crowd._timer,"mob_id":w.crowd.serial,"shots":w.defense_shots,
		"ground":w.cover_version,"routes":w.civilians.paths.routes,"route_version":w.civilians.paths.revision,"motor":nav,"energy":energy}

static func pack_drops(w)->Array:
	w.energy.sync(w.s)
	var by_cell:={}
	for key in w.energy.cells:
		var values:=PackedInt32Array()
		for drop in w.energy.cells[key]:values.append(drop.slot)
		by_cell[key]=values
	var air:=PackedInt32Array()
	for drop in w.energy.flight:air.append(drop.slot)
	return [by_cell,air]

static func unpack_drops(w,data:Array):
	var e=w.energy
	e.reset()
	e.indexed=w.s.drops.size()
	for key in data[0]:
		var bucket:=[]
		for j in data[0][key]:bucket.append(w.s.drops[j])
		e.cells[key]=bucket
	for j in data[1]:e.flight.append(w.s.drops[j])

static func serialize(data:Dictionary)->PackedByteArray:
	return pack_bytes(var_to_bytes(data))

static func pack_bytes(buffer:PackedByteArray)->PackedByteArray:
	if buffer.is_empty() or buffer.size()>MAX_BYTES:return PackedByteArray()
	var result:=PackedByteArray()
	result.resize(4)
	result.encode_u32(0,buffer.size())
	result.append_array(buffer.compress(FileAccess.COMPRESSION_ZSTD))
	return result

static func decode(packet:PackedByteArray,from_legacy_disk:=false)->Dictionary:
	if packet.size()<7 or packet.size()>MAX_BYTES:return {}
	var count:=packet.decode_u32(0)
	if count<8 or count>MAX_BYTES:return {}
	var raw:=packet.slice(4).decompress(count,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=count:return {}
	var v=bytes_to_var(raw)
	if not v is Dictionary:return {}
	if from_legacy_disk and v.get("ver") in [7,8]:
		v.ver=PROTOCOL
		if not usable(v,1):return {}
		var cfg:=preload("res://catalog.gd").rules()
		for slot in v.slots.values():
			for key in ["clip","reserve","types","level","scopes","mods","times"]:
				if not slot.kit[key] is Array or slot.kit[key].size()!=cfg.guns.size():return {}
		v.migrated=true
	if from_legacy_disk and v.get("ver")==6:
		# Only a verified local save may pass through this migration.
		v.ver=PROTOCOL
		if not usable(v,1):return {}
		var cfg:=preload("res://catalog.gd").rules()
		for slot in v.slots.values():
			var kit=slot.kit
			for key in ["clip","reserve","types","level","scopes","mods","times"]:
				if not kit[key] is Array or kit[key].size()!=cfg.guns.size()-Roster.IDS.size():return {}
			for _key in Roster.IDS:
				for key in ["clip","types","level","scopes"]:kit[key].append(0)
				kit.reserve.append(World.Catalog.sized(cfg.ammo.size()))
				kit.mods.append(World.Catalog.sized(cfg.mods.size(),false))
				kit.times.append({"buff":0.,"special":0.})
		v.migrated=true
	return v if v.get("ver")==PROTOCOL else {}

static func usable(data:Dictionary,id:int)->bool:
	if data.get("ver")!=PROTOCOL:return false
	for key in ["state","slots","members","ping","routes","shots","motor"]:
		if not data.get(key) is Dictionary:return false
	for key in ["serial","mode","ticket","ground","route_version","mob_id","rng"]:
		if not data.get(key) is int:return false
	if data.mode not in [0,1,2] or not data.get("crowd") is Array or not data.get("order") is Array:return false
	if data.get("remainder")==null or not data.get("energy") is Array or data.energy.size()!=2:return false
	var s:Dictionary=data.state
	if not s.get("players") is Dictionary or not s.get("field") is Dictionary or not s.get("drops") is Array:return false
	if not data.slots.has(1) or not data.slots.has(id) or data.slots.size()>Party.MAX_PLAYERS:return false
	if data.order.size()!=data.slots.size() or data.order.size()!=s.players.size():return false
	for seat in data.order:
		if seat not in [1,2,3,4,5] or not data.slots.has(seat) or not s.players.has(seat):return false
		var slot=data.slots[seat]
		if not slot is Dictionary or not slot.get("body") is Dictionary or not slot.get("kit") is Dictionary:return false
		if not slot.body.has_all(Party.BODY) or not slot.kit.has_all(Party.KIT):return false
	return true

static func restore(data:Dictionary,id:int):
	if not usable(data,id):return null
	var w=start(data.serial,data.mode,[1],1)
	var team=w.party
	w.s=data.state
	team.local_id=id
	team.view_id=id
	team.seat_order=data.order
	team.personal=data.slots
	team.ends=data.members
	team.next_ticket=data.ticket
	team.markers=data.ping
	for slot in team.personal.values():
		slot.look=Vector2.ZERO
		slot.totals={}
		slot.equipped={}
		slot.sensed=[]
	team._restore(id)
	var state:Dictionary=w.s
	var f=w.field
	f.s=state
	f.d=state.field
	if data.get("migrated",false):
		for seat in team.seat_order:
			team.focus(seat)
			Roster.legacy(w)
			f.migrate_tools()
		team.focus(id)
		team.record()
	for house in f.d.houses:w.scenery[house.id].house=house
	w.loot_spots.clear()
	for box in state.boxes:
		if not box.used and box.get("enemy_loot",false):w.loot_spots[w.loot_cell(box.p)]=box
	f.refresh_terrain()
	w.cover_version=data.ground
	w.crowd.units=data.crowd
	w.crowd._timer=data.remainder
	w.crowd.serial=data.mob_id
	w.crowd.reindex_ids()
	w.senses.reset(w)
	w.rng.state=data.rng
	w.defense_shots=data.shots
	unpack_drops(w,data.energy)
	w.civilians.paths.revision=data.route_version
	w.civilians.paths.routes=data.routes
	for index in data.motor:
		var pilot=Motor.for_car(w,f.d.cars[index])
		for key in ROUTE_KEYS:pilot.set(key,data.motor[index][key])
	var before:float=f.d.power
	f.power_grid(0.)
	f.d.power=before
	team.refresh()
	team.focus(team.view_id)
	return w
