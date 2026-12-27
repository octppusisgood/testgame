extends RefCounted
## A co-op campaign is hosted, never mixed with either single player profile.
## Its debits, receipts and suspended world are one atomic record. A disconnected
## player can recover a seat by returning from the same installation.
const Archive=preload("res://coop/archive.gd")
const Catalog=preload("res://catalog.gd")
const Stock=preload("res://supply/resources.gd")
const BANK="user://coop/command.dat"
const INSTALL="user://coop/contact.cfg"
const CAP:=3
var file:=BANK
var contact:=ConfigFile.new()
var cfg:Dictionary
var current:=""
var selected:=""
var data:={"version":1,"vaults":{},"active":{}}
var options:=[]
var carry:={}
var locked:=[]
var paid:=[]
var error:=""
var readable:=true
var stamp:=-1
var write_time:=0
var starting:=false
var writer:Thread
var pending_tick:=-1
const WRITE_ERROR:="联机存档写入失败，请检查磁盘后重试"

func setup(link,config:Dictionary,root:="user://coop"):
	cfg=config
	var contact_file:=root.path_join("contact.cfg")
	file=root.path_join("command.dat")
	if DirAccess.make_dir_recursive_absolute(root)!=OK:
		readable=false
		error="无法打开联机存档目录"
		return
	contact.load(contact_file)
	var token:String=contact.get_value("pilot","key","")
	if token.length()!=32 or not token.is_valid_hex_number():
		token=link.identity
		contact.set_value("pilot","key",token)
		if contact.save(contact_file)!=OK:
			error="无法保存联机身份，请检查目录"
			readable=false
			return
	link.identity=token
	var exists:=false
	for path in [file,file+".tmp",file+".bak"]:
		if not FileAccess.file_exists(path):continue
		exists=true
		var db=read_record(path)
		if db.is_empty():continue
		data=db
		list_records(link)
		return
	if exists:
		readable=false
		error="未能读取联机存档，已保留原文件和备份"

static func read_record(path:String)->Dictionary:
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<48 or f.get_length()>268435456:return {}
	if f.get_32()!=0x4543484f:return {}
	var digest:=f.get_buffer(32)
	var raw:=f.get_buffer(f.get_length()-36)
	f.close()
	if digest!=hash_bytes(raw):return {}
	var db=bytes_to_var(raw)
	if not db is Dictionary or db.get("version")!=1 or not db.get("active") is Dictionary or not db.get("vaults") is Dictionary:return {}
	return db

static func hash_bytes(raw:PackedByteArray)->PackedByteArray:
	var context:=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(raw)
	return context.finish()

static func commit(path:String,next:Dictionary)->bool:
	var raw:=var_to_bytes(next)
	if raw.is_empty() or raw.size()+36>268435456:return false
	var tmp:=path+".tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if not f:return false
	f.store_32(0x4543484f)
	f.store_buffer(hash_bytes(raw))
	f.store_buffer(raw)
	f.flush()
	var ok:=f.get_error()==OK
	f.close()
	if not ok or read_record(tmp).is_empty():return false
	if FileAccess.file_exists(path):
		if read_record(path).is_empty():
			if DirAccess.rename_absolute(path,path+".invalid."+str(Time.get_ticks_usec()))!=OK:return false
		elif DirAccess.rename_absolute(path,path+".bak")!=OK:return false
	if DirAccess.rename_absolute(tmp,path)!=OK:return false
	return true

func write_record(next:Dictionary)->bool:
	flush()
	if not readable or not commit(file,next):return false
	return applied(next)

func applied(next:Dictionary)->bool:
	data=next
	error=""
	write_time=Time.get_ticks_msec()
	return true

# Hand the writer only detached dictionaries and an immutable byte snapshot.
# No live actors, links, files in use or UI callbacks cross the thread boundary.
static func write_periodic(path:String,next:Dictionary,key:String,raw:PackedByteArray)->Dictionary:
	var packet:=Archive.pack_bytes(raw)
	if packet.is_empty():return {}
	next.active[key].bytes=packet
	if not commit(path,next):return {}
	return next

func periodic(link)->bool:
	var w=link.world
	if not link.server or not w or not readable or current=="" or writer:return false
	# Financial transitions and end-of-game records must be synchronous.
	if w.s.outcome!="" or w.party.ends.size()!=paid.size():return save(link)
	var raw:=var_to_bytes(Archive.checkpoint(w))
	if raw.is_empty() or raw.size()>Archive.MAX_BYTES:
		error="战局太大，未能写入联机存档"
		return false
	var next:=data.duplicate(true)
	next.active[current]=description(link,w,paid.duplicate(),PackedByteArray())
	pending_tick=w.s.tick
	writer=Thread.new()
	if writer.start(write_periodic.bind(file,next,current,raw),Thread.PRIORITY_LOW)==OK:return true
	writer=null
	pending_tick=-1
	return save(link)

func flush()->bool:
	if not writer:return true
	var next=writer.wait_to_finish()
	writer=null
	var tick:=pending_tick
	pending_tick=-1
	if not next is Dictionary or next.is_empty():
		error=WRITE_ERROR
		return false
	stamp=tick
	return applied(next)

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE and writer:flush()

func remember(nick:String,ip:String,port:int):
	contact.set_value("pilot","name",nick)
	contact.set_value("lobby","ip",ip)
	contact.set_value("lobby","port",port)
	contact.save(file.get_base_dir().path_join("contact.cfg"))

func list_records(link):
	flush()
	options=[]
	for key in data.active:
		if Archive.matches_save(data.active[key].get("rules",""),link.rules) and data.active[key].get("seats",{}).get(1)==link.identity:options.append(key)
	options.sort_custom(func(a,b):return data.active[a].time>data.active[b].time)
	options.append("")
	selected=options[0]

func cycle(step:int):
	if not options.is_empty():selected=options[posmod(options.find(selected)+step,options.size())]

func prepare(link):
	carry={}
	locked=[]
	paid=[]
	current=""
	stamp=-1
	link.resuming=selected!="" and data.active.has(selected)
	if not link.resuming:return
	var row:Dictionary=data.active[selected]
	link.mode=row.mode
	locked=row.seats.keys()
	for id in locked:
		var choice:Dictionary=row.get("loadouts",{}).get(id,Archive.Roster.chosen("sparrow",false))
		if id==1:
			link.room[1].merge(choice,true)
			continue
		link.tokens[id]=row.seats[id]
		link.names[id]=row.names[id]
		link.room[id]={"name":row.names[id],"online":false,"ready":false}
		link.room[id].merge(choice,true)
	paid=row.paid.duplicate()

func status(link,id:int)->Array:
	var stock:=Catalog.goods(cfg)
	var record:Dictionary=data.vaults.get(link.tokens[id],{})
	var bin:Dictionary=record.get("stock",{})
	for i in stock.size():stock[i]=bin.get(cfg.goods[i].id,0)
	if not carry.has(id):carry[id]=Catalog.goods(cfg)
	return [stock,carry[id].duplicate(),record.get("awards",0),record.get("seals",0),id in locked]

func slots(goods:Array)->int:
	var n:=0
	for i in goods.size():n+=ceili(float(goods[i])/float(cfg.stack[i]))
	return n

func pack(link,id:int,index:int,amount:int)->bool:
	if link.phase!="room" or id in locked or not link.tokens.has(id) or index<0 or index>=cfg.items.size():return false
	if id!=1 and link.room[id].ready:return false
	var row:=status(link,id)
	var bag:Array=row[1]
	var before:int=bag[index]
	if amount>0:
		var limit:int=ceili(float(bag[index])/cfg.stack[index])+CAP-slots(bag)
		bag[index]=mini(mini(row[0][index],bag[index]+amount),limit*int(cfg.stack[index]))
	else:bag[index]=maxi(0,bag[index]+amount)
	if bag[index]==before or slots(bag)>CAP:return false
	carry[id]=bag
	return true

func deploy(link,serial:int):
	if not readable:return null
	var seats:Array=link.room.keys()
	seats.sort()
	var next:=data.duplicate(true)
	var w
	if link.resuming:
		var saved:Dictionary=data.active[selected]
		if not Archive.matches_save(saved.rules,link.rules):return null
		w=Archive.restore(Archive.decode(saved.bytes,saved.rules!=link.rules),1)
		if not w:
			error="无法恢复上次战局，原存档已保留"
			return null
		current=selected
		for id in seats:
			if not w.party.personal.has(id):w.party.join(id,carry.get(id,[]),[0,1,2],link.room[id])
			if link.room[id].online:w.party.reconnect_slot(id)
			elif w.party.personal[id].offline_since<0:w.party.disconnect_slot(id)
	else:
		current=Crypto.new().generate_random_bytes(12).hex_encode()
		w=Archive.start(serial,link.mode,seats,1,carry,{},link.room)
	for id in seats:
		if id in locked:continue
		var row:=status(link,id)
		if slots(row[1])>CAP:return null
		var account:Dictionary=next.vaults.get(link.tokens[id],{"stock":{},"awards":0,"seals":0})
		for i in cfg.items.size():
			var qty:int=row[1][i]
			if qty<0 or qty>row[0][i]:return null
			if qty>0:account.stock[cfg.goods[i].id]=row[0][i]-qty
		next.vaults[link.tokens[id]]=account
	if not save_war(link,w,next):return null
	return w

func save(link)->bool:
	if not link.server or not link.world or current=="":return false
	flush()
	return save_war(link,link.world,data.duplicate(true))

func description(link,w,settled:Array,packet:PackedByteArray)->Dictionary:
	var loadouts:={}
	for id in w.s.players:
		var actor:Dictionary=w.s.players[id]
		loadouts[id]=Archive.Roster.chosen(Archive.Roster.tag(actor),Archive.Roster.outfit(actor))
	return {"loadouts":loadouts,"seats":link.tokens.duplicate(),"names":link.names.duplicate(),"rules":link.rules,"mode":link.mode,"time":Time.get_unix_time_from_system(),"tick":w.s.tick,"bytes":packet,"paid":settled}

func save_war(link,w,next:Dictionary)->bool:
	var settled:=paid.duplicate()
	for id in w.party.ends:
		if id in settled:continue
		var receipt:Dictionary=w.party.ends[id]
		var key:String=link.tokens[id]
		var account:Dictionary=next.vaults.get(key,{"stock":{},"awards":0,"seals":0})
		if receipt.outcome in ["gate","survive"]:account.awards+=1
		if receipt.outcome=="gate":account.seals+=1
		if receipt.outcome in ["gate","survive","extract"]:
			if receipt.cargo.size()!=cfg.items.size():return false
			for i in cfg.items.size():
				var qty=receipt.cargo[i]
				if not Stock.valid_count(qty):return false
				if qty<=0:continue
				var item:String=cfg.goods[i].id
				account.stock[item]=account.stock.get(item,0)+qty
		next.vaults[key]=account
		settled.append(id)
	if w.s.outcome!="":next.active.erase(current)
	else:
		var packed:=Archive.serialize(Archive.checkpoint(w))
		if packed.is_empty():error="战局太大，未能写入联机存档";return false
		next.active[current]=description(link,w,settled,packed)
	if not write_record(next):
		error=WRITE_ERROR
		return false
	stamp=w.s.tick
	paid=settled
	return true

func after_round(link):
	locked=[]
	carry={}
	paid=[]
	link.resuming=false
	list_records(link)
	current=""
	selected=""
	stamp=-1

func needs_save(w)->bool:
	return (not writer and w.s.tick-stamp>=1800) or w.party.ends.size()!=paid.size()
