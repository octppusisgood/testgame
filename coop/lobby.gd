extends RefCounted
## A full lobby before deployment and a small squad drawer in combat.
const Channel=preload("res://coop/session.gd")
const Party=preload("res://coop/party.gd")
const BASE=Color("081823f4")
const CARD=Color("102534f7")
const TILE=Color("193544")
const RULE=Color("345362")
const PALE=Color("f1f6f2")
const MUTED=Color("a1bac5")
const MINT=Color("6be8d5")
const GOLD=Color("ffce59")
const RED=Color("ff907b")
const CHAPTERS=["旧城生存","三夜封锁","长途远征"]
const LENGTHS=["24 分钟","24 分钟","4 小时"]
const MODES=[1,0,2]
const BANNER=preload("res://sprites/cover.png")
var owner:WeakRef
var a:
	get:return owner.get_ref()
var net
var nick:LineEdit
var ip:LineEdit
var code:LineEdit
var port:LineEdit
var speech:LineEdit
var join_mode:=false
var chat:=false
var panel:=false
var confirming:=false
var warehouse:=false
var offset:=0
var chapter:=1
var warning:=""
var notice:=""
var notice_until:=0
var addresses:=[]
var nic:=0
var saved_ping:=-1
var touch:=Rect2()
var speech_page:=""
var last_form:=""

func field(hint:String,length:int,secret:=false)->LineEdit:
	var box:=LineEdit.new()
	box.placeholder_text=hint
	box.max_length=length
	box.secret=secret
	box.add_theme_font_override("font",a.font)
	box.add_theme_font_size_override("font_size",17)
	box.add_theme_color_override("font_color",PALE)
	box.add_theme_color_override("font_placeholder_color",Color("7892a4"))
	box.add_theme_color_override("caret_color",GOLD)
	box.add_theme_color_override("selection_color",Color("245b6c"))
	for key in ["normal","focus","read_only"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("0b1b27")
		style.set_corner_radius_all(3)
		style.set_border_width_all(1)
		style.border_color=MINT if key=="focus" else RULE
		style.content_margin_left=13.
		style.content_margin_right=9.
		box.add_theme_stylebox_override(key,style)
	box.z_index=9
	a.add_child(box)
	box.hide()
	return box

func attach(parent,session):
	owner=weakref(parent)
	net=session
	nick=field("行动代号",10)
	port=field("28771",5)
	ip=field("例如 192.168.1.23 或 IP:端口",64)
	code=field("选填，最多 16 位",16,true)
	speech=field("输入队伍消息，按回车发送",54)
	var cfg:ConfigFile=net.office.contact
	nick.text=cfg.get_value("pilot","name","行动员"+str(randi_range(10,99)))
	ip.text=cfg.get_value("lobby","ip","")
	port.text=str(cfg.get_value("lobby","port",Channel.PORT))
	for edit in [nick,port,ip,code]:
		edit.text_submitted.connect(submit)
	speech.text_submitted.connect(submit_message)
	for val in IP.get_local_addresses():
		if ":" in val or val.begins_with("127.") or val.begins_with("169.254.") or not val.is_valid_ip_address():continue
		if val.begins_with("192.168."):addresses.push_front(val)
		else:addresses.append(val)
	if addresses.is_empty():addresses.append("127.0.0.1")
	change_form()

func submit(_text:String):
	if a.page=="radio" and net.phase=="offline":connect_room()

func submit_message(line:String):
	if net.phase in ["run","room","result"]:net.say(line)
	speech.text=""
	if net.phase=="run":type_chat(false)
	else:speech.release_focus()
	a.get_viewport().set_input_as_handled()

func place(edit:LineEdit,x:int,y:int,width:int,height:=43):
	edit.position=Vector2(x,y)
	edit.size=Vector2(width,height)
	edit.show()

func change_form():
	if not speech:return
	for edit in [nick,ip,port,code,speech]:edit.hide()
	if a.page=="radio" and net.phase=="offline":
		place(nick,88,244,313)
		place(port,422,244,182)
		place(code,88,334,516)
		if join_mode:place(ip,88,425,516)
	elif a.page=="radio" and net.phase=="room" and not warehouse:
		place(speech,692,544,409)
	elif net.phase=="run" and chat:place(speech,337,566,608)
	a.buttons.clear()
	a.queue_redraw()

func type_chat(active:bool):
	chat=active
	a.hold_fire=true
	a.jump=false
	if chat:
		panel=false
		confirming=false
	change_form()
	if chat:speech.grab_focus()
	else:speech.text="";speech.release_focus()

func reset():
	panel=false
	chat=false
	confirming=false
	warehouse=false
	offset=0
	speech.text=""
	warning=""
	saved_ping=-1
	change_form()

func endpoint()->String:
	return str(addresses[nic] if net.server else net.address)+":"+str(net.port)
func tip(s:String):
	notice=s
	notice_until=Time.get_ticks_msec()+2700
	a.queue_redraw()

func connect_room():
	warning=""
	if not net.office.readable:warning=net.office.error;return
	var address:=ip.text.strip_edges()
	if join_mode:
		if address.begins_with("[") and "]:" in address:
			port.text=address.get_slice("]:",1)
			address=address.get_slice("]:",0).trim_prefix("[")
		elif address.count(":")==1:
			port.text=address.get_slice(":",1)
			address=address.get_slice(":",0)
		ip.text=address
	if not port.text.is_valid_int() or int(port.text)<1024 or int(port.text)>65534:
		warning="端口需要在 1024 至 65534 之间"
		return
	if nick.text.strip_edges().is_empty():warning="请填写行动代号";return
	nick.text=Channel.label(nick.text)
	net.office.remember(nick.text,address,int(port.text))
	var result:int=net.join(address,nick.text,int(port.text),code.text) if join_mode else net.host(nick.text,int(port.text),code.text,chapter)
	if result!=OK:warning=net.reason
	change_form()

func command(key:String,n:int):
	match key:
		"back":a.back_to_home()
		"tab":join_mode=n==1;warning="";change_form()
		"show":code.secret=not code.secret
		"copy":DisplayServer.clipboard_set(endpoint());tip("已复制房间地址")
		"local":nic=posmod(nic+1,addresses.size())
		"go":connect_room()
		"leave":a.close_party()
		"load":net.office.cycle(n)
		"mode":net.set_mode(n)
		"hold":net.ready(not net.room[net.party_id].ready)
		"begin":
			if not net.begin():warning=net.reason if net.reason!="" else "请等队员准备完毕"
		"stock":warehouse=not warehouse;offset=0;change_form()
		"more":offset=maxi(0,offset+n)
		"take","put":
			var amount:=int(a.sim.cfg.stack[n]) if Input.is_key_pressed(KEY_SHIFT) else 1
			net.take(n,amount if key=="take" else -amount)
		"send":submit_message(speech.text)
		"next":net.back_to_room()
		"panel":a.team_panel(not panel)
		"confirm":confirming=not confirming
		"watch":a.sim.party.spectate();a.team_panel(false)
		"chat":type_chat(true)
		"save":a.online_save()
		"refresh":net.resync();a.team_panel(false)
		"retry":a.online_save()
	a.buttons.clear()
	a.queue_redraw()

func input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			if speech.has_focus():speech.release_focus()
			elif warehouse:command("stock",0)
			elif net.phase=="offline":a.back_to_home()
			else:a.close_party()
			a.get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not a.get_viewport().gui_get_focus_owner():
			if net.phase=="offline":connect_room()
			elif net.phase=="room" and not warehouse:
				speech.grab_focus()
				a.get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		click(a.make_input_local(event).position)

func click(pos:Vector2)->bool:
	for button in a.buttons:
		if button[0].has_point(pos) and button[1].begins_with("net_"):
			a.action(button[1],button[2])
			a.get_viewport().set_input_as_handled()
			return true
	return false

func text(x:float,y:float,word,px:=16,col:=PALE,heavy:=false,width:=-1.,align:=HORIZONTAL_ALIGNMENT_LEFT):
	var f:Font=a.bold if heavy else a.font
	var line:=str(word)
	if width>0. and f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		while line.length()>1 and f.get_string_size(line+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:line=line.left(-1)
		line+="…"
	a.draw_string(f,Vector2(x,y),line,align,width,px,col)
func box(x,y,w,h,col):
	a.draw_rect(Rect2(x,y,w,h),col)
func button(x:int,y:int,w:int,h:int,word:String,key:String,n:=0,selected:=false,enabled:=true,px:=16):
	var r:=Rect2(x,y,w,h)
	var hover:bool=enabled and r.has_point(a.get_local_mouse_position())
	var bg:Color=(GOLD if selected else TILE) if enabled else Color("132635")
	if hover:bg=bg.lightened(.12)
	a.draw_rect(r,bg)
	if hover:a.draw_rect(r,MINT,false,1.5)
	text(x+6,y+(h+px*.72)*.5,word,px,(BASE if selected else PALE) if enabled else Color("7892a0"),selected,w-12,HORIZONTAL_ALIGNMENT_CENTER)
	if enabled:a.buttons.append([r,"net_"+key,n])

func glyph(p:Vector2,col:Color,scale:=1.):
	for i in 3:
		var r:float=(8.+7.*i)*scale
		a.draw_arc(p,r,PI*1.16,PI*1.84,20,col,2.4*scale,true)
	a.draw_circle(p,3.3*scale,col)
	a.draw_line(p,p+Vector2(0,14)*scale,col,2.3*scale,true)
	a.draw_line(p+Vector2(-6,14)*scale,p+Vector2(6,14)*scale,col,2.3*scale,true)

func draw():
	a.buttons.clear()
	a.draw_texture_rect(BANNER,Rect2(0,0,1280,720),false)
	box(0,0,1280,720,Color("03111ec8") if net.phase!="offline" else Color("03111e89"))
	box(0,0,1280,106,Color("081623ec"))
	glyph(Vector2(83,60),MINT,1.1)
	text(126,69,"联机合作",34,PALE,true)
	text(304,65,"位面入侵保卫战    /    旧城联合行动",17,MUTED)
	if net.phase=="offline":button(1072,31,151,45,"返回主菜单","back")
	else:button(1072,31,151,45,"取消连接" if net.phase=="joining" else ("关闭房间" if net.server else "离开房间"),"leave")
	if net.phase=="offline":setup_draw()
	elif net.phase=="joining":
		box(312,244,656,211,BASE)
		box(312,244,656,4,MINT)
		text(354,305,"正在接入房间",30,PALE,true)
		text(354,354,endpoint()+"     /     等待房主确认配置",17,MINT)
		text(354,402,"请保持网络连通。超过 10 秒未响应将返回。",16,MUTED)
	elif net.phase=="room":room_draw()
	elif net.phase=="result":result_draw()
	if notice_until>Time.get_ticks_msec():text(646,68,notice,16,MINT,true,400,HORIZONTAL_ALIGNMENT_RIGHT)
	if warning!="" or (net.server and net.save_failed):
		box(56,668,1168,38,BASE)
		text(79,694,warning if warning!="" else net.reason,16,RED,true,1120)

func setup_draw():
	box(56,127,582,532,BASE)
	box(56,127,5,532,MINT)
	for i in 2:
		var x:=88+260*i
		text(x+8,177,["创建房间","加入房间"][i],21,PALE if join_mode==(i==1) else MUTED,true)
		var hover:bool=Rect2(x,139,256,54).has_point(a.get_local_mouse_position())
		box(x,187,256,3,GOLD if join_mode==(i==1) else (MINT if hover else RULE))
		a.buttons.append([Rect2(x,139,256,54),"net_tab",i])
	text(88,231,"行动代号",15,MUTED)
	text(423,231,"UDP 端口",15,MUTED)
	text(88,320,"房间口令",15,MUTED)
	button(517,295,87,29,"显示" if code.secret else "隐藏","show",0,false,true,14)
	if join_mode:
		text(88,412,"房主 IP 地址",15,MUTED)
		text(88,509,"支持直接粘贴房主复制的完整地址。",16,PALE)
		text(88,542,"中途断线后，用本机重新加入原房间即可。",15,MUTED)
	else:
		text(88,411,"战局记录",15,MUTED)
		button(88,424,42,45,"‹","load",-1,false,net.office.options.size()>1,24)
		button(562,424,42,45,"›","load",1,false,net.office.options.size()>1,24)
		box(135,424,422,45,TILE)
		if net.office.selected=="":
			text(150,453,"新建战局    /    进入房间后选择关卡",17,PALE,true)
		else:
			var row=net.office.data.active[net.office.selected]
			text(150,453,"续战   ·   %s    %s    /    %d 人"%[CHAPTERS[row.mode],a.clock(int(row.tick/60)),row.seats.size()],16,GOLD,true)
		text(88,508,"联机记录保存在房主电脑上，每人有独立仓库。",16,PALE)
		text(88,542,"新建战局会保留以前的记录，单人进度不受影响。",15,MUTED)
	button(88,578,516,54,"连接房间    →" if join_mode else "创建房间    →","go",0,true,net.office.readable,19)
	var roster=preload("res://hero/roster.gd")
	var selected=net.preference
	var op=roster.read(roster.tag(selected))
	box(713,222,510,113,Color("081a27ed"))
	preload("res://hero/identity.gd").portrait(a,a.agent_photo(selected),roster.IDS.find(op.id),Rect2(713,222,117,113),true)
	text(847,267,op.call+"    /    "+op.role,21,Color(op.color),true)
	text(847,300,("作战制服" if roster.outfit(selected) else "原服")+"  ·  "+op.weapon.name,15,PALE)
	button(1065,255,139,45,"干员与换装","operators",0,true)
	box(713,355,510,304,Color("081a27ed"))
	box(713,355,510,3,GOLD)
	text(748,404,"1 名房主  +  4 名队员",25,GOLD,true)
	var tips=[
		["01","使用相同版本与物品配置。"],
		["02","让队友通过局域网或可达的 IP 地址直连。"],
		["03","共守营地，分别拾取、装备和投影撤离。"],
		["04","摧毁传送门，或守到最后一夜结束。"]]
	for i in tips.size():
		text(749,453+40*i,tips[i][0],15,MINT,true)
		text(788,453+40*i,tips[i][1],16,PALE)
	text(748,628,"建议与熟悉的队友组队   ·   无公共匹配",14,MUTED)

func room_draw():
	box(56,127,566,532,BASE)
	box(56,127,566,4,GOLD)
	text(88,175,"行动小队",25,PALE,true)
	var can_change:bool=not net.locked_seat(net.party_id)
	button(256,145,152,41,"干员与换装" if can_change else ("续战锁定" if net.resuming and net.locker.size()>4 and net.locker[4] else "取消准备后可选"),"operators",0,false,can_change,15)
	text(444,173,"%d  /  5   在线"%net.count(),17,MINT,true,148,HORIZONTAL_ALIGNMENT_RIGHT)
	text(88,215,"房间    "+endpoint(),16,MUTED,true,277)
	if net.server and addresses.size()>1:button(362,190,82,36,"换地址","local",0,false,true,14)
	button(458,190,134,36,"复制地址","copy",0,false,true,15)
	for i in 5:
		var id:int=i+1
		var y:=245+i*53
		var own:bool=id==net.party_id
		var color:Color=Party.COLORS[i]
		var member:Dictionary=net.room.get(id,{})
		var on:bool=member.get("online",false)
		box(88,y,504,46,Color("1c3f4a") if own else Color("112733"))
		box(88,y,4,46,color if on else RULE)
		text(106,y+30,"0"+str(id),17,color if on else RULE,true)
		text(144,y+30,("我 · " if own else "")+net.player_name(id) if not member.is_empty() else "空位",16,PALE if on else MUTED,own,153)
		if not member.is_empty():
			var roster=preload("res://hero/roster.gd")
			text(309,y+29,roster.member(roster.tag(member))+("  /  制服" if roster.outfit(member) else ""),15,roster.accent(member) if on else MUTED,true,165)
		var state:="" if member.is_empty() else ("保留席位" if not on else ("房主" if i==0 else "已准备" if member.ready else "准备中"))
		text(414,y+29,state,16,GOLD if i==0 else (MINT if member.get("ready",false) else MUTED),true,156,HORIZONTAL_ALIGNMENT_RIGHT)
	var can_pack:bool=not net.locker.is_empty()
	button(88,522,203,42,"个人仓库" if can_pack else "正在同步","stock",0,false,can_pack)
	if can_pack:text(308,550,"沿用上局装备" if net.locker[4] else ("初始携带   %d  /  3 格"%net.office.slots(net.locker[1])),16,MINT)
	if net.server:
		button(88,582,504,51,("继续战局    →" if net.resuming else "开始行动    →") if net.can_start() else "等待队员准备","begin",0,true,net.can_start(),18)
	else:
		var ready:bool=net.room[net.party_id].ready
		button(88,582,504,51,"取消准备" if ready else "准备完毕","hold",0,not ready,true,18)
	box(662,127,562,532,BASE)
	box(662,127,562,4,MINT)
	if warehouse:storage_draw();return
	text(692,175,"作战区域",23,PALE,true)
	text(930,174,"已锁定上次关卡" if net.resuming else ("房主选择关卡" if net.server else "由房主选择"),15,MUTED,false,260,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in MODES.size():
		var id:int=MODES[i]
		button(692+170*i,199,160,44,CHAPTERS[id],"mode",id,id==net.mode,net.server and not net.resuming or id==net.mode)
	text(692,279,LENGTHS[net.mode]+"   /   "+["自由探索与建营","三夜攻势与城区通信","十五天生存挑战"][net.mode],17,GOLD,true)
	box(692,303,500,1,RULE)
	text(692,341,"队伍通信",18,MINT,true)
	text(993,341,"房主" if net.server else "往返  %d ms"%net.rtt,14,MUTED,false,198,HORIZONTAL_ALIGNMENT_RIGHT)
	if net.messages.is_empty():
		text(692,393,"等队友时可以在这里发消息。",16,MUTED)
		text(692,429,"开局后按 Enter 继续聊天，F11 打开队伍。",15,MUTED)
	else:
		var length:int=mini(5,net.messages.size())
		for r in length:
			var pair:Array=net.messages[length-1-r]
			text(692,387+32*r,str(pair[0])+"  "+net.player_name(pair[0]),15,Party.COLORS[pair[0]-1],true,115)
			text(817,387+32*r,pair[1],15,PALE,false,370)
	button(1113,544,79,43,"发送","send",0,false,true,15)
	text(692,624,"开局后仍可加入。断线后角色留在战场 90 秒。",15,MUTED)

func storage_draw():
	if net.locker.is_empty():return
	var bin:Array=net.locker[0]
	var bag:Array=net.locker[1]
	var ids:=[]
	for i in bin.size():
		if bin[i]>0:ids.append(i)
	var frozen:bool=net.locker[4] or (not net.server and net.room[net.party_id].ready)
	text(692,177,"个人仓库",24,PALE,true)
	button(1085,148,106,39,"返回","stock")
	text(692,215,"通关 %d    /    传送门印记 %d"%[net.locker[2],net.locker[3]],15,GOLD,true)
	if ids.is_empty():
		text(692,324,"这里会保管你成功带回的物资。",19,MINT,true)
		text(692,371,"进入战场后按 T 选择物资并布置投影。",16,PALE)
		text(692,407,"在信号范围内守住投影 30 秒，人和物资一起撤离。",15,MUTED)
		text(692,443,"通关奖励单独计算，背包不会自动带出。",15,MUTED)
		return
	offset=clampi(offset,0,int((ids.size()-1)/6))
	text(692,250,"物品",14,MUTED)
	text(921,250,"库存",14,MUTED)
	text(1006,250,"已选",14,MUTED)
	for j in 6:
		var k:int=offset*6+j
		if k>=ids.size():break
		var id:int=ids[k]
		var y:=264+j*43
		box(692,y,500,39,CARD)
		text(701,y+26,a.sim.cfg.items[id],16,PALE,false,208)
		text(910,y+26,str(bin[id]),15,MUTED,false,75)
		text(1007,y+26,str(bag[id]),15,MINT,true)
		button(1080,y,51,38,"−","put",id,false,not frozen and bag[id]>0,19)
		button(1139,y,53,38,"+","take",id,false,not frozen and bag[id]<bin[id],19)
	button(692,535,97,39,"上一页","more",-1,false,offset>0,15)
	button(798,535,97,39,"下一页","more",1,false,(offset+1)*6<ids.size(),15)
	text(923,560,"携带  %d / 3 格"%net.office.slots(bag),17,GOLD,true)
	text(692,614,"续战沿用原有背包。" if net.locker[4] else ("取消准备后可调整携带。" if frozen else "按住 Shift 整叠增减，入场后才从仓库扣除。"),15,MUTED)

func result_draw():
	box(56,127,1168,532,BASE)
	box(56,127,1168,4,GOLD)
	var w=net.world
	text(92,192,"行动结算    /    "+a.OUTCOMES.get(w.s.outcome,"行动结束"),30,PALE,true)
	text(780,190,a.clock(w.s.time)+"    ·    团队击杀  "+str(w.s.kills),18,GOLD,true,390,HORIZONTAL_ALIGNMENT_RIGHT)
	var labels=["队员","个人结果","带出物资","通关奖励"]
	var xs=[95,365,590,956]
	for i in 4:text(xs[i],247,labels[i],16,MUTED)
	var y:=261
	for id in w.party.seat_order:
		var row:Dictionary=w.party.ends.get(id,{})
		if row.is_empty():continue
		box(91,y,1096,48,CARD if id!=net.party_id else TILE)
		box(91,y,4,48,Party.COLORS[id-1])
		text(106,y+31,str(id)+"   "+net.player_name(id),18,Party.COLORS[id-1],true,237)
		text(364,y+31,a.OUTCOMES.get(row.outcome,"已离开"),16,PALE)
		text(590,y+31,a.goods_summary(row.cargo) if row.cargo.max()>0 else "无",16,MINT,false,342)
		text(956,y+31,{"gate":"通关 +1   传送门印记 +1","survive":"通关 +1"}.get(row.outcome,"—"),15,GOLD,true)
		y+=54
	text(92,581,"带出的物资进入本房主保存的个人仓库。",16,MUTED)
	text(92,615,"房主可带领全队返回房间，再选关卡。",15,MUTED)
	if net.server:button(849,570,337,54,"重试保存" if net.save_failed else "全队返回房间    →","retry" if net.save_failed else "next",0,true)
	else:button(849,570,337,54,"等待房主返回","next",0,false,false)


func hud():
	var w=a.sim
	var team=w.party
	var my_id:int=net.party_id
	var viewing:bool=team.view_id!=my_id
	var obs:bool=team.ends.has(my_id)
	var y:int=int(a.field_ui.vitals_bottom)+3
	var field:bool=a.page=="play"
	if field and not chat:
		var h:int=32 if a.field_ui.collapsed else 32+21*(team.actors.size()-int(not obs))
		touch=Rect2(18,y,201,h)
		a.field_ui.zones.append(touch)
		box(18,y,201,h,BASE)
		box(18,y,3,h,Party.COLORS[my_id-1])
		text(30,y+21,"F11    小队   %d / 5"%net.count(),13,PALE,true)
		text(138,y+21,("房主" if net.server else str(net.rtt)+" ms") if not net.awaiting else "同步中",13,MINT,true,70,HORIZONTAL_ALIGNMENT_RIGHT)
		a.buttons.append([touch,"net_panel",0])
		if not a.field_ui.collapsed:
			var k:=y+31
			for slot in team.actors:
				if slot.id==my_id:continue
				var tone:Color=Party.COLORS[slot.id-1]
				text(30,k+14,str(slot.id)+"  "+net.player_name(slot.id),13,tone,false,90)
				box(122,k+7,45,4,RULE)
				box(122,k+7,45.*clampf(slot.body.hp/maxf(1.,slot.get("life",100.)),0.,1.),4,tone)
				var delta:float=w.s.player.distance_to(slot.body.player)
				text(171,k+14,str(ceili(delta)) if slot.offline_since<0 else "离线",12,MUTED,false,36,HORIZONTAL_ALIGNMENT_RIGHT)
				k+=21
	if net.save_failed:
		box(359,129,526,35,BASE)
		text(379,153,"联机存档写入失败，按 F5 重试。",16,RED,true)
	if viewing:
		box(348,575,584,41,BASE)
		text(373,602,a.OUTCOMES.get(team.ends[my_id].outcome,"已离场")+"    ·    正在观战 "+net.player_name(team.view_id),17,GOLD,true,392)
		button(772,580,147,30,"Tab   切换","watch",0,false,true,14)
	if field and not panel and not viewing:
		var entries:=mini(net.messages.size(),4 if chat else 2)
		for i in entries:
			var item:Array=net.messages[i]
			if not chat and Time.get_ticks_msec()-int(item[2])>5700:continue
			var line_y:int=532-29*i if chat else 583-29*i
			box(337,line_y,608,27,BASE)
			text(345,line_y+19,str(item[0])+"   "+net.player_name(item[0]),14,Party.COLORS[item[0]-1],true,110)
			text(461,line_y+19,item[1],14,PALE,false,477)
	if panel:drawer()

func drawer():
	var team=a.sim.party
	var mine:int=net.party_id
	var spectating:bool=team.ends.has(mine)
	var rect:=Rect2(856,84,402,534)
	a.field_ui.zones.append(rect)
	box(856,84,402,534,BASE)
	box(856,84,4,534,MINT)
	text(885,130,"联防小队",23,PALE,true)
	button(1119,101,113,39,"继续   Esc","panel",0,false,true,14)
	text(885,164,"战场时间继续推进    /    Enter 发消息",15,GOLD)
	for i in 5:
		var id:=i+1
		var bg:Color=TILE if id==mine else CARD
		var y:=186+42*i
		box(884,y,348,36,bg)
		if id not in team.personal:
			text(899,y+24,"0%d    空位"%id,15,MUTED)
			continue
		var slot=team.personal[id]
		text(899,y+24,"0%d    %s"%[id,net.player_name(id)],15,Party.COLORS[i],true,180)
		var status:="生命 %d"%ceili(slot.body.hp)
		if slot.offline_since>=0:status="掉线  "+str(ceili(maxf(0.,90.-(a.sim.s.tick-slot.offline_since)/60.)))+" 秒"
		if team.ends.has(id):status=a.OUTCOMES.get(team.ends[id].outcome,"已离开")
		text(1081,y+24,status,14,MUTED,false,136,HORIZONTAL_ALIGNMENT_RIGHT)
	text(885,425,endpoint(),15,PALE,true,204)
	button(1091,399,141,39,"复制地址","copy",0,false,true,14)
	if confirming:
		text(885,472,"保存本局并关闭房间，全队将断开。" if net.server else "角色留在战场，90 秒内可以重连。",15,RED,true,347)
		button(885,501,163,47,"留在战场","confirm")
		button(1060,501,172,47,"确认离开","leave",0,true)
	else:
		button(885,455,164,44,"切换视角" if spectating else "队伍通信","watch" if spectating else "chat")
		button(1060,455,172,44,"保存进度" if net.server else "重新同步","save" if net.server else "refresh")
		button(885,513,347,45,"保存并关闭房间" if net.server else "断开连接","confirm")
	var tip_line:String="房主每 30 秒自动保存联机战局。" if net.server else "重新加入原房间可恢复自己的角色。"
	if notice_until>Time.get_ticks_msec():tip_line=notice
	text(885,590,tip_line,14,MINT,false,342)
