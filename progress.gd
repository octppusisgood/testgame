extends RefCounted
## One local save service per mode. Use one writer on the main thread.
## Snapshots accept value types (including Vector2), not scene nodes or objects.

const Catalog=preload("res://catalog.gd")
const Stock=preload("res://supply/resources.gd")
var catalog:Dictionary=Catalog.rules()
const _FORMAT := 1
const _MAGIC := 0x45434831
var _mode := ""
var _folder := ""


## Select normal or hardcore. Invalid modes and inaccessible roots disable writes.
func setup(mode: String, root: String = "user://profiles") -> void:
	_mode = ""
	_folder = ""
	if mode not in ["normal", "hardcore"] or root.is_empty():
		return
	var folder := ProjectSettings.globalize_path(root.path_join(mode))
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return
	_mode = mode
	_folder = folder


var data:Dictionary
func open(mode:String,root:String="user://profiles")->bool:
	if not Catalog.valid: return false
	setup(mode,root)
	if _folder.is_empty(): return false
	var path:=_folder.path_join("campaign.dat")
	data=_restore(path)
	if data.is_empty():
		if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"): return false
		data={"stock":Catalog.goods(catalog),"points":0,"awards":0,"unlocked":[0,1,2,3],"paid":{},"active":{},"manual":{},"pending":{},"serial":0}
	for pair in [["body",[0,0,0,0,0,0,0]],["mastery",0],["dna",[]],["gate_marks",0],["blueprints",[]]]:
		if not data.has(pair[0]): data[pair[0]]=pair[1]
	if Catalog.profile(data,catalog): return true
	_folder=""
	return false

func trade(cmd:String,i:int,cfg:Dictionary)->bool:
	if not data.active.is_empty() or not data.pending.is_empty(): return false
	var p=data.duplicate(true)
	var price=0
	match cmd:
		"buy":
			if i<0 or i>=cfg.shop.size():return false
			price=cfg.shop[i][1]
			if i<Catalog.LEGACY.items.size():
				price=int(cfg.goods[i].get("buy",price))
				p.stock[i]+=int(cfg.stack[i])
			elif i in [4,5]:
				if i+2 in p.unlocked: return false
				p.unlocked.append(i+2)
			else:
				if i in p.blueprints: return false
				p.blueprints.append(i)
		"buy_item":
			if i<0 or i>=cfg.goods.size() or not cfg.goods[i].has("buy"): return false
			price=int(cfg.goods[i].buy)
			p.stock[i]+=int(cfg.stack[i])
		"sell":
			if i<0 or i>=cfg.items.size(): return false
			var n=mini(p.stock[i],cfg.stack[i])
			if n<1: return false
			p.stock[i]-=n
			price=-cfg.sell[i]*n
		"body":
			if i<0 or i>=p.body.size() or p.body[i]>=100: return false
			price=12+p.body[i]*5
			p.body[i]+=1
		"tree":
			if p.mastery>=10: return false
			price=cfg.tree[p.mastery].cost
			p.mastery+=1
		"hire":
			if i<0 or i>=p.dna.size() or p.get("hire",-1)>=0: return false
			p.hire=i
			price=40
		_: return false
	if price>p.points: return false
	p.points-=int(price)
	return commit(p)

func commit(next:Dictionary)->bool:
	if _folder.is_empty(): return false
	var path:=_folder.path_join("campaign.dat")
	if not next.has("catalog"):
		next.catalog=catalog.ids.duplicate(true)
		next.stock=Catalog.goods(catalog,next.stock)
	if not _write(path,next): return false
	data=next
	if DirAccess.copy_absolute(path,path+".bak")!=OK: push_warning("未能同步备用档")
	return true

func start(world,loadout:Array,cargo:Array,choice:Dictionary={})->bool:
	if not data.active.is_empty() or not data.pending.is_empty(): return false
	if loadout.is_empty() or loadout.size()>3 or cargo.size()>catalog.items.size() or cargo.size()<Catalog.LEGACY.items.size(): return false
	for count in cargo:
		if not Stock.valid_count(count):return false
	if world.slots(cargo)>3:return false
	var next=data.duplicate(true)
	cargo=Catalog.goods(catalog,cargo)
	for i in cargo.size():
		if cargo[i]<0 or cargo[i]>next.stock[i]: return false
		next.stock[i]-=cargo[i]
	for i in loadout:
		if i not in next.unlocked or loadout.count(i)>1: return false
	next.serial+=1
	world.start(next.serial,loadout,cargo)
	world.s.field.perks=next.body.duplicate()
	world.s.field.mastery=next.mastery
	world.s.hp=world.life()
	if not choice.is_empty():Catalog.Roster.issue(world,choice)
	if 6 in next.blueprints:
		world.s.field.mods[1][2]=true
		world.field.invalidate_mods(1)
	if 7 in next.blueprints: world.s.field.parts+=12
	if next.get("hire",-1)>=0:
		world.field.recruit(world.s.player+Vector2(50,0))
		world.s.field.members.back().name=next.dna[next.hire]
		next.hire=-1
	next.manual={}
	next.active=world.snapshot()
	return commit(next)

func save(world,manual:=false)->bool:
	if world.s.id!=data.serial or data.active.is_empty() or not data.pending.is_empty(): return false
	if manual and _mode!="normal": return false
	var next=data.duplicate(true)
	next.active=world.snapshot()
	if manual: next.manual=next.active.duplicate(true)
	if world.s.rescued>0 and 4 not in next.unlocked: next.unlocked.append(4)
	return commit(next)

func restore_manual()->bool:
	if _mode!="normal" or data.manual.is_empty() or not data.pending.is_empty(): return false
	var next=data.duplicate(true)
	next.active=next.manual.duplicate(true)
	return commit(next)

func seal(world)->bool:
	var s=world.s
	if data.active.is_empty() or not data.pending.is_empty() or s.id!=data.serial or s.outcome=="": return false
	var next=data.duplicate(true)
	# A gate or survival win grants its own reward. Only finished transfers carry goods.
	var transferred:bool=not s.pad.is_empty() and (s.outcome=="extract" or (s.outcome in ["gate","survive"] and s.pad.left<=0 and s.pad.reason==""))
	var cargo=s.pad.goods.duplicate() if transferred else Catalog.goods(catalog)
	if cargo.size()!=catalog.items.size():return false
	for count in cargo:
		if not Stock.valid_count(count):return false
	next.pending={"outcome":s.outcome,"cargo":cargo,"id":s.id,"kills":s.kills,"time":s.time,"left":world.actor().bag.duplicate()}
	if world.front24: next.pending.epilogue=world.Radio.ending(s)
	next.active={}
	if s.outcome not in ["dead","abandon"]:
		for m in s.field.members:
			if m.hp>0 and m.name not in next.dna: next.dna.append(m.name)
	if s.rescued>0 and 4 not in next.unlocked: next.unlocked.append(4)
	if s.outcome=="extract" and 5 not in next.unlocked: next.unlocked.append(5)
	if _mode=="hardcore" or s.outcome!="dead": next.manual={}
	return commit(next)

func settle(sell:Array,prices:Array)->bool:
	if data.pending.is_empty() or sell.size()!=catalog.items.size() or prices.size()!=sell.size(): return false
	var next=data.duplicate(true)
	var r=next.pending
	if not next.paid.has(r.id):
		for i in sell.size():
			if not Stock.valid_count(sell[i]) or not Stock.valid_count(r.cargo[i]) or sell[i]>r.cargo[i] or prices[i]!=catalog.sell[i]: return false
			next.points+=sell[i]*prices[i]
			next.stock[i]+=r.cargo[i]-sell[i]
		if r.outcome in ["gate","survive"]: next.awards+=1
		if r.outcome=="gate": next.gate_marks+=1
		if r.outcome!="dead" or next.manual.is_empty(): next.paid[r.id]=r.outcome
	next.pending={}
	return commit(next)

func _restore(path: String) -> Dictionary:
	for suffix in ["", ".tmp", ".bak"]:
		var payload := _read(path + suffix)
		if not payload.is_empty():
			return payload
	return {}


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 16 or f.get_32() != _MAGIC:
		return {}
	# Check the length written by store_var before decoding a possibly partial save.
	var length := f.get_32()
	if length != f.get_length() - 12:
		return {}
	f.seek_end(-4)
	if f.get_32() != _MAGIC:
		return {}
	f.seek(4)
	var record = f.get_var(false)
	if not record is Dictionary or record.get("format") != _FORMAT or record.get("mode") != _mode:
		return {}
	if record.get("payload") is Dictionary:
		return record.payload
	return {}


func _write(path: String, payload: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_32(_MAGIC)
	file.store_var({"format": _FORMAT, "mode": _mode, "payload": payload}, false)
	file.store_32(_MAGIC)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or _read(tmp).is_empty():
		return false
	if FileAccess.file_exists(path):
		if not _read(path).is_empty():
			if FileAccess.file_exists(bak) and DirAccess.remove_absolute(bak) != OK:
				return false
			if DirAccess.rename_absolute(path, bak) != OK:
				return false
		elif DirAccess.remove_absolute(path) != OK:
			return false
	return DirAccess.rename_absolute(tmp, path) == OK
