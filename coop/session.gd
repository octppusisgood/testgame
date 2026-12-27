extends RefCounted
## Host-ordered input stream. ENet carries no node paths or executable RPCs.
## The host assigns each slot, validates user inputs and simulates every tick.
## Guests replay that ordering. Keyframes carry the world on join and recovery.
const Archive=preload("res://coop/archive.gd")
const Orders=preload("res://coop/orders.gd")
const Party=preload("res://coop/party.gd")
const Roster=preload("res://hero/roster.gd")
var preference:=Roster.chosen("sparrow",false)
const PORT:=28771
const LIMIT:=Party.MAX_PLAYERS
const IDLE:=[0,0,0,0,0,0,0,0]
const HEARTBEAT:=1300
enum {HELLO,ACCEPT,DECLINE,ROOM,READY,FIELD,INPUT,STEP,SYNC,BYE,PING,PONG,FINISH,LOBBY,SAY,MESSAGE,LOCKER,TAKE,OPERATIVE}
signal opened(w)
signal returned
signal changed
signal ended(reason:String)
signal outcome
var peer:ENetMultiplayerPeer
var party_id:=0
var server:=false
var local_only:=false
var phase:="offline"
var mode:=1
var room:Dictionary={}
var address:=""
var port:=PORT
var nickname:=""
var code:=""
var identity:=""
var rules:=""
var reason:=""
var world
var names:={}
var waiting:={}
var incoming:=[]
var departed:=[]
var declining:={}
var ids:={}
var tokens:={}
var commands:={}
var bodies:={}
var last_packet:={}
var activity:={}
var sent_input:=[]
var input_id:=0
var last_send:=-999
var next_orders:Array=[]
var steps:Array=[]
var last_step:=0
var awaiting:=false
var started_at:=0
var last_rx:=0
var last_beat:=0
var cooldown:={}
var rtt:=0
var recovered:=0
var bad_packets:=0
var tx:=0
var rx:=0
var tx_count:=0
var rx_count:=0
var end_sent:=false
var latest_digest:=0
var last_result:Dictionary={}
var serial_override:=0
var offline_frame:=0
var messages:Array=[]
var notices:Array=[]
var confirmed:=false
var office
var resuming:=false
var locker:=[]
var save_failed:=false
var last_attempt:=-3000
var host_stock:Dictionary={}
var host_traits:Dictionary={}
var start_callback:Callable
var data_callback:Callable
var end_callback:Callable

func _init():
	rules=Archive.fingerprint()
	identity=Crypto.new().generate_random_bytes(16).hex_encode()

static func label(text:String)->String:
	var name:=""
	for ch in text.strip_edges():
		var n:=ch.unicode_at(0)
		if n>32 and n!=127 and n!=8203 and n!=8232 and n!=8233 and (n<8234 or n>8238):
			name+=ch
		if name.length()>=10:break
	return name if not name.is_empty() else "行动员"

func player_name(id:int)->String:
	return names.get(id,"队员"+str(id))

func count()->int:
	var n:=0
	for entry in room.values():
		if entry.online:n+=1
	return n

func _member(id:int,name:String,loadout:Dictionary={}):
	names[id]=label(name)
	var choice:=preference if id==1 else loadout
	if not Roster.valid(choice):choice=Roster.chosen("sparrow",false)
	room[id]={"name":names[id],"online":true,"ready":id==1,"agent_id":Roster.tag(choice),"agent_suit":Roster.outfit(choice)}

func locked_seat(id:int)->bool:
	return phase=="room" and (id not in room or (id!=1 and room[id].ready) or (resuming and (id in office.locked if server and office else (locker.size()>4 and locker[4]))))

func change_agent(choice:Dictionary)->bool:
	if phase not in ["offline","room"] or not Roster.valid(choice) or locked_seat(party_id):return false
	preference=Roster.chosen(Roster.tag(choice),Roster.outfit(choice))
	if phase=="offline":return true
	if server:
		room[party_id].merge(preference,true)
		sync_room()
	else:_send(1,[OPERATIVE,preference.agent_id,preference.agent_suit])
	return true

func _new(hosting:bool,name:String,passcode:String,net_port:int):
	if peer:peer.close()
	peer=ENetMultiplayerPeer.new()
	# Never close a peer or send a new roster from inside ENet's poll().
	# There may be several disconnect signals in one poll cycle.
	incoming.clear()
	departed.clear()
	declining.clear()
	peer.peer_connected.connect(_connected)
	peer.peer_disconnected.connect(_disconnected)
	server=hosting
	nickname=label(name)
	code=passcode.strip_edges().left(16)
	port=net_port
	party_id=1 if hosting else 0
	room.clear()
	names.clear()
	ids.clear()
	tokens.clear()
	waiting.clear()
	cooldown.clear()
	_reset_stream()
	locker=[]
	resuming=false
	save_failed=false
	phase="offline"
	started_at=Time.get_ticks_msec()
	last_rx=started_at
	last_beat=0
	confirmed=false
	rtt=0
	world=null
	reason=""
	tx=0
	rx=0
	tx_count=0
	rx_count=0
	recovered=0
	bad_packets=0
	messages.clear()
	notices.clear()
	last_result={}

func _reset_stream():
	commands.clear()
	bodies.clear()
	next_orders.clear()
	steps.clear()
	activity.clear()
	last_packet.clear()
	input_id=0
	last_send=-999
	last_step=0
	sent_input=[]
	end_sent=false
	latest_digest=0
	awaiting=false

func host(name:String,net_port:=PORT,passcode:="",chapter:=1)->Error:
	if net_port<1024 or net_port>65534:return ERR_INVALID_PARAMETER
	_new(true,name,passcode,net_port)
	# Extra handshake capacity lets a full room explicitly reject a caller.
	# Admission below always reserves seat 1 for the host and caps seats at 5.
	if local_only:peer.set_bind_ip("127.0.0.1")
	var err:=peer.create_server(net_port,LIMIT+1)
	if err!=OK:
		stop("创建房间失败，请更换 UDP 端口")
		return err
	mode=clampi(chapter,0,2)
	phase="room"
	confirmed=true
	tokens[1]=identity
	_member(1,nickname)
	if office:
		office.prepare(self)
		update_locker(1)
	changed.emit()
	return OK

func join(ip:String,name:String,net_port:=PORT,passcode:="")->Error:
	address="127.0.0.1" if ip.strip_edges().to_lower()=="localhost" else ip.strip_edges()
	if net_port<1024 or net_port>65534 or not address.is_valid_ip_address():
		reason="请输入有效的 IP 地址和 1024 至 65534 之间的端口"
		return ERR_INVALID_PARAMETER
	_new(false,name,passcode,net_port)
	var err:=peer.create_client(address,net_port)
	if err!=OK:
		stop("无法连接，请检查房主地址与端口")
		return err
	phase="joining"
	changed.emit()
	return OK

func stop(why:="",tell:=false):
	if server and office:office.flush()
	var old=peer
	if old:
		if tell and old.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
			if server:send_all([BYE,why if why!="" else "房主关闭了房间"])
			elif confirmed:_send(1,[BYE])
			if old.host:old.host.flush()
		peer=null
		old.close()
	phase="offline"
	confirmed=false
	reason=why
	steps.clear()
	ended.emit(why)

func _send(dest:int,packet:Array):
	if not peer or peer.get_connection_status()!=MultiplayerPeer.CONNECTION_CONNECTED:return
	_send_raw(dest,var_to_bytes(packet))

func _send_raw(dest:int,data:PackedByteArray):
	if dest<1 or dest==peer.get_unique_id():return
	peer.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
	peer.set_target_peer(dest)
	var err:=peer.put_packet(data)
	if err==OK:
		tx+=data.size()
		tx_count+=1

func send_all(data:Array):
	if ids.is_empty():return
	var compressed:=var_to_bytes(data)
	for id:int in ids:_send_raw(id,compressed)

func _connected(id:int):
	incoming.append(id)

func _disconnected(id:int):
	departed.append(id)

func _peer_up(id:int):
	if not peer:return
	if server:
		waiting[id]=Time.get_ticks_msec()
	elif id==1 and phase=="joining":
		_send(1,[HELLO,rules,nickname,code,identity,preference.agent_id,preference.agent_suit])

func _peer_down(id:int,batch:=false):
	declining.erase(id)
	if not peer:return
	if not server:
		if id==1:stop("与房主的连接中断，房间仍在时可用原地址重连")
		return
	waiting.erase(id)
	if not ids.has(id):return
	var seat:int=ids[id]
	ids.erase(id)
	activity.erase(seat)
	bodies.erase(seat)
	last_packet.erase(seat)
	cooldown.erase(id)
	if phase=="room" and not (office and seat in office.locked):
		if office:office.carry.erase(seat)
		room.erase(seat)
		tokens.erase(seat)
		names.erase(seat)
	elif room.has(seat):
		room[seat].online=false
		room[seat].ready=false
		if phase=="run":next_orders.append([seat,"lost"])
	if not batch and phase!="offline":sync_room()

func _decline(id:int,text:String):
	_send(id,[DECLINE,text])
	if peer.host:peer.host.flush()
	# Give the guest a chance to receive the reason before closing ENet.
	declining[id]=Time.get_ticks_msec()+1200
	waiting.erase(id)

func _admit(id:int,p:Array):
	if not waiting.has(id) or p.size()<5:return
	for j in range(1,5):
		if not p[j] is String or p[j].length()>80:return
	if p[1]!=rules:_decline(id,"版本或物品配置不同，请使用同一份游戏包");return
	if p.size()!=7 or not p[5] in Roster.IDS or not p[6] is bool:_decline(id,"干员资料无效");return
	if p[3]!=code:_decline(id,"房间口令不匹配");return
	if not p[4].is_valid_hex_number() or p[4].length()!=32:_decline(id,"连接标识无效");return
	if p[4]==identity:_decline(id,"房主设备已在房间中，请使用另一名队员的设备");return
	if phase not in ["room","run"]:_decline(id,"本局正在结算，请稍后再加入");return
	var seat:=0
	for j in range(2,LIMIT+1):
		if tokens.get(j)==p[4] and room.has(j):
			if room[j].online:_decline(id,"这位玩家已在房间中");return
			seat=j
			break
	var returning:=seat>0
	if seat==0:
		for j in range(2,LIMIT+1):
			if not room.has(j):seat=j;break
	if seat<2 or count()>=LIMIT:
		_decline(id,"房间已满，最多 5 人（含房主）" if count()>=LIMIT else "本局尚有离线队员的保留席位")
		return
	waiting.erase(id)
	ids[id]=seat
	tokens[seat]=p[4]
	var choice:Dictionary=room[seat] if returning else Roster.chosen(p[5],p[6])
	_member(seat,p[2],choice)
	_send(id,[ACCEPT,seat])
	if phase=="run":
		room[seat].ready=true
		if returning:
			next_orders.append([seat,"back"])
		else:
			world.party.join(seat,[],[0,1,2],room[seat])
			if office:persist()
		# A new seat changes the simulation roster on every device.
		sync_room()
		if returning:_send_field(id)
		else:_send_field()
	else:
		sync_room()
		if office:update_locker(seat)

func _set_roster(data:Variant)->bool:
	if not data is Dictionary or data.size()>LIMIT or not data.has(1) or not data.has(party_id):return false
	for seat in data:
		if not seat is int or seat<1 or seat>LIMIT:return false
		var row=data[seat]
		if not Roster.valid(row) or not row.get("name") is String or not row.get("online") is bool or not row.get("ready") is bool:return false
	room=data
	names.clear()
	for seat in data:names[seat]=label(room[seat].name)
	return true

func sync_room():
	if not server:return
	send_all([ROOM,room,mode,resuming])
	changed.emit()

func set_mode(next:int):
	if not server or resuming or phase!="room" or next not in [0,1,2]:return
	mode=next
	for id in room:
		if id!=1:room[id].ready=false
	sync_room()

func ready(flag:bool):
	if not server and phase=="room":_send(1,[READY,flag])

func can_start()->bool:
	if not server or phase!="room" or count()<1:return false
	for row in room.values():
		if row.online and not row.ready:return false
	return true

func begin(serial:=0)->bool:
	if not can_start():return false
	_reset_stream()
	if start_callback.is_valid():start_callback.call()
	var slots:=room.keys()
	slots.sort()
	var seed_id:=serial if serial>0 else randi_range(10000,200000000)
	if office:
		world=office.deploy(self,seed_id)
		if not world:
			reason=office.error if office.error!="" else "无法准备联机物资和存档"
			changed.emit()
			return false
	else:world=Archive.start(seed_id,mode,slots,1,host_stock,host_traits,room)
	world.party.names=names
	phase="run"
	opened.emit(world)
	_send_field()
	changed.emit()
	return true

func _send_field(target:=0):
	if ids.is_empty() or not world:return
	var packet:=Archive.serialize(Archive.checkpoint(world))
	if packet.is_empty():return
	if target>0:_send(target,[FIELD,packet])
	else:send_all([FIELD,packet])

func _receive_field(raw:Variant):
	if not raw is PackedByteArray or not confirmed:return
	var data:=Archive.decode(raw)
	var w=Archive.restore(data,party_id)
	if not w:
		stop("未能载入房主的战场，请检查版本或重新加入")
		return
	if world and phase=="run":recovered+=1
	world=w
	world.party.names=names
	steps.clear()
	last_step=world.s.tick
	awaiting=false
	end_sent=false
	phase="run"
	opened.emit(world)
	changed.emit()

func back_to_room():
	if not server or phase!="result":return
	if office:
		if save_failed and not persist():return
		office.after_round(self)
	for id in room.keys():
		if not room[id].online:
			room.erase(id)
			tokens.erase(id)
			names.erase(id)
		else:room[id].ready=id==1
	_reset_stream()
	phase="room"
	world=null
	send_all([LOBBY])
	returned.emit()
	sync_room()
	if office:
		for n in room:update_locker(n)


func persist(periodic:=false)->bool:
	if not office or not server or not world:return false
	last_attempt=world.s.tick
	save_failed=not (office.periodic(self) if periodic else office.save(self))
	if save_failed:reason=office.error
	else:reason=""
	return not save_failed

func update_locker(seat:int):
	if not server or not office or not room.has(seat):return
	var row:Array=office.status(self,seat)
	if seat==1:
		locker=row
		changed.emit()
	else:
		var remote=ids.find_key(seat)
		if remote!=null:_send(remote,[LOCKER,row])

func take(index:int,amount:int):
	if phase!="room" or not confirmed:return
	if not server:_send(1,[TAKE,index,amount])
	elif office and office.pack(self,1,index,amount):update_locker(1)

func queue(raw:Array):
	if phase=="run" and commands.size()<16:commands[commands.size()]=raw

func _order_batch(seat:int,batch:Variant):
	if not batch is Array or batch.size()>16:return
	for raw in batch:
		if next_orders.size()>=96:break
		var order:=Orders.accept(seat,raw,world.cfg.items.size())
		if not order.is_empty():next_orders.append(order)
		else:bad_packets+=1

func _hear(id:int,p:Array):
	if not p[0] is int:return
	if p[0]==HELLO:_admit(id,p);return
	if not ids.has(id):return
	var seat:int=ids[id]
	match p[0]:
		OPERATIVE:
			if phase=="room" and p.size()==3 and p[1] in Roster.IDS and p[2] is bool and not locked_seat(seat):
				room[seat].merge(Roster.chosen(p[1],p[2]),true)
				sync_room()
		TAKE:
			if office and phase=="room" and p.size()==3 and Orders.integer(p[1],0,office.cfg.items.size()-1) and Orders.integer(p[2],-1000000,1000000):
				if office.pack(self,seat,int(p[1]),int(p[2])):update_locker(seat)
		READY:
			if phase=="room" and p.size()==2 and p[1] is bool and room[seat].ready!=p[1]:
				room[seat].ready=p[1]
				sync_room()
		INPUT:
			if phase!="run" or p.size()!=4:return
			if not Orders.integer(p[1],1,2147483647) or p[1]<=last_packet.get(seat,0):return
			var validated:=Orders.input(p[2])
			if validated.is_empty():bad_packets+=1;return
			var ctl:=Orders.encode(validated)
			# A tap which starts and ends between ticks must reach the simulation.
			if bodies.has(seat) and activity.get(seat,-1)==world.s.tick:
				ctl[0]|=int(bodies[seat][0])&3
			bodies[seat]=ctl
			activity[seat]=world.s.tick
			last_packet[seat]=p[1]
			_order_batch(seat,p[3])
		SYNC:
			if phase=="run" and Time.get_ticks_msec()>=cooldown.get(id,0):
				cooldown[id]=Time.get_ticks_msec()+1500
				_send_field(id)
		BYE:
			_peer_down(id)
			if peer:peer.disconnect_peer(id)
		PING:
			if p.size()==2 and p[1] is int:_send(id,[PONG,p[1]])
		SAY:
			if p.size()==2 and p[1] is String:_say(seat,p[1])

func _receive(packet:Array):
	match packet[0]:
		DECLINE:
			stop(packet[1].left(64) if packet.size()==2 and packet[1] is String else "房间没有接受连接")
		ACCEPT:
			if phase=="joining" and packet.size()==2 and packet[1] in [2,3,4,5]:
				party_id=packet[1]
				confirmed=true
		LOCKER:
			if phase=="room" and packet.size()==2 and packet[1] is Array and packet[1].size()==5:
				var row:Array=packet[1]
				if row[0] is Array and row[1] is Array and row[2] is int and row[3] is int and row[4] is bool and office and row[0].size()==office.cfg.items.size() and row[1].size()==row[0].size():
					for i in row[0].size():
						if not Orders.integer(row[0][i],0,2147483647) or not Orders.integer(row[1][i],0,row[0][i]):return
					locker=row
					changed.emit()
		ROOM:
			if confirmed and packet.size()==4 and packet[3] is bool and packet[2] in [0,1,2] and _set_roster(packet[1]):
				resuming=packet[3]
				mode=packet[2]
				if phase=="joining":phase="room"
				changed.emit()
		FIELD:
			if packet.size()==2 and phase in ["room","run"]:_receive_field(packet[1])
		STEP:
			if phase!="run" or awaiting or packet.size()!=5:return
			if not packet[1] is int or not packet[2] is PackedInt32Array or not packet[3] is Array or not packet[4] is int:return
			if packet[1]<=last_step:return
			if packet[1]!=last_step+1 or steps.size()>360:
				resync()
				return
			last_step=packet[1]
			steps.append(packet)
		FINISH:
			if phase!="run" or packet.size()!=5 or not packet[1] is Dictionary or packet[2] not in ["gate","survive","extract","dead","abandon"]:return
			if not packet[3] is int or not packet[4] is int or not world:return
			# A terminal receipt wins over a pending resync. Finish it here so
			# a lobby return in the same ENet poll cannot silently skip it.
			for id in world.party.seat_order:
				var row=packet[1].get(id)
				if not row is Dictionary or not row.get("cargo") is Array or row.cargo.size()!=world.cfg.items.size() or not row.get("outcome") is String:return
				for qty in row.cargo:
					if not Orders.integer(qty,0,2147483647):return
			if steps.size()<=7 and not awaiting:
				for item in steps:
					if not _accept_step(item):break
			steps.clear()
			awaiting=false
			world.party.ends=packet[1]
			world.s.outcome=packet[2]
			world.s.tick=packet[3]
			world.s.time=packet[3]/60.
			world.s.kills=packet[4]
			_finish()
		LOBBY:
			if phase not in ["result","run"]:return
			_reset_stream()
			world=null
			phase="room"
			returned.emit()
			changed.emit()
		BYE:
			stop(packet[1].left(64) if packet.size()==2 and packet[1] is String else "房主已结束房间")
		PONG:
			if packet.size()==2 and packet[1] is int:rtt=clampi(Time.get_ticks_msec()-packet[1],0,9999)
		MESSAGE:
			if packet.size()==3 and packet[1] in room and packet[2] is String:_message(packet[1],packet[2])

func _message(seat:int,body:String):
	messages.push_front([seat,body.left(64),Time.get_ticks_msec()])
	if messages.size()>16:messages.pop_back()
	changed.emit()

func _say(seat:int,line:String):
	var safe:=line.strip_edges().replace("\n"," ").replace("\r"," ").replace("\t"," ").left(54)
	if safe.is_empty():return
	var now:=Time.get_ticks_msec()
	if now<cooldown.get("chat"+str(seat),0):return
	cooldown["chat"+str(seat)]=now+450
	_message(seat,safe)
	send_all([MESSAGE,seat,safe])

func say(line:String):
	if not confirmed:return
	if server:_say(1,line)
	else:_send(1,[SAY,line.left(54)])

func resync():
	if server or phase!="run":return
	steps.clear()
	awaiting=true
	_send(1,[SYNC])
	last_beat=Time.get_ticks_msec()

func poll():
	if not peer:return
	if peer.get_connection_status()!=MultiplayerPeer.CONNECTION_DISCONNECTED:peer.poll()
	if not peer:return
	var clock:=Time.get_ticks_msec()
	if not departed.is_empty():
		var before:=ids.size()
		for other in departed:
			incoming.erase(other)
			_peer_down(other,true)
			if not peer:return
		departed.clear()
		if server and ids.size()!=before:sync_room()
	for other in incoming:_peer_up(other)
	incoming.clear()
	if not server and peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
		stop("连接未建立或已中断，请核对地址、房间和 UDP 端口")
		return
	if not server and phase=="joining" and clock-started_at>9500:
		stop("加入超时，请核对 IP、端口及网络是否可达")
		return
	if server:
		for key in declining.keys():
			if clock>=declining[key]:
				declining.erase(key)
				peer.disconnect_peer(key)
		for key in waiting.keys():
			if clock-waiting[key]>5700:
				waiting.erase(key)
				peer.disconnect_peer(key)
	var budget:=280
	while peer and peer.get_available_packet_count()>0 and budget>0:
		budget-=1
		var id:=peer.get_packet_peer()
		var raw:=peer.get_packet()
		if peer.get_packet_error()!=OK:continue
		if raw.size()<4 or raw.size()>(262144 if server else Archive.MAX_BYTES+128):bad_packets+=1;continue
		rx+=raw.size()
		rx_count+=1
		if not server and id!=1:continue
		var data=bytes_to_var(raw)
		if not data is Array or data.is_empty() or data.size()>8:bad_packets+=1;continue
		if server:_hear(id,data)
		else:
			last_rx=clock
			_receive(data)
	if not peer or not confirmed:return
	if not server:
		if clock-last_rx>12500:
			stop("房主长时间没有响应，可重新连接原房间")
			return
		if clock-last_beat>HEARTBEAT:
			last_beat=clock
			if awaiting:_send(1,[SYNC])
			_send(1,[PING,clock])

func _accept_step(data:Array)->bool:
	var ins:={}
	var v:PackedInt32Array=data[2]
	if v.size()%9!=0 or v.size()>LIMIT*9 or data[3].size()>96:return false
	for i in range(0,v.size(),9):
		var seat:=v[i]
		if not world.party.personal.has(seat):return false
		ins[seat]=Orders.input(Array(v.slice(i+1,i+9)))
	for order in data[3]:
		if not order is Array or order.size()<2 or not order[0] is int or not order[1] is String:return false
		if order[1] in ["lost","back"]:continue
		if order.size()!=6 or not order[4] is Vector2 or not order[5] is Array:return false
		if not order[2] is int or not order[3] is int:return false
		var safe:=Orders.accept(order[0],Orders.request(order[1],order[2],order[3],order[4],order[5]),world.cfg.items.size())
		if safe.is_empty():return false
	world.party.advance(ins,data[3])
	if data[4]>=0:
		latest_digest=world.party.imprint()
		if latest_digest!=data[4]:return false
	return true

func _guest(ctl:Array)->int:
	var tick:=Engine.get_physics_frames()
	if not commands.is_empty() or ctl!=sent_input or tick-last_send>=12:
		input_id+=1
		_send(1,[INPUT,input_id,ctl,commands.values()])
		commands.clear()
		sent_input=ctl
		last_send=tick
	var n:=0
	while not steps.is_empty() and n<7:
		var p:Array=steps.pop_front()
		if not _accept_step(p):
			resync()
			return n
		n+=1
	return n

func _finish():
	if end_sent:return
	end_sent=true
	last_result=world.party.ends.get(party_id,{}).duplicate(true)
	if server:
		if office:persist()
		send_all([FINISH,world.party.ends,world.s.outcome,world.s.tick,world.s.kills])
		if end_callback.is_valid():end_callback.call()
	phase="result"
	outcome.emit()
	changed.emit()

func step(cmd:Dictionary)->int:
	if phase!="run" or not world or not peer:return 0
	var ctl:=Orders.encode(cmd)
	if not server:return _guest(ctl)
	if office and office.writer and not office.writer.is_alive():
		save_failed=not office.flush()
		if save_failed:reason=office.error
	bodies[1]=ctl
	_order_batch(1,commands.values())
	commands.clear()
	var all:=PackedInt32Array()
	var ins:={}
	for index:int in world.party.seat_order:
		if world.party.ends.has(index):continue
		var raw:Array=bodies.get(index,IDLE)
		if index!=1 and world.s.tick-activity.get(index,-100)>34:raw=IDLE
		all.append(index)
		all.append_array(PackedInt32Array(raw))
		ins[index]=Orders.input(raw)
		if raw!=IDLE:raw[0]&=~2
	var events:=next_orders
	next_orders=[]
	world.party.advance(ins,events)
	var sig:=-1
	if world.s.tick%120==0:
		sig=world.party.imprint()
		latest_digest=sig
	send_all([STEP,world.s.tick,all,events,sig])
	if world.s.outcome!="":_finish()
	elif office and office.needs_save(world) and (not save_failed or world.s.tick-last_attempt>300):
		persist(not office.writer and world.party.ends.size()==office.paid.size())
	return 1

