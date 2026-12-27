extends RefCounted
## Persistent identifiers are shared with the network, portraits and mesh files.
const IDS=["sparrow","flare","rue","ratchet","polaris","echo"]
const HEIGHT=[1.,1.042,.991,.964,1.028,.896]
const SQUAD="基金会 · 对位面入侵作战小队"
const DEFAULT="sparrow"
const SOURCE="res://data/operatives.json"
const BADGES=["01","02","03","04","05","06"]
const PREFIX="fa_"
static var records:Dictionary={}

static func read(id:String)->Dictionary:
	if records.is_empty():
		for row in JSON.parse_string(FileAccess.get_file_as_string(SOURCE)):
			records[row.id]=row
	return records.get(id,records[DEFAULT])

static func tag(a:Dictionary)->String:return a.get("agent_id",DEFAULT)
static func outfit(a:Dictionary)->bool:return a.get("agent_suit",false)
static func call_name(a:Dictionary)->String:return read(tag(a)).call
static func banner(a:Dictionary)->String:return call_name(a)+(" · 制服" if outfit(a) else " · 原服")
static func accent(a:Dictionary)->Color:return Color(read(tag(a)).color)
static func chosen(id:String,suit:bool)->Dictionary:return {"agent_id":id if id in IDS else DEFAULT,"agent_suit":suit}
static func valid(a:Variant)->bool:
	return a is Dictionary and a.get("agent_id") in IDS and a.get("agent_suit") is bool
static func path(id:String,suit:bool)->String:return "res://hero/agents/"+id+("_ops" if suit else "")+".png"

# Append only to a resolved runtime table, after user-supplied items and
# weapons are validated. No studio patch can replace a squad assignment.
static func extend(c:Dictionary):
	for id in IDS:
		var row:=read(id)
		var is_tool:bool=row.weapon.get("kind")=="tool"
		# Tools have no ballistic template. Art 0 is a safe legacy pose slot
		# for 2D clothing. It does not give the implement pistol behaviour.
		var record:Dictionary={"art":0,"traits":[],"kick":0.,"range":0.,"noise":0.} if is_tool else c.guns[c.index.weapons[row.weapon.template]].duplicate(true)
		record.merge(row.weapon,true)
		record.key=PREFIX+id
		record.owner=id
		record.pool="" if is_tool else "ammo"
		record.item=-1 if is_tool else c.index.items.ammo
		record.loot=false
		record.cost=0
		record.tint=row.color
		record.attrs={"series":"foundation"}
		c.index.weapons[record.key]=c.guns.size()
		c.ids.weapons.append(record.key)
		c.guns.append(record)

static func assignment(c:Dictionary,id:String)->int:return c.index.weapons.get(PREFIX+id,-1)

static func issue(w,choice:Dictionary,equip:=true):
	var a:Dictionary=w.actor()
	var id:=tag(choice)
	var d:Dictionary=w.s.field
	var gun:=assignment(w.cfg,id)
	if not valid(choice) or gun<0:return
	a.agent_id=id
	a.agent_suit=outfit(choice)
	if not a.has("duty"):
		a.duty={"ready":0.0,"cast":-60.0,"stop":-60.0,"spot":Vector2.ZERO,"dir":Vector2.RIGHT,
			"pulse":0,"last":-60.0,"hits":0,"stock":2,"progress":0,"echo":[],"return_at":-60.0,"return_from":Vector2.ZERO}
	if gun not in d.guns:
		d.guns.push_front(gun)
		d.clip[gun]=w.field.mag_for(gun)
	if equip:
		# The assigned weapon replaces the issued SMG, not the sidearm.
		# Do not award its spare loaded magazine as farmable ammunition.
		d.guns.erase(1)
		d.clip[1]=0
		d.slots[0]=gun
		d.active_slot=0
		d.weapon=gun
		d.swap_at=-10.
		w.s.ammo=d.clip[gun]

# Only the all-weapons sandbox can borrow an operative's gear. Switch
# the matching rig and job there, keeping separate stocks and timers.
static func practice(w,owner:String):
	var a:Dictionary=w.actor()
	if w.party or not w.s.field.qa or a.get("agent_id","")==owner:return
	var saved:Dictionary=a.get_or_add("practice_operators",{})
	if a.has("duty"):saved[tag(a)]={"duty":a.duty,"instrument":a.get("instrument",{})}
	a.erase("duty")
	a.erase("instrument")
	if saved.has(owner):
		a.duty=saved[owner].duty
		a.instrument=saved[owner].instrument
		saved.erase(owner)
		# A ground strike cannot be banked while demonstrating another role.
		a.instrument.erase("pending")
	issue(w,chosen(owner,outfit(a)),false)

static func legacy(w):
	if not w.actor().has("duty"):
		issue(w,chosen(DEFAULT,false),false)

static func member(id:String)->String:
	return read(id).call+" · "+read(id).role

